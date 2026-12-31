extends Node3D
func _ready():
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(.09, .16, .18); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.6, .8, .85); env.ambient_light_energy = .6; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.glow_enabled = true
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 35, 0); l.light_energy = 2.2; l.light_color = Color(1, .95, .85); l.shadow_enabled = true; add_child(l)
	var c := Camera3D.new(); add_child(c); c.fov = 40; var o := 0
	var sets := [["mummy", "skeleton", "scorpion", "spider"], ["yeti", "snowman", "shroom", "fskull"], ["golem", "crystal", "cactus", "column", "vent"], ["temple", "cabin", "mhouse"], ["pine0", "pine1", "mush0", "mush1", "mush2", "spire0", "spire1"], ["obelisk", "ribs", "swall", "lfence"]]
	var gap := [1.7, 1.8, 2.5, 8.5, 3.6, 3.0]; var cams := [Vector3(0, 1.6, 5.4), Vector3(0, 1.6, 6), Vector3(0, 2.4, 9.8), Vector3(0, 5, 23), Vector3(0, 4, 20), Vector3(0, 2.2, 9)]
	for i in sets.size():
		var r := Node3D.new(); add_child(r); var n: int = sets[i].size()
		for k in n:
			var m := Models.make(sets[i][k], true, 999.0); r.add_child(m); m.position = Vector3((k - (n - 1) / 2.0) * gap[i], 1.3 if sets[i][k] in ["bat", "fskull"] else 0.0, 0); m.rotation.y = -.45
		c.position = cams[i]; c.look_at(Vector3(0, cams[i].y * .75 if i < 4 else 0.0, 0))
		for k in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/v%d.jpg" % i); r.queue_free()
	get_tree().quit()
