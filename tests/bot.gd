extends Node
## 機器人玩完整場：god=1 驗證 12 波都能推進；god=0 粗估難度
func _ready():
	await get_tree().process_frame
	var god := "god" in OS.get_cmdline_user_args(); var g: Game = load("res://main.tscn").instantiate(); add_child(g); g.set_process(false); g.new_game(); var st := 0; var log_ := []; var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 50000:
		if g.mode == "play":
			st += 1; if god: g.hp = maxf(g.hp, 60)
			var e: Foe = null; var bd := INF
			for f in g.foes: var q := Vector2(f.position.x - g.pos.x, f.position.z - g.pos.z).length(); if q < bd and f.rise <= 0: bd = q; e = f
			g.stick = {}
			if e:
				g.yaw = atan2(-(e.position.x - g.pos.x), -(e.position.z - g.pos.z)) + sin(st * .05) * .03; g.pitch = atan2(e.position.y + (0.0 if e.fly else e.hit[4] * .75) - g.pos.y - 1.62 + sin(st * .07) * .15, bd); g.shot = .05; g.stick = {i = 0, d = Vector2(60 if st % 400 < 200 else -60, 60 if bd < 7 else 0), p = Vector2.ZERO, far = 99.0, t = 0.0}
			if st % 400 == 0: g.throw_nade()
			for r in g.rings: if absf(Vector2(g.pos.x - r.p.x, g.pos.z - r.p.z).length() - r.r) < 2.5: g.jump()
			g.step(.033); g.effects(.033); g.cam.position = g.eye()
			if st > 15000: log_.append("STUCK %d" % g.wave.n); break
			if st % 60 == 0: await get_tree().process_frame
		elif g.mode == "up":
			log_.append("%d:%ds/hp%d" % [g.wave.n, st * .033, g.hp]); st = 0
			if g.wave.n >= 12: break
			g.pick(Data.UP.keys().filter(func(k): return g.lv(k) < Data.UP[k].max).pick_random())
		elif g.mode == "over":
			log_.append("WIN" if g.won else "DEAD@%d" % g.wave.n)
			if not g.won: break
			g.won = false; g.endless = true; g.set_mode("up")
	print("BOT god=%s %s score %d heads %d/%d nodes %d wall %ds" % [god, " ".join(log_), g.score, g.heads, g.kills, get_tree().get_node_count(), (Time.get_ticks_msec() - t0) / 1000]); get_tree().quit()
