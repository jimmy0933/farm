extends Node
## 截圖檢查：godot --path . res://tests/shots.tscn  -> /tmp/s*.jpg
var g: Game
func snap(n: String, frames := 5):
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/s_%s.jpg" % n, .92)
func _ready():
	seed(5); g = load("res://main.tscn").instantiate(); add_child(g); g.quality = 1; g.apply_quality(); var w := OS.get_cmdline_user_args()
	if w.is_empty() or "menu" in w: await snap("menu", 8)
	var full := {ammo = {shotgun = 20, smg = 100, rocket = 4}, mag = {pistol = 12, shotgun = 6, smg = 32, rocket = 2}, gun = "smg", score = 2300, kills = 80}
	if w.is_empty() or "fight" in w:
		g.new_game({wave = 6, p = full}); g.wave.t = 99; g.inv = 99
		for a in [["walker", -1.2, 3], ["runner", 1.2, 3.4], ["brute", -3.2, .5], ["spitter", 3, 0], ["bat", .3, 3], ["slime", 2.6, 4], ["walker", 0, -4], ["runner", -2, -6], ["walker", -4.5, -3]]: var e := g.spawn(a[0], a[1], a[2], true); e.sp = 0; e.h = 2.3 if e.fly else 0.0
		await snap("fight", 5); g.tap_at(Vector2(520, 330)); await snap("fire", 1)
		g.boom(Vector3(0, .3, -2), 5, 1); await snap("boom", 4)
	if w.is_empty() or "boss" in w:
		g.new_game({wave = 10, p = full.merged({gun = "rocket"}, true)}); g.wave.t = 99; g.wave.boss = ""; g.inv = 99; for a in [["troll", -2.6, 1], ["king", 2.0, 2.0]]: var e := g.spawn(a[0], a[1], a[2], true); e.sp = 0; e.cd = 99
		await snap("boss", 5)
	if w.is_empty() or "view" in w:
		g.new_game({p = full}); g.wave.t = 99; g.gun = "shotgun"; g.clear_all(); g.yaw = 2.2; await snap("view", 5); g.gun = "pistol"; g.yaw = .75; await snap("view2", 5)
	if w.is_empty() or "ui" in w:
		g.set_mode("up"); await snap("cards", 4); g.kills = 91; g.set_mode("over"); g.hud.show_end(true); await snap("end", 5); g.menu(); g.hud.maps(); await snap("maps", 5); g.god = true; g.hud.settings(func(): pass); await snap("set", 5)
	get_tree().quit()
