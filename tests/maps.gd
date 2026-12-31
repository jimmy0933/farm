extends Node
## 每張地圖的畫面與選單縮圖：res://tests/maps.tscn -- 0..4 [boss]  -> /tmp/m_*.jpg、/tmp/thumb_*.jpg
var g: Game
func snap(n: String):
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/tmp/%s.jpg" % n, .92)
func put(t: String, x: float, z: float, h := 0.0): var e := g.spawn(t, x, z, true); e.sp = 0; e.h = h; e.cd = 99; e.yaw = atan2(-x, 8 - z); e.position = Vector3(x, h, z)
func _ready():
	seed(7); var i := int(OS.get_cmdline_user_args()[0]); g = load("res://main.tscn").instantiate(); add_child(g); g.quality = 1; g.apply_quality()
	g.new_game({wave = i * 5 + 1, p = {ammo = {shotgun = 20, smg = 90}, mag = {pistol = 12, shotgun = 6, smg = 32}, gun = "smg"}}); g.wave.t = 99; g.inv = 99; g.hud.toast_t = 0
	for c in g.world.cols.duplicate(): if absf(c[0]) < 4 and c[1] > -4 and c[1] < 8: for n in g.world.get_children(): if n is Node3D and Vector2(n.position.x - c[0], n.position.z - c[1]).length() < .1: n.visible = false
	for b in g.barrels: b.m.visible = false
	var s: Array = [[["walker", -1.6, 3.5], ["runner", 1.4, 3], ["slime", 2.8, 4.4], ["bat", .2, 3.4, 2.5], ["spitter", 3.6, 1], ["brute", -3.4, 1]], [["mummy", -1.4, 3.6], ["scorpion", 1.5, 4.6], ["mummy", 3.2, 1.4], ["scorpion", -3.4, 2.4], ["bat", .2, 2.6, 2.5]], [["snowman", -1.6, 3.6], ["yeti", 1.5, 3.0], ["ice", 3.2, 4.2], ["yeti", -4.0, .6], ["snowman", 4.4, 0]], [["skeleton", -1.4, 4.0], ["fskull", .3, 4.2, 2.1], ["magma", 2.7, 4.2], ["skeleton", 2.0, 1.6], ["fskull", -3.0, 2.6, 2.6]], [["shroom", -1.5, 4.0], ["spider", 1.5, 4.3], ["shroom", 3.4, 1.8], ["spider", -3.6, 2.0], ["walker2", .2, .8]]][i]
	if not "boss" in OS.get_cmdline_user_args():
		for q in s: put.callv(q)
		await snap("m_%d" % i)
		g.hud.visible = false; g.view.visible = false; g.set_process(false); await snap("thumb_%d" % i); get_tree().quit(); return
	g.gun = "smg"; g.hud.visible = false
	put(Data.MAPS[i].boss, .6, .6); await snap("mb_%d" % i); get_tree().quit()
