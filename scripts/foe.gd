class_name Foe extends Node3D
## 單一怪物：狀態與骨架動作（AI 移動在 game.gd）
var t := ""; var b: Dictionary; var hp := 0.0; var mx := 0.0; var sp := 0.0; var rise := 0.0; var rise_t := 1.0; var ph := 0.0; var fl := 0.0
var kb := Vector3.ZERO; var cd := 0.0; var atk := 0.0; var st := ""; var kind := ""; var tm := 0.0; var fear := 0.0; var moan := 0.0; var next := 0.0; var yaw := 0.0; var h := 0.0; var u := Vector3.ZERO
var dead := false; var dt := 0.0; var fly := false; var boss := false; var hit: Array; var body: Node3D; var sk: Skeleton3D; var geo: Array[MeshInstance3D] = []; var bi := {}; var side := 1.0; var shown := -1.0; var blob: MeshInstance3D
func setup(type: String, wave: int):
	t = type; b = Data.FOE[type]; boss = b.get("boss", false); fly = b.get("fly", false); hit = b.hit
	hp = b.hp * ((1.0 + maxf(0, wave - 25) * .1) if boss else (1.0 + (wave - 1) * .035)); mx = hp; sp = b.sp * randf_range(.88, 1.15); ph = randf() * 6; cd = randf_range(1.2, 3); moan = randf_range(.5, 5); side = 1.0 if randf() < .5 else -1.0
	body = Models.make(b.get("model", type), true, 34.0 if boss else 13.0); add_child(body); body.scale = Vector3.ONE * b.get("k", 1.0) * (1.0 if boss else randf_range(.95, 1.06))
	if body.has_meta("skel"):
		sk = body.get_meta("skel")
		for i in sk.get_bone_count(): bi[sk.get_bone_name(i)] = i
	blob = World.blob(hit[3] * (3.4 if hit[4] > 1.0 or fly else 3.0)); add_child(blob)
	var c := Color.from_hsv(randf(), randf_range(.0, .45), randf_range(.6, 1.25))
	for m in body.find_children("*", "MeshInstance3D", true, false):
		geo.append(m)
		if b.has("hue") and m.name.begins_with("jelly"): m.set_instance_shader_parameter("hue", b.hue)
		if type.begins_with("walker"): m.set_instance_shader_parameter("cloth_tint", Vector3(c.r, c.g, c.b))
func rot(n: String, x: float, y := 0.0, z := 0.0): sk.set_bone_pose_rotation(bi[n], Quaternion.from_euler(Vector3(x, y, z)))
func flash():
	var v := clampf(fl * 2.2, 0, .16)
	if v != shown: shown = v; for m in geo: m.set_instance_shader_parameter("flash", v)
func pose():
	var s := sin(ph); var c := cos(ph); var a := sin((1.0 - atk / .45) * PI) if atk > 0 else 0.0; var r := rise / rise_t
	rotation.y = yaw; body.position.y = -r * (hit[0] + .5 if hit[4] > 1.0 else 1.2); body.position.x = randf_range(-.06, .06) if st == "wind" else 0.0
	match b.get("rig", t):
		"bug":
			for i in 8: var q := ph * 1.7 + (i % 4) * 1.57 + (PI if i > 3 else 0.0); rot("l%d" % i, sin(q) * .12, cos(q) * .3, maxf(0, sin(q)) * .25 * (1 if i > 3 else -1))
			body.position.y += absf(s) * .02 * b.get("k", 1.0); body.rotation.x = -a * .25 - (.25 if st == "wind" else 0.0)
			if bi.has("q0"): var z := a * .55 - (.35 if st == "wind" else 0.0) + sin(ph * .6) * .08; rot("q0", z, sin(ph * .4) * .15); rot("q1", z * .9); rot("q2", z * .8); rot("cL", 0, -.15 - s * .15 + a * .4); rot("cR", 0, .15 + s * .15 - a * .4)
		"hop":
			var j := absf(sin(ph * .8)); body.position.y += j * .22; body.scale = Vector3(1.05 - j * .08, .94 + j * .1, 1.05 - j * .08); body.rotation.z = sin(ph * .8) * .07
			rot("head", 0, sin(ph * .4) * .3, 0); var v := clampf(1.2 - absf(cd - .2) * 2.0, 0, 1) if cd < 1 else 0.0; rot("aR", -v * 1.6 + s * .15); rot("aL", -s * .15)
		"shroom":
			rot("fL", maxf(0, s) * -.7); rot("fR", maxf(0, -s) * -.7); body.rotation.z = c * .1; body.position.y += absf(c) * .05; rot("cap", sin(ph * .7) * .08 + a * .5, 0, -c * .1); rot("aL", s * .6, 0, -a); rot("aR", -s * .6, 0, a); body.scale = Vector3(1, 1 - (clampf(1 - cd * 2, 0, 1) * .14 if cd < .5 else 0.0), 1)
		"fskull": rot("jaw", .15 + absf(sin(ph * 1.6)) * .3 + a * .5); body.rotation = Vector3(.1 + a * .5, 0, sin(ph * .7) * .15)
		"slime", "mini", "ice", "magma":
			var j := absf(s); var k: float = b.get("k", 1.0); body.position.y += j * .3 * k; body.scale = Vector3(1.08 - j * .16, .86 + j * .28, 1.08 - j * .16) * k
		"bat":
			var w := sin(ph * 3.0) * .75
			rot("wL", 0, 0, -w); rot("wR", 0, 0, w); rot("wL2", 0, 0, -w * .5 - cos(ph * 3) * .35); rot("wR2", 0, 0, w * .5 + cos(ph * 3) * .35); body.rotation.x = .15 + a * .6
		"spitter":
			for i in 6: rot("t%d" % i, sin(ph + i * 1.7) * .22, 0, cos(ph * .8 + i * 2.1) * .16)
			rot("stalk", s * .12, 0, c * .15); rot("root", a * .5, 0, s * .05); body.scale = Vector3(1, 1 + sin(ph * .7) * .03, 1)
		_:
			var run := t == "runner"; var amp := .75 if run else (.36 if not boss else .42); var lim := 0.0 if run or boss else .16 * side
			rot("thL", -s * amp - lim, 0, .03); rot("thR", s * amp + lim, 0, -.03); rot("shL", maxf(0, c) * amp * 1.5 + .08); rot("shR", maxf(0, -c) * amp * 1.5 + .08)
			var up := 0.0
			if r > 0: up = -1.0 - s * .25
			elif st == "wind": up = -1.5
			var lean := (.32 if run else .1) + a * .35 - (r * .3) - (.25 if st == "wind" else 0.0) + (.35 if st == "rush" else 0.0)
			rot("chest", lean + absf(c) * .05, s * .13, s * .06 + lim * .6); rot("head", -lean * .7 + sin(ph * .5) * .1, sin(ph * .37) * .18, sin(ph * .5) * .2 * side); rot("jaw", .1 + maxf(0, sin(ph * 1.3)) * .16 + a * .55 + (.5 if st != "" else 0.0))
			var sw := s * .14
			rot("uaL", .16 + sw + up - a * 1.0 * (1.0 if side > 0 else .6) - lean * .6, .1, -.1); rot("uaR", .02 - sw + up - a * 1.0 - lean * .6, -.1, .1); rot("faL", -.15 - sw * .6 + a * .5, .12, 0); rot("faR", -.1 + sw * .6 + a * .5, -.12, 0)
			sk.set_bone_pose_position(0, sk.get_bone_rest(0).origin + Vector3(0, -absf(c) * .03 * (3 if run else 1), 0))
	blob.position.y = .035 - position.y; blob.transparency = clampf(position.y * .16 + r * .8, 0, .9)
	flash()
func die(head: bool):
	dead = true; dt = 0.0; fl = 0.0; atk = 0.0; st = ""; rise = 0.0; pose(); side = 1.0 if randf() < .72 else -1.0
	if head and not boss and bi.has("jaw"):
		sk.set_bone_pose_scale(bi.head, Vector3.ONE * .001)
		for m in geo: if m.name.begins_with("glow"): m.visible = false
## 倒地、下沉；回傳 true 表示可以移除
func corpse(d: float) -> bool:
	dt += d; var k := minf(1, dt / (.9 if boss else .5)); var e := k * k
	if fly: position.y = maxf(.2, position.y - d * 6); body.rotation.z += d * 7 * (1 - k)
	elif b.get("model", t) == "slime": body.scale = Vector3(1 + e * .7, maxf(.04, 1 - e), 1 + e * .7) * b.get("k", 1.0)
	else:
		body.rotation.x = -e * 1.5 * side; body.position.y = e * .22 * body.scale.y
		if bi.has("uaL"): rot("uaL", -.9 * e, 0, -.7 * e); rot("uaR", -1.1 * e, 0, .8 * e); rot("thL", -.35 * sin(k * PI) - .1, 0, 0); rot("shR", .7 * e, 0, 0); rot("chest", -.2 * e, 0, .1)
	if dt > 2.2: position.y -= d * .45
	return dt > 4.0
func recolor(from: Dictionary):
	if from.has("hue"): b = b.duplicate(); b.hue = from.hue; b.gore = from.gore; for m in geo: if m.name.begins_with("jelly"): m.set_instance_shader_parameter("hue", b.hue)
