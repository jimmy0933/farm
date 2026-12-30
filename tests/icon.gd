extends Node
## 產生 App 圖示底圖：殭屍王特寫 -> /tmp/icon.png
func _ready():
	var g: Game = load("res://main.tscn").instantiate(); add_child(g); g.clear_all(); g.hud.visible = false; g.view.visible = false; g.set_process(false)
	for m in g.world.mist: m.visible = false
	var e := g.spawn("king", 0, 0, true); e.yaw = .3; e.ph = .6; e.st = "wind"; e.pose(); e.rot("head", .05, 0, .08); e.rot("chest", .1); e.rot("jaw", .5); e.rot("uaL", -1.0, 0, -.5); e.rot("uaR", -1.0, 0, .5)
	var l := OmniLight3D.new(); l.position = Vector3(1.6, 3.4, 2.4); l.light_color = Color(1, .75, .5); l.light_energy = 5; g.add_child(l); g.torch.visible = false
	g.cam.fov = 40; g.cam.position = Vector3(.45, 2.75, 2.7); g.cam.look_at(Vector3(.0, 3.2, 0)); for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("/tmp/icon.png"); get_tree().quit()
