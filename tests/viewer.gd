extends Node3D
func _ready():
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(.09, .16, .18); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.6, .8, .85); env.ambient_light_energy = .6; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.glow_enabled = true
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.light_energy = 2.2; l.light_color = Color(1, .95, .85); l.shadow_enabled = true; add_child(l)
	var c := Camera3D.new(); add_child(c); c.fov = 40; var o := 0
	var sets := [["walker", "walker2", "runner", "brute", "spitter"], ["king", "troll", "bat", "slime"], ["tomb0", "tomb1", "tomb2", "tomb3", "tomb4", "lamp", "fence", "pillar", "barrel", "pumpkin", "rock"], ["crypt", "tree0", "tree1", "tree2"], ["gun_pistol", "gun_shotgun", "gun_smg", "gun_rocket"], ["medkit", "ammo", "grenade", "rocket"]]
	var gap := [1.15, 2.3, 1.15, 6.5, .42, .7]; var cams := [Vector3(0, 1.3, 5.2), Vector3(0, 2.4, 9.6), Vector3(0, 1.8, 10), Vector3(0, 4, 24), Vector3(0, .1, 1.7), Vector3(0, .6, 2.4)]
	for i in sets.size():
		var r := Node3D.new(); add_child(r); var n: int = sets[i].size()
		for k in n:
			var m := Models.make(sets[i][k], true, 999.0); r.add_child(m); m.position = Vector3((k - (n - 1) / 2.0) * gap[i], 1.3 if sets[i][k] == "bat" else 0.0, 0); m.rotation.y = -.35 if i < 4 else (.95 if i == 4 else .5)
		c.position = cams[i]; c.look_at(Vector3(0, cams[i].y * .75 if i < 4 else 0.0, 0))
		for k in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/v%d.jpg" % i); r.queue_free()
	get_tree().quit()
