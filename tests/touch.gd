extends Node
## 觸控測試：點擊射向該處、按住連射、拖曳轉視角、搖桿、雙指同時操作
var g: Game; var bad := 0
func t(i: int, p: Vector2, down: bool): var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down; get_viewport().push_input(e, true)
func drag(i: int, p: Vector2): var e := InputEventScreenDrag.new(); e.index = i; e.position = p; get_viewport().push_input(e, true)
func wait(n: int): for i in n: await get_tree().process_frame
func ok(n: String, c: bool): print(("PASS " if c else "FAIL ") + n); if not c: bad += 1
func _ready():
	await get_tree().process_frame; g = load("res://main.tscn").instantiate(); add_child(g); g.new_game(); g.wave.t = 999; g.inv = 999; g.world.cols.clear(); for b in g.barrels: b.m.queue_free()
	g.barrels.clear(); var a := g.spawn("walker", -1.6, 1, true); var b := g.spawn("brute", 1.6, 0, true); a.sp = 0; b.sp = 0; b.mx = 2000; b.hp = 2000; await wait(20)
	var at := func(e: Foe, y: float): return g.cam.unproject_position(e.position + Vector3(0, y, .08))
	var p: Vector2 = at.call(b, 1.2); t(0, p, true); await wait(3); t(0, p, false); await wait(15); ok("點身體：命中胖殭屍，彈藥 -1", b.hp < b.mx and a.hp == a.mx and g.mag.pistol == 11)
	p = at.call(a, 1.7); t(0, p, true); await wait(3); t(0, p, false); await wait(15); ok("點頭：爆頭擊殺", a.dead and g.heads == 1)
	p = at.call(b, 1.2); var h := b.hp; t(0, p, true); await wait(75); t(0, p, false); await wait(3); ok("按住：連續射擊 %d 發" % (10 - g.mag.pistol), g.mag.pistol <= 7 and b.hp < h - 60); await wait(20)
	var m: int = g.mag.pistol; var y := g.yaw; t(0, Vector2(800, 300), true); for i in 10: drag(0, Vector2(800 - i * 20, 300)); await wait(1)
	t(0, Vector2(620, 300), false); await wait(10); ok("拖曳：轉視角且不誤射", g.yaw > y + .5 and g.mag.pistol == m)
	g.yaw = 0; var z := g.pos.z; t(0, Vector2(150, 560), true); drag(0, Vector2(150, 460)); await wait(10); p = at.call(b, 1.2); h = b.hp; t(1, p, true); await wait(2); t(1, p, false); await wait(20); ok("一手移動、一手點擊射擊", g.pos.z < z - 1 and b.hp < h); t(0, Vector2(150, 460), false)
	var gr := g.gren; await wait(3); p = g.hud.btn.nade.get_center(); t(0, p, true); t(0, p, false); ok("手榴彈按鈕", g.gren == gr - 1 and g.nades.size() == 1); p = g.hud.btn.jump.get_center(); t(0, p, true); t(0, p, false); await wait(5); ok("跳躍按鈕", g.pos.y > .2)
	p = g.hud.btn.pause.get_center(); t(0, p, true); t(0, p, false); await wait(2); ok("暫停按鈕", g.mode == "pause"); g.resume(); g.inv = 0; g.nades.clear()
	for e in g.foes: e.queue_free()
	g.foes.clear(); g.hp = 100; g.pos = Vector3(0, 0, 8); g.vel = Vector3.ZERO
	for k in ["walker", "runner", "brute", "king"]: var z2 := g.spawn(k, randf_range(-1, 1), 6.5, true); z2.cd = 999
	var low := 100.0
	for i in 480: await get_tree().process_frame; low = minf(low, g.hp)
	var near := g.foes.all(func(e): return Vector2(e.position.x - g.pos.x, e.position.z - g.pos.z).length() < 4); ok("殭屍貼身 8 秒不咬人（生命 %d）" % low, near and low == 100.0); g.inv = 0; g.hp = 50; g.safe = 0; g.pause(); g.hud.settings(func(): pass)
	var w: Button = g.hud.panel.find_child("god", true, false); w.pressed.emit(); var on := w.text; g.resume(); g.hurt_me(30, Vector3.ZERO); var h1 := g.hp; g.pause(); g.hud.settings(func(): pass); w = g.hud.panel.find_children("god*", "Button", true, false).back(); w.pressed.emit(); g.resume(); g.hurt_me(30, Vector3.ZERO)
	ok("無敵模式：開啟不扣血、關閉恢復扣血（%s，%d → %d）" % [on, h1, g.hp], h1 == 50 and g.hp == 20 and not g.god); print("TOUCH ", "ALL PASS" if bad == 0 else "%d FAILED" % bad); get_tree().quit(bad)
