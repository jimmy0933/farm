class_name Game extends Node3D
## 怪獸墓園 3D 主程式：玩家、武器、波次、怪物 AI、觸控
const HALF := World.HALF
const EYE := 1.62
const GS := .8 # 手上槍枝的顯示比例
var world := World.new(0); var fx := Fx.new(); var sfx := Sfx.new(); var hud := Hud.new(); var cam := Camera3D.new(); var view := Node3D.new(); var guns := {}; var flash_l := OmniLight3D.new(); var flash_q := MeshInstance3D.new(); var torch := SpotLight3D.new()
var mode := "menu"; var foes: Array[Foe] = []; var dead: Array[Foe] = []; var barrels: Array = []; var goo: Array = []; var nades: Array = []; var rockets: Array = []; var loot: Array = []; var rings: Array = []
# 玩家
var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var ground := true; var hp := 100.0; var up := {}; var ammo := {}; var mag := {}; var gun := "pistol"; var cd := 0.0; var re := 0.0; var re_t := 1.0; var inv := 0.0; var gren := 5; var score := 0; var kills := 0; var heads := 0; var combo := 0; var combo_t := 0.0; var rec := 0.0; var bob := 0.0; var safe := 0.0; var swap := 0.0; var sway := Vector2.ZERO; var aim_r := Vector2.ZERO
var wave := {n = 1, left = 0, t = 0.0, cap = 0, gap = 1.0, boss = "", end = 0.0}
var shake := 0.0; var time := 0.0; var endless := false; var won := false; var check := {}; var best := {score = 0, wave = 0}; var sens := 1.0; var quality := 0; var sound := true; var music := true; var god := false
# 觸控：點 = 射向該處；按住 = 連射；拖曳 = 轉視角；左下 = 搖桿
var stick := {}; var look := {}; var tap := Vector2(-1, -1); var shot := 0.0
var ft := 0.0; var fc := 0; var auto_scale := 1.0; var headless := DisplayServer.get_name() == "headless"

func _ready():
	randomize(); get_tree().set_auto_accept_quit(true); get_tree().quit_on_go_back = false; load_save()
	add_child(world); add_child(fx); add_child(sfx); add_child(cam); cam.near = .03; cam.far = 320; cam.fov = 68; cam.add_child(view); var layer := CanvasLayer.new(); add_child(layer); hud.g = self; layer.add_child(hud)
	for k in Data.GN: guns[k] = Models.make("gun_" + k, false); view.add_child(guns[k]); guns[k].visible = false; guns[k].scale = Vector3.ONE * GS
	flash_l.light_color = Color(1, .7, .35); flash_l.omni_range = 11; flash_l.light_energy = 0; add_child(flash_l)
	var fm := Fx.bill("flash", true); fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; fm.albedo_color = Color(2.4, 1.5, .65); fm.no_depth_test = true; var qm := QuadMesh.new(); qm.size = Vector2(.2, .2); flash_q.mesh = qm; flash_q.material_override = fm; flash_q.visible = false; flash_q.cast_shadow = 0; view.add_child(flash_q)
	torch.light_color = Color(1, .95, .85); torch.light_energy = 9.0; torch.spot_range = 30; torch.spot_angle = 34; torch.spot_angle_attenuation = 1.2; torch.position = Vector3(.25, -.12, 0); torch.shadow_enabled = true; torch.shadow_bias = .06; cam.add_child(torch)
	apply_quality(); apply_audio(); menu()

# ---------- 存檔與設定 ----------
func load_save():
	var c := ConfigFile.new()
	if c.load("user://save.cfg") == OK: check = c.get_value("g", "check", {}); best = c.get_value("g", "best", best); sens = c.get_value("s", "sens", 1.0); quality = c.get_value("s", "quality", 0); sound = c.get_value("s", "sound", true); music = c.get_value("s", "music", true); god = c.get_value("s", "god", false)
func save():
	if headless: return
	var c := ConfigFile.new(); c.set_value("g", "check", check); c.set_value("g", "best", best); c.set_value("s", "sens", sens); c.set_value("s", "quality", quality); c.set_value("s", "sound", sound); c.set_value("s", "music", music); c.set_value("s", "god", god); c.save("user://save.cfg")
## 0 自動、1 極致、2 省電
func apply_quality():
	var s := [auto_scale, 1.0, .6][quality] as float; var hi := s > .72
	get_viewport().scaling_3d_scale = s; get_viewport().msaa_3d = (Viewport.MSAA_4X if quality == 1 else (Viewport.MSAA_2X if hi else Viewport.MSAA_DISABLED)); torch.shadow_enabled = hi; world.env.glow_enabled = s > .5; world.moon.directional_shadow_max_distance = 42.0 if hi else 24.0
	world.detail(2 if s > .85 else (1 if hi else 0)); RenderingServer.directional_shadow_atlas_set_size(4096 if s > .85 else 2048, true)
func apply_audio(): AudioServer.set_bus_mute(0, not sound); sfx.music(music and mode == "play")
func _notification(w):
	if not is_inside_tree(): return
	if w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "play": pause()
		elif mode == "pause": resume()
		elif mode == "menu": get_tree().quit()
	elif (w == NOTIFICATION_APPLICATION_PAUSED or w == NOTIFICATION_APPLICATION_FOCUS_OUT) and mode == "play" and OS.has_feature("mobile"): pause()

# ---------- 流程 ----------
func lv(k: String) -> int: return up.get(k, 0)
func max_hp() -> float: return 100.0 + 25 * lv("hp")
func mag_of(k: String) -> int: return roundi(Data.GUN[k].mag * (1 + lv("mag") * .3))
func mult() -> float: return 1 + minf(4, (combo / 6) * .5)
func clear_all():
	for a in [foes, dead]: for e in a: e.queue_free()
	for a in [goo, nades, rockets, loot, rings, barrels]: for e in a: e.m.queue_free()
	foes.clear(); dead.clear(); goo.clear(); nades.clear(); rockets.clear(); loot.clear(); rings.clear(); barrels.clear(); fx.reset(); stick = {}; look = {}; tap = Vector2(-1, -1); shot = 0
func new_game(from := {}):
	clear_all(); pos = Vector3(0, 0, 8); vel = Vector3.ZERO; yaw = 0; pitch = 0; won = false; combo = 0; cd = 0; re = 0; inv = 0; rec = 0; safe = 0; swap = 1
	var d: Dictionary = {hp = 100.0, up = {}, ammo = {}, mag = {pistol = 12}, gun = "pistol", gren = 5, score = 0, kills = 0, heads = 0}
	d.merge(from.get("p", {}).duplicate(true), true); hp = d.hp; up = d.up; ammo = d.ammo; mag = d.mag; gun = d.gun; gren = d.gren; score = d.score; kills = d.kills; heads = d.heads; endless = from.get("endless", false)
	start_wave(from.get("wave", 1))
func start_wave(n: int):
	var mi := Data.map_of(n); var mp: Dictionary = Data.MAPS[mi]; var j := (n - 1) % Data.PER; go_map(mi)
	if j == 0 or world.cols.any(func(o): return Vector2(o[0] - pos.x, o[1] - pos.z).length() < o[2] + .5): pos = Vector3(0, 0, 8); yaw = 0; pitch = 0
	var boss: String = mp.boss if j == Data.PER - 1 else ""; wave = {n = n, left = 5 + mi if boss else mini(6 + j * 3 + mi * 2, 24), t = 1.8, cap = mini(6 + j + mi, 14), gap = maxf(.9, 2.1 - j * .15 - mi * .12), boss = boss, end = 0.0}; var got := ""
	for k in Data.GN:
		if Data.GUN[k].give and Data.GUN[k].at <= n and not ammo.has(k): ammo[k] = Data.GUN[k].give * 2; mag[k] = mag_of(k); gun = k; re = 0; swap = 1; got = k
	check = {wave = n, endless = endless, p = {hp = maxf(hp, 60), up = up, ammo = ammo, mag = mag, gun = gun, gren = gren, score = score, kills = kills, heads = heads}}.duplicate(true); save()
	add_barrels(); set_mode("play"); hud.toast(Data.FOE[boss].n + "來襲" if boss else (mp.n if j == 0 else "第 %d 關" % n)); sfx.play("roar" if boss else "wave", .8)
	if got: get_tree().create_timer(1.9).timeout.connect(func(): if mode == "play": hud.toast("獲得" + Data.GUN[got].n))
func set_mode(m: String):
	mode = m; stick = {}; look = {}; tap = Vector2(-1, -1); shot = 0; hud.show_mode(); sfx.music(music and m == "play")
func menu():
	clear_all(); go_map(0); pos = Vector3(0, 0, 8); yaw = 0; pitch = .05; gun = "shotgun"; mag = {}; up = {}; re = 0; bob = 0; vel = Vector3.ZERO
	for c in [["walker", .75, 4.7], ["king", 3.1, 1.6], ["runner", 2.0, 5.1], ["spitter", 4.6, 3.6], ["brute", -1.6, 1.6], ["bat", -.1, 4.2], ["slime", -.5, 3.4], ["troll", -4.6, -4.5], ["walker2", -3.2, 2.2]]:
		var e := spawn(c[0], c[1], c[2], true); e.yaw = atan2(-c[1], 8 - c[2]); e.h = 2.35
	set_mode("menu")
func pause(): set_mode("pause")
func resume(): set_mode("play")
func record() -> bool:
	var n: bool = score > best.score; best = {score = maxi(best.score, score), wave = maxi(best.wave, wave.n)}; save(); return n
func go_map(i: int):
	if world.map == i: return
	world.free(); world = World.new(i); add_child(world); move_child(world, 0); apply_quality()
## 從選定的地圖開始；越後面的地圖附贈越多強化
func start_map(i: int):
	var u := {}; if i: u = {dmg = i, hp = i, rate = i}
	new_game({wave = i * Data.PER + 1, p = {up = u, hp = 100.0 + 25 * i}})
	if mag.has("smg"): gun = "smg"; swap = 1
func wave_done():
	score += wave.n * 50; sfx.play("up")
	if wave.n == Data.LAST and not endless: won = true; record(); set_mode("over"); hud.show_end(false)
	else: hp = max_hp(); set_mode("up")
func pick(k: String):
	up[k] = lv(k) + 1
	if k == "hp": hp = minf(max_hp(), hp + 40)
	if k == "nade": gren += 3
	start_wave(wave.n + 1)
func over():
	won = false; sfx.play("roar", .7); var n := record(); set_mode("over"); vibrate(300); get_tree().create_timer(1.3).timeout.connect(func(): if mode == "over": hud.show_end(n))
func vibrate(ms: int): if OS.has_feature("mobile"): Input.vibrate_handheld(ms)

# ---------- 生成 ----------
func free_at(x: float, z: float, r: float) -> bool:
	for o in world.cols: if Vector2(o[0] - x, o[1] - z).length() < o[2] + r: return false
	for o in barrels: if Vector2(o.x - x, o.z - z).length() < .4 + r: return false
	return true
func add_barrels():
	for k in 400:
		if barrels.size() >= 9: return
		var x := randf_range(4 - HALF, HALF - 4); var z := randf_range(4 - HALF, HALF - 4)
		if Vector2(x - pos.x, z - pos.z).length() > 8 and free_at(x, z, 1.0): var m := Models.make("barrel"); m.position = Vector3(x, 0, z); m.rotation.y = randf() * 6; add_child(m); barrels.append({x = x, z = z, m = m, fuse = 0.0})
func spawn(t: String, x := INF, z := INF, now := false) -> Foe:
	if x == INF:
		for i in 40:
			var a := randf() * TAU; var d := randf_range(12, 24); x = clampf(pos.x + cos(a) * d, 1.5 - HALF, HALF - 1.5); z = clampf(pos.z + sin(a) * d, 1.5 - HALF, HALF - 1.5)
			if Vector2(x - pos.x, z - pos.z).length() > 10 and free_at(x, z, .9): break
	if t == "walker" and randf() < .5: t = "walker2"
	var e := Foe.new(); e.setup(t, wave.n); add_child(e); e.position = Vector3(x, 0, z); e.h = randf_range(3.5, 5) if e.fly else 0.0; e.rise = 0.0 if now or e.fly else (2.0 if e.boss else 1.5); e.rise_t = maxf(.01, e.rise); e.yaw = atan2(pos.x - x, pos.z - z); foes.append(e); e.pose(); e.position.y = e.h
	if e.rise > 0: fx.burst("dirt", e.position, world.cfg.dirt, 14 if not e.boss else 30, 4.5, .2 if not e.boss else .4, 1.1, Vector3.UP, 35); fx.burst("smoke", e.position + Vector3.UP * .3, Color(.2, .22, .18, .5), 5, 1.2, 1.6, 1.5); sfx.at("dirt", e.position, .8)
	return e
func pool(n: int) -> String:
	var ps: Array = Data.MAPS[Data.map_of(n)].pool; var a: Array = ps[0].duplicate()
	for i in range(1, (n - 1) % Data.PER + 1): a += ps[i]
	return a.pick_random()
func drop(p: Vector3, k := ""):
	if k == "": var r := randf(); k = "hp" if r < (.5 if hp < 45 else .26) else (("ammo" if ammo.has("shotgun") else "hp") if r < .88 else "nade")
	var m := Models.make({hp = "medkit", ammo = "ammo", nade = "grenade"}[k], false); if k == "nade": m.scale = Vector3.ONE * 2.2
	var l := OmniLight3D.new(); l.light_color = Color(1, .35, .2) if k == "hp" else Color(1, .75, .3); l.omni_range = 2.6; l.light_energy = 1.6; l.position.y = .4; m.add_child(l)
	p = Vector3(clampf(p.x, 1 - HALF, HALF - 1), .4, clampf(p.z, 1 - HALF, HALF - 1)); m.position = p; add_child(m); loot.append({p = p, k = k, l = 28.0, m = m})

# ---------- 射線 ----------
static func r_cyl(o: Vector3, d: Vector3, x: float, z: float, r: float, y0: float, y1: float) -> float:
	var ox := o.x - x; var oz := o.z - z; var a := d.x * d.x + d.z * d.z; var b := ox * d.x + oz * d.z; var c := ox * ox + oz * oz - r * r; var q := b * b - a * c
	if a < 1e-6 or q < 0: return INF
	var s := sqrt(q); var t1 := (-b + s) / a
	if t1 < 0: return INF
	var t := maxf((-b - s) / a, 0); var y := o.y + d.y * t
	if y >= y0 and y <= y1: return t
	if y > y1 and d.y < 0: var k := (y1 - o.y) / d.y; if k <= t1: return k
	return INF
static func r_sph(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var v := o - c; var k := v.dot(d); var q := k * k - (v.length_squared() - r * r)
	if q < 0: return INF
	var t := -k - sqrt(q); return t if t > 0 else INF
func ray_world(o: Vector3, d: Vector3) -> Array:
	var t := minf(90, -o.y / d.y if d.y < 0 else 90.0); var h = null
	for c in world.cols: var k := r_cyl(o, d, c[0], c[1], c[2], 0, c[3]); if k < t: t = k; h = c
	for c in barrels: var k := r_cyl(o, d, c.x, c.z, .38, 0, 1.05); if k < t: t = k; h = c
	return [t, h]
## 回傳 [距離, 是否爆頭]；沒打到則距離為 INF
func ray_foe(e: Foe, o: Vector3, d: Vector3, pad := 0.0) -> Array:
	if e.rise > e.rise_t * .55 and e.rise > 0: return [INF, false]
	var f := Vector3(sin(e.yaw), 0, cos(e.yaw)); var y := e.position.y + e.body.position.y; var h := INF; var b := INF
	if e.hit[1] > 0: h = r_sph(o, d, Vector3(e.position.x, y + e.hit[0], e.position.z) + f * e.hit[2], e.hit[1] + .06 + pad)
	if e.hit[4] > 0: b = r_cyl(o, d, e.position.x, e.position.z, e.hit[3] + pad, maxf(0, y), y + e.hit[4])
	return [minf(h, b), not e.fly and h < INF and h <= b + e.hit[3] * 1.3]
func fwd() -> Vector3: return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
func eye() -> Vector3: return pos + Vector3.UP * EYE
func tap_dir(o: Vector3) -> Vector3:
	if tap.x < 0: return fwd()
	var d := cam.project_ray_normal(tap); var tw: float = ray_world(o, d)[0]; var bt := INF; var be: Foe = null
	for e in foes: if ray_foe(e, o, d)[0] < tw: return d
	for e in foes: var h: float = ray_foe(e, o, d, .42)[0]; if h < tw + 1 and h < bt: bt = h; be = e
	if be: d = (Vector3(be.position.x, be.position.y + (0.0 if be.fly else clampf(o.y + d.y * bt - be.position.y, .3, be.hit[4] * .9)), be.position.z) - o).normalized()
	return d

# ---------- 戰鬥 ----------
func hurt(e: Foe, d: float, head: bool, dir: Vector3, at: Vector3, quiet := false):
	if e.dead: return
	if head: d *= 2.4 * (1 + lv("head") * .35)
	if e.rise > 0 and e.boss: d *= .3
	e.hp -= d; e.fl = .1; e.kb += Vector3(dir.x, 0, dir.z) * (.15 if e.boss else (1.0 if e.t == "brute" else 3.0)); var c := Color(e.b.gore)
	fx.burst("goo", at, c, 9 if head else 6, 4.0, .09 if not head else .12, .7, -dir + Vector3.UP * .4, 55)
	if not quiet: hud.mark = .18; hud.mark_head = head; sfx.play("head" if head else "hit", .8)
	if e.hp <= 0: kill(e, head, c)
func kill(e: Foe, head: bool, c: Color):
	kills += 1; combo += 1; combo_t = 4; if head: heads += 1
	var s := roundi(e.b.pt * (1.5 if head else 1.0) * mult()); score += s; hud.pop(("爆頭 " if head else "") + "+%d" % s); hp = minf(max_hp(), hp + 2 * lv("leech")); sfx.at("die", e.position, 1.0, .7 if e.boss else 1.0)
	var p: Vector3 = e.position + Vector3.UP * (0.0 if e.fly else (e.hit[0] if head else e.hit[4] * .6)); fx.burst("goo", p, c, 60 if e.boss else (20 if head else 14), 9 if e.boss else 5, .4 if e.boss else .17, 1.1, Vector3.UP, 75); fx.splat(e.position + Vector3(randf_range(-.3, .3), 0, randf_range(-.3, .3)), c * .55, 5.0 if e.boss else randf_range(1.2, 2.0)); sfx.at("splash", p, .7)
	e.die(head); dead.append(e)
	if e.b.get("split", false): for k in [-.6, .6]: var mn := spawn("mini", e.position.x + k, e.position.z + randf_range(-.4, .4), true); mn.recolor(e.b)
	if e.boss:
		shake = .6; sfx.play("boom"); vibrate(200); for i in 7: drop(e.position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), "hp" if i < 2 else ("nade" if i < 4 else "ammo"))
		for f in foes: if not f.boss: f.fear = 2.5
	elif randf() < (.8 if e.t == "brute" else .32): drop(e.position)
func boom(p: Vector3, r: float, d: float, ours := false):
	var q := Vector2(pos.x - p.x, pos.z - p.z).length(); shake = maxf(shake, .6 / (1 + q * .08)); sfx.at("boom", p, 1.6); fx.boom(Vector3(p.x, maxf(0, p.y), p.z), r); vibrate(60); d *= 1 + lv("nade") * .25
	for e in foes.duplicate(): var v: Vector3 = e.position - p; v.y = 0; var k := v.length(); if k < r + e.hit[3]: hurt(e, d * (1 - .55 * minf(1, k / r)), false, v.normalized() * 3, e.position + Vector3.UP * (0.0 if e.fly else e.hit[4] * .6), true)
	for o in barrels: if o.fuse <= 0 and Vector2(o.x - p.x, o.z - p.z).length() < r: o.fuse = .18
	if q < r * .8 and not (ours and q > 2.4): hurt_me(6, p)
func hurt_me(d: float, from: Vector3):
	if god or inv > 0 or mode != "play": return
	hp -= d; inv = .8; safe = 0; combo = 0; shake = maxf(shake, .3); sfx.play("hurt"); vibrate(70); hud.hurt = 1.0; hud.dir_t = 1.0; hud.dir_a = atan2(-(from.x - pos.x), -(from.z - pos.z))
	if hp <= 0: hp = 0; over()
func fire():
	var w: Dictionary = Data.GUN[gun]
	if re > 0:
		if w.num > 1 and mag[gun] > 0: re = 0
		else: return
	if mag[gun] <= 0:
		if w.give and ammo[gun] <= 0:
			sfx.play("empty"); cd = .25
			for i in range(3, -1, -1): var k: String = Data.GN[i]; if mag.has(k) and (not Data.GUN[k].give or ammo[k] > 0 or mag[k] > 0): set_gun(k); return
		reload(); return
	cd = w.cd / (1 + lv("rate") * .15); mag[gun] -= 1; sfx.play(gun, .85); rec = 1; shake = maxf(shake, w.kick * .7)
	var o := eye(); cam.position = o; cam.rotation = Vector3(pitch, yaw, 0); var bd := tap_dir(o); var tw0: float = ray_world(o, bd)[0]; var ld := bd * cam.basis; aim_r = Vector2(atan2(-ld.x, -ld.z), asin(clampf(ld.y, -1, 1)))
	var mz: Vector3 = cam.global_transform * (w.pos + Basis.from_euler(Vector3(aim_r.y, aim_r.x, 0), EULER_ORDER_YXZ) * Vector3(0, .036, w.mz) * GS); flash_l.position = mz; flash_l.light_energy = 3; flash_q.visible = true; flash_q.set_meta("t", .05); fx.burst("smoke", mz, Color(.5, .5, .5, .16), 2, .8, .35, .5); if gun != "rocket": fx.burst("spark", mz, Color(3, 1.8, .7), 4, 5, .035, .18, bd, 25)
	if gun == "rocket":
		var m := Models.make("rocket", false); add_child(m); m.scale = Vector3.ONE * 1.3; var dd: Vector3 = (o + bd * maxf(3, tw0) - mz).normalized(); m.position = mz; m.look_at(mz - dd); var l := OmniLight3D.new(); l.light_color = Color(1, .6, .25); l.omni_range = 6; l.light_energy = 3; m.add_child(l); rockets.append({m = m, d = dd, l = 4.0, s = 0.0}); return
	for i in int(w.num):
		var s: float = w.spread * (1 + minf(1, vel.length() / 8) * .6); var d := (bd + Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))).normalized(); var rw := ray_world(o, d); var tw: float = rw[0]; var hs := []
		for e in foes: var h := ray_foe(e, o, d); if h[0] < tw: hs.append([h[0], h[1], e])
		hs.sort_custom(func(a, b): return a[0] < b[0]); var end := tw; var n := lv("pierce")
		for h in hs:
			hurt(h[2], w.dmg * (1 + lv("dmg") * .2) * (maxf(.35, 1.15 - h[0] * .04) if w.num > 1 else 1.0), h[1], d, o + d * h[0], i > 2); n -= 1
			if n < 0: end = h[0]; break
		var q := o + d * end; if i < 4: fx.tracer(mz, q)
		if end == tw and tw < 89:
			if i < 3: fx.burst("spark", q, Color(2.5, 1.6, .8), 5, 4, .04, .3, -d + Vector3.UP, 50); fx.burst("dirt", q, Color("8a9086") if rw[1] != null else Color("4a3c2c"), 4, 3, .06, .5)
			if rw[1] is Dictionary and rw[1].fuse <= 0: rw[1].fuse = .06
	purge()
func purge(): foes = foes.filter(func(e): return not e.dead)
func reload():
	var w: Dictionary = Data.GUN[gun]
	if re > 0 or mag[gun] >= mag_of(gun) or (w.give and ammo[gun] <= 0): return
	re_t = w.load * pow(.8, lv("load")); re = re_t; sfx.play("reload0")
func loaded():
	var n: int = mag_of(gun) - mag[gun]
	if Data.GUN[gun].give: n = mini(n, ammo[gun]); ammo[gun] -= n
	mag[gun] += n; sfx.play("reload1")
func set_gun(k: String):
	if k == gun or not mag.has(k): return
	gun = k; re = 0; swap = 1; cd = maxf(cd, .25); sfx.play("swap")
func throw_nade():
	if mode != "play" or gren <= 0: return
	gren -= 1; var p := minf(1.4, pitch + .22); var d := Vector3(-sin(yaw) * cos(p), sin(p), -cos(yaw) * cos(p)); var m := Models.make("grenade", true); add_child(m); m.position = eye() + d * .5; nades.append({m = m, v = d * 15, l = 1.5}); sfx.play("throw")
func jump(): if mode == "play" and ground: vel.y = 6.6; ground = false

# ---------- 觸控 ----------
func _unhandled_input(ev):
	if mode != "play": return
	var sz := get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		if ev.pressed:
			var b := hud.button_at(ev.position)
			if b != "": hud.press(b); return
			if ev.position.x < sz.x * .36 and ev.position.y > sz.y * .42 and stick.is_empty(): stick = {i = ev.index, p = ev.position, d = Vector2.ZERO, far = 0.0, t = time}
			elif look.is_empty(): look = {i = ev.index, p0 = ev.position, p = ev.position, t = 0.0, drag = false, gun = false}
			else: tap_at(ev.position)
		else:
			if stick.get("i", -1) == ev.index:
				if stick.far < 14 and time - stick.t < .25: tap_at(stick.p)
				stick = {}
			if look.get("i", -1) == ev.index:
				if not look.drag and not look.gun: tap_at(look.p0)
				look = {}
	elif ev is InputEventScreenDrag:
		if stick.get("i", -1) == ev.index: stick.d = ev.position - stick.p; stick.far = maxf(stick.far, stick.d.length())
		if look.get("i", -1) == ev.index:
			if not look.gun and not look.drag and ev.position.distance_to(look.p0) > 16: look.drag = true; look.p = ev.position
			if look.drag: turn(ev.position - look.p)
			if look.drag or look.gun: look.p = ev.position
func tap_at(p: Vector2): tap = p; shot = .35
func turn(d: Vector2): yaw -= d.x * .0052 * sens; pitch = clampf(pitch - d.y * .0052 * sens, -1.45, 1.45); sway = (sway + Vector2(-d.x, d.y) * .0003).clampf(-.05, .05)

# ---------- 每幀 ----------
func _process(d: float):
	d = minf(d, .04)
	if mode == "play": step(d)
	elif mode == "menu":
		time += d; yaw = sin(time * .35) * .04
		for e in foes: e.ph += d * (6.0 if e.fly else 2.2); e.pose(); if e.fly: e.position.y = e.h + sin(time * 2) * .12
	elif mode == "over" and not won: pos.y = maxf(-1.2, pos.y - d * 1.6)
	if mode != "pause" and mode != "up": effects(d)
	world.tick(d, pos); camera(d); hud.queue_redraw(); perf(d)
func perf(d: float):
	if quality != 0 or mode != "play" or headless: return
	ft += d; fc += 1
	if fc >= 100:
		var f := fc / ft; ft = 0; fc = 0
		if f < 42 and auto_scale > .5: auto_scale -= .12; apply_quality()
		elif f > 57.5 and auto_scale < .98: auto_scale = minf(1, auto_scale + .04); apply_quality()
func effects(d: float):
	shake = maxf(0, shake - d * 1.2); flash_l.light_energy *= pow(1e-9, d)
	if flash_q.visible: var t: float = flash_q.get_meta("t") - d; flash_q.set_meta("t", t); flash_q.visible = t > 0
	var keep: Array[Foe] = []
	for e in dead:
		if e.corpse(d): e.queue_free()
		else: keep.append(e)
	dead = keep
func camera(d: float):
	var w: Dictionary = Data.GUN[gun]; var v := Vector2(vel.x, vel.z).length(); var mv := minf(1, v / 5) * (1.0 if ground else .2); rec = maxf(0, rec - d * (3.2 if w.cd > .5 else 8.5)); swap = maxf(0, swap - d * 4.5); sway = sway.lerp(Vector2.ZERO, minf(1, d * 9)); var s := shake * .05
	var bk := 2.9 if mode == "over" and not won else 0.0
	cam.position = eye() + Vector3(0, sin(bob * 2) * .035 * mv, 0); cam.rotation = Vector3(pitch + randf_range(-s, s) + rec * w.kick * .35, yaw + randf_range(-s, s), randf_range(-s, s) * .6 + minf(1, bk) * .5)
	var a := Vector2.ZERO
	if tap.x >= 0 and mode == "play": a = aim_r
	view.rotation.y += (a.x + sway.x * 2 - view.rotation.y) * minf(1, d * 22); var r := sin((1 - re / re_t) * PI) if re > 0 else 0.0
	var tx: float = a.y + sway.y * 2 + rec * .13 - r * .55 - swap * .6; view.rotation.x += (tx - view.rotation.x) * minf(1, d * 26); view.rotation.z = r * .45
	view.position = w.pos + Vector3(sin(bob) * .012 * mv + sway.x, -absf(cos(bob)) * .012 * mv - r * .1 - swap * .25 + sin(time * 1.6) * .0025, rec * (.1 if w.cd > .5 else .05)); view.visible = mode != "over" or won
	for k in guns: guns[k].visible = k == gun
	flash_q.position = Vector3(0, .036, w.mz - .06) * GS
	if flash_q.visible: flash_q.scale = Vector3.ONE * (1.5 if w.num > 1 or gun == "rocket" else 1.0) * randf_range(.8, 1.2)
func floor_at(x: float, z: float, y: float) -> float:
	var f := 0.0
	for o in world.cols: if y >= o[3] - .12 and o[3] < 2 and Vector2(o[0] - x, o[1] - z).length() < o[2] + .2: f = maxf(f, o[3])
	for o in barrels: if y >= .93 and Vector2(o.x - x, o.z - z).length() < .6: f = maxf(f, 1.05)
	return f
## 把圓推離障礙物；回傳最後一次碰撞法線
func push(p: Vector3, r: float, y: float) -> Array:
	var n := Vector2.ZERO; var hb = null
	for o in world.cols:
		if y >= o[3] - .12: continue
		var dx := p.x - o[0]; var dz := p.z - o[1]; var m := r + o[2]
		if dx * dx + dz * dz < m * m: var k := maxf(.001, sqrt(dx * dx + dz * dz)); n = Vector2(dx, dz) / k; p.x = o[0] + n.x * m; p.z = o[1] + n.y * m
	for o in barrels:
		if y >= .93: continue
		var dx: float = p.x - o.x; var dz: float = p.z - o.z; var m := r + .36
		if dx * dx + dz * dz < m * m: var k := maxf(.001, sqrt(dx * dx + dz * dz)); n = Vector2(dx, dz) / k; p.x = o.x + n.x * m; p.z = o.z + n.y * m; hb = o
	p.x = clampf(p.x, .7 - HALF, HALF - .7); p.z = clampf(p.z, .7 - HALF, HALF - .7); return [p, n, hb]
func step(d: float):
	time += d; cd -= d; inv -= d; safe += d; if safe > 3 and hp < max_hp(): hp = minf(max_hp(), hp + d * 7)
	if combo_t > 0: combo_t -= d; if combo_t <= 0: combo = 0
	if re > 0: re -= d; if re <= 0: re = 0; loaded()
	# 移動
	var mv := Vector2.ZERO; var run := false
	if not stick.is_empty(): mv = stick.d / maxf(56, stick.d.length()); run = stick.d.length() > 84 and mv.y < -.5; if stick.d.length() < 8: mv = Vector2.ZERO
	var spd := (7.2 if run else 5.0) * (1 + lv("speed") * .1); var tv := Vector3(mv.x * cos(yaw) + mv.y * sin(yaw), 0, -mv.x * sin(yaw) + mv.y * cos(yaw)) * spd; var k := 1 - pow(1e-5 if ground else .05, d)
	vel.x += (tv.x - vel.x) * k; vel.z += (tv.z - vel.z) * k; vel.y -= 18 * d; pos += vel * d; var ps := push(pos, .38, pos.y); pos = ps[0]; var fl := floor_at(pos.x, pos.z, pos.y + .1)
	if pos.y <= fl: pos.y = fl; vel.y = 0; ground = true
	elif pos.y > fl + .05: ground = false
	if ground: var ob := bob; bob += Vector2(vel.x, vel.z).length() * d * 1.75; if floori(ob / PI) != floori(bob / PI): sfx.play("step%d" % (randi() % 3), .5)
	# 手指按住：朝手指位置連射，靠近左右邊緣時轉身
	if not look.is_empty():
		look.t += d; if not look.drag and look.t > .22: look.gun = true
		if look.gun: tap = look.p; shot = .05; var x: float = look.p.x / get_viewport().get_visible_rect().size.x * 2 - 1; if absf(x) > .72: yaw -= signf(x) * (absf(x) - .72) * 6 * d
	if shot > 0:
		if cd <= 0:
			var n: int = mag[gun]; var g := gun; fire(); shot = 0.0 if (g == gun and mag[gun] < n) or re <= 0 else maxf(shot, .05)
		else: shot -= d
	if mode != "play": return
	# 波次
	wave.t -= d
	if wave.t <= 0:
		if wave.boss != "":
			var x := clampf(pos.x - sin(yaw) * 16, 4 - HALF, HALF - 4); var z := clampf(pos.z - cos(yaw) * 16, 4 - HALF, HALF - 4)
			if Vector2(x - pos.x, z - pos.z).length() < 9: x = 0; z = -9 if pos.z > 0 else 9
			var b: String = wave.boss; wave.boss = ""; spawn(b, x, z); wave.t = 4.0
		elif wave.left > 0 and foes.size() < wave.cap: spawn(pool(wave.n), INF, INF, false); wave.left -= 1; wave.t = wave.gap * randf_range(.6, 1.3)
	projectiles(d)
	if mode != "play": return
	purge()
	for i in foes.size():
		if i < foes.size() and not foes[i].dead: ai(foes[i], i, d)
		if mode != "play": return
	items(d)
	if foes.is_empty() and wave.left == 0 and wave.boss == "": wave.end += d; if wave.end > 1.8: wave_done()
func projectiles(d: float):
	for o in barrels.duplicate():
		if o.fuse > 0: o.fuse -= d; if o.fuse <= 0: barrels.erase(o); o.m.queue_free(); boom(Vector3(o.x, .5, o.z), 5, 260)
	for o in nades:
		o.l -= d; o.v.y -= 16 * d; var p: Vector3 = o.m.position + o.v * d; o.m.rotation += Vector3(9, 4, 0) * d
		if p.y < .09: p.y = .09; o.v *= Vector3(.6, -.4, .6)
		for c in world.cols:
			if p.y < c[3]:
				var v := Vector3(p.x - c[0], 0, p.z - c[1]); var l := v.length(); if l < c[2] + .1: v /= maxf(l, .01); p.x = c[0] + v.x * (c[2] + .1); p.z = c[1] + v.z * (c[2] + .1); o.v -= v * 1.5 * o.v.dot(v)
		o.m.position = p; if o.l <= 0: o.m.queue_free(); boom(p, 5.5, 280, true)
	nades = nades.filter(func(o): return o.l > 0)
	for o in rockets:
		o.l -= d; o.s -= d; var p: Vector3 = o.m.position; var st := 32 * d; var t: float = ray_world(p, o.d)[0]
		if o.s <= 0: o.s = .03; fx.burst("smoke", p, Color(.4, .4, .42, .4), 2, .5, .7, .9)
		for e in foes: t = minf(t, ray_foe(e, p, o.d, .1)[0])
		if t < st or o.l <= 0: o.l = 0; o.m.queue_free(); boom(p + o.d * minf(t, st), 5.2, Data.GUN.rocket.dmg, true)
		else: o.m.position = p + o.d * st
	rockets = rockets.filter(func(o): return o.l > 0)
	for o in goo:
		o.l -= d; var p: Vector3 = o.m.position + o.v * d; o.m.position = p; var h := p.y < 0
		for c in world.cols: if p.y < c[3] and Vector2(p.x - c[0], p.z - c[1]).length() < c[2] + .1: h = true
		if Vector2(p.x - pos.x, p.z - pos.z).length() < .5 and p.y > pos.y and p.y < pos.y + 1.95: h = true; hurt_me(o.k[3], o.f)
		if h or o.l <= 0: o.l = 0; o.m.queue_free(); fx.burst("goo", Vector3(p.x, maxf(.1, p.y), p.z), o.k[0], 9, 3.5, .12, .6); fx.splat(p, (o.k[0] as Color).darkened(.45), .9); sfx.at("splash", p, .5)
	goo = goo.filter(func(o): return o.l > 0)
func spit(e: Foe, v: float, a := 0.0):
	var y: float = e.hit[4] * .6 + .1; var q := Vector2(pos.x - e.position.x, pos.z - e.position.z); var l := maxf(1, q.length()); var n := (q / l).rotated(a); var r: float = e.hit[3] + .1; var m := MeshInstance3D.new(); m.mesh = fx.ball; m.scale = Vector3.ONE * .32; var sh: Array = Data.SHOT[e.b.spit]; m.scale = Vector3.ONE * sh[2] * (1.5 if e.boss else 1.0); var mt := StandardMaterial3D.new(); mt.albedo_color = sh[0]; mt.emission_enabled = true; mt.emission = sh[1]; mt.emission_energy_multiplier = 1.6; mt.roughness = .1; m.material_override = mt; m.cast_shadow = 0
	var li := OmniLight3D.new(); li.light_color = sh[0]; li.omni_range = 4; li.light_energy = 1.5; m.add_child(li); add_child(m); m.position = Vector3(e.position.x + n.x * r, y, e.position.z + n.y * r); goo.append({m = m, v = Vector3(n.x * v, (pos.y + 1.3 - y) / maxf(.2, (l - r) / v), n.y * v), l = 5.0, f = e.position, k = sh}); sfx.at("spit", m.position)
func ai(e: Foe, i: int, d: float):
	var b := e.b; e.fl = maxf(0, e.fl - d); var to := Vector3(pos.x - e.position.x, 0, pos.z - e.position.z); var q := maxf(.001, to.length()); to /= q
	if e.rise > 0: e.rise = maxf(0, e.rise - d); e.ph += d * 5; e.pose(); return
	var v := e.sp; var u := to; e.cd -= d; var reach: float = e.hit[3] + (1.6 if e.boss else 1.05); e.moan -= d
	if e.moan < 0: e.moan = randf_range(4, 9); sfx.at("bat" if e.fly else "moan%d" % (randi() % 3), e.position + Vector3.UP * 1.5, .9, .6 if e.boss else (1.25 if e.t == "runner" else 1.0))
	if e.fear > 0: e.fear -= d; u = -to
	if e.atk > 0:
		v *= .15; e.atk -= d
		if e.atk <= 0 and q < reach + .35 and (pos.y < 1.6 or e.boss or e.fly): e.kb -= to * 2; hurt_me(b.dmg, e.position); if mode != "play": return
	elif b.dmg == 0 and q < e.hit[3] + 1.7: v = 0 # 殭屍只會圍著你搖晃，不咬人
	elif q < reach and e.fear <= 0 and e.st == "": v = 0; if time > e.next: e.atk = .45; e.next = time + .95; sfx.at("bat" if e.fly else "attack", e.position + Vector3.UP * 1.5, .8, .65 if e.boss else 1.0)
	if b.has("spit") and not e.boss and e.atk <= 0:
		if q < 9: v = -e.sp if q < 5 else 0.0
		if e.cd <= 0 and q < 20: e.cd = randf_range(3.6, 5.2); spit(e, 6.5)
	if e.fly:
		if q > 2: var w := sin(time * 2.4 + e.ph * .1) * .8; u = Vector3(to.x - to.z * w, 0, to.z + to.x * w)
		e.h += ((pos.y + 1.45 if q < 5 else 2.9 + sin(time * 3 + i) * .4) - e.h) * minf(1, d * 2.4)
	if e.boss:
		var mad := e.hp < e.mx * .5
		if e.st == "wind":
			v = 0; e.atk = 0; e.tm -= d
			if e.tm <= 0:
				if e.kind == "slam": e.st = ""; ring(e.position)
				else: e.st = "rush"; e.tm = 1.1; e.u = to; sfx.at("roar", e.position, 1.4)
		elif e.st == "rush":
			v = 9.5 if mad else 8.0; u = e.u; e.atk = 0; e.tm -= d
			if q < reach: hurt_me(b.dmg, e.position); e.st = ""; if mode != "play": return
			if e.tm <= 0: e.st = ""
		elif e.cd <= 0:
			e.cd = 3.8 if mad else 5.0; var r := randf()
			if r < .35 and q > 5 and b.dmg > 0: e.st = "wind"; e.kind = "rush"; e.tm = .8; sfx.at("attack", e.position, 1.4, .5)
			elif not b.has("spit") or r < .6: e.st = "wind"; e.kind = "slam"; e.tm = .75; sfx.at("attack", e.position, 1.4, .5)
			elif r < .82: for a in ([-.3, -.15, 0, .15, .3] if mad else [-.2, 0, .2]): spit(e, 8, a)
			elif foes.size() < 18:
				for k in (3 if mad else 2): spawn(Data.MAPS[world.map].minion.pick_random(), clampf(e.position.x + randf_range(-5, 5), 2 - HALF, HALF - 2), clampf(e.position.z + randf_range(-5, 5), 2 - HALF, HALF - 2))
				sfx.at("roar", e.position, 1.4)
	var p := e.position + (u * v + e.kb) * d; e.kb *= pow(.003, d); e.yaw = lerp_angle(e.yaw, atan2(u.x, u.z) if e.st == "rush" else atan2(to.x, to.z), minf(1, d * 7)); e.ph += d * (6.0 if e.fly else 1.3 + absf(v) * (1.15 if e.boss else 1.9))
	for j in range(i + 1, foes.size()):
		var o := foes[j]; if o.rise > 0 or o.fly != e.fly: continue
		var x := p.x - o.position.x; var z := p.z - o.position.z; var m: float = e.hit[3] + o.hit[3] + .25; var l := x * x + z * z
		if l < m * m and l > 0: l = sqrt(l); var f := (m - l) / l * .4; var w: float = o.hit[3] / (e.hit[3] + o.hit[3]); p.x += x * f * w; p.z += z * f * w; o.position.x -= x * f * (1 - w); o.position.z -= z * f * (1 - w)
	if not e.fly:
		var r := push(p, e.hit[3] * .85, 0); p = r[0]; var n: Vector2 = r[1]
		if n != Vector2.ZERO: var s := 1.0 if u.x * -n.y + u.z * n.x >= 0 else -1.0; p += Vector3(-n.y, 0, n.x) * s * absf(v) * d * .9; if e.boss and r[2] != null and r[2].fuse <= 0: r[2].fuse = .05
		var a := Vector2(p.x - pos.x, p.z - pos.z); var l := maxf(.01, a.length()); var mn: float = e.hit[3] + .55; if l < mn and pos.y < e.hit[4]: p.x = pos.x + a.x / l * mn; p.z = pos.z + a.y / l * mn
	p.y = e.h; e.position = p; e.pose()
func ring(p: Vector3):
	var m := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = .93; tm.outer_radius = 1.0; tm.rings = 48; tm.ring_segments = 6; m.mesh = tm; var mt := StandardMaterial3D.new(); mt.shading_mode = 0; mt.albedo_color = Color(3, 1.5, .4, .85); mt.transparency = 1; mt.blend_mode = 1; m.material_override = mt; m.position = Vector3(p.x, .15, p.z); m.cast_shadow = 0; add_child(m); rings.append({p = p, r = 1.0, m = m, hit = false}); sfx.at("boom", p, 1.4, .8); shake = .45; vibrate(80); fx.burst("dirt", p, Color("4a3c2c"), 26, 9, .28, 1.0, Vector3.UP, 70); fx.burst("smoke", p, Color(.3, .3, .26, .5), 10, 7, 2.2, 1.2, Vector3.UP, 88)
func items(d: float):
	for o in rings:
		o.r += d * 8.5; o.m.scale = Vector3(o.r, 2.2, o.r)
		if not o.hit and absf(Vector2(pos.x - o.p.x, pos.z - o.p.z).length() - o.r) < .5 and pos.y < .45: o.hit = true; hurt_me(10, o.p); if mode != "play": return
		if o.r > 17: o.m.queue_free()
	rings = rings.filter(func(o): return o.r <= 17)
	for o in loot:
		o.l -= d; var v := Vector3(pos.x - o.p.x, 0, pos.z - o.p.z); var q := maxf(.001, v.length()); if q < 2.6 or wave.end > 0: o.p += v * minf(1, (22.0 if wave.end > 0 else 7.0) * d / q)
		o.m.position = o.p + Vector3.UP * sin(time * 3 + o.p.x) * .07; o.m.rotation.y += d * 1.6; o.m.visible = o.l > 5 or fmod(o.l * 6, 2) > 1
		if q < .9:
			o.l = 0; sfx.play("pick")
			match o.k:
				"hp": hp = minf(max_hp(), hp + 25); hud.pop("生命 +25")
				"nade": gren += 1; hud.pop("手榴彈 +1")
				_:
					for k in ammo: ammo[k] = mini(Data.GUN[k].max, ammo[k] + ceili(Data.GUN[k].give * .5))
					hud.pop("彈藥補充")
		if o.l <= 0: o.m.queue_free()
	loot = loot.filter(func(o): return o.l > 0)
