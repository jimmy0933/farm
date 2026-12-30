class_name Fx extends Node3D
## 粒子、爆炸、彈道、噴濺痕跡
var ball := SphereMesh.new(); var quad := QuadMesh.new(); var shrink := Curve.new(); var grow := Curve.new(); var fade := Gradient.new()
var m := {}; var splats: Array[MeshInstance3D] = []; var si := 0; var trs: Array[MeshInstance3D] = []; var ti := 0; var boom_l := OmniLight3D.new(); var live := 0
static func bill(tx: String, add := false, soft := 0.0) -> StandardMaterial3D:
	var k := StandardMaterial3D.new(); k.albedo_texture = load("res://assets/tex/fx/%s.png" % tx); k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; k.vertex_color_use_as_albedo = true; k.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; k.billboard_keep_scale = true; k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if add: k.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; k.disable_fog = true
	return k
func _ready():
	ball.radius = .5; ball.height = 1.0; ball.radial_segments = 8; ball.rings = 4; shrink.add_point(Vector2(0, 1)); shrink.add_point(Vector2(.6, .85)); shrink.add_point(Vector2(1, 0)); grow.add_point(Vector2(0, .35)); grow.add_point(Vector2(1, 1)); fade.set_color(0, Color.WHITE); fade.set_color(1, Color(1, 1, 1, 0))
	var g := StandardMaterial3D.new(); g.vertex_color_use_as_albedo = true; g.roughness = .15; g.vertex_color_is_srgb = true; m.goo = g
	var d := StandardMaterial3D.new(); d.vertex_color_use_as_albedo = true; d.vertex_color_is_srgb = true; m.dirt = d
	m.smoke = bill("smoke"); m.fire = bill("smoke", true); m.spark = bill("soft", true)
	var sm := StandardMaterial3D.new(); sm.albedo_texture = load("res://assets/tex/fx/splat.png"); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.roughness = .12; sm.render_priority = -1
	var pm := PlaneMesh.new(); pm.size = Vector2(1, 1)
	for i in 36: var q := MeshInstance3D.new(); q.mesh = pm; q.material_override = sm.duplicate(); q.visible = false; q.cast_shadow = 0; add_child(q); splats.append(q)
	var tm := StandardMaterial3D.new(); tm.shading_mode = 0; tm.albedo_color = Color(3, 2.1, 1.0, .8); tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.disable_fog = true
	var bm := BoxMesh.new(); bm.size = Vector3(.012, .012, 1)
	for i in 12: var q := MeshInstance3D.new(); q.mesh = bm; q.material_override = tm; q.visible = false; q.cast_shadow = 0; q.set_meta("l", 0.0); add_child(q); trs.append(q)
	boom_l.light_color = Color(1, .55, .2); boom_l.omni_range = 16; boom_l.light_energy = 0; add_child(boom_l)
func burst(kind: String, pos: Vector3, col: Color, n: int, spd: float, size: float, life: float, dir := Vector3.UP, spread := 80.0):
	if live > 45: return
	var p := CPUParticles3D.new(); p.one_shot = true; p.explosiveness = .95; p.amount = n; p.lifetime = life; p.lifetime_randomness = .4; p.direction = dir; p.spread = spread; p.initial_velocity_min = spd * .25; p.initial_velocity_max = spd; p.color = col
	p.scale_amount_min = size * .4; p.scale_amount_max = size; p.cast_shadow = 0; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = size * .6
	if kind == "goo" or kind == "dirt": p.mesh = ball; p.gravity = Vector3(0, -13, 0); p.scale_amount_curve = shrink
	else:
		p.mesh = quad; p.angle_max = 360; p.color_ramp = fade
		if kind == "spark": p.gravity = Vector3(0, -9, 0); p.scale_amount_curve = shrink
		else: p.gravity = Vector3(0, 1.2, 0); p.damping_min = spd * .8; p.damping_max = spd * 1.4; p.scale_amount_curve = grow
	p.material_override = m[kind]; add_child(p); p.global_position = pos; p.emitting = true; live += 1; p.finished.connect(func(): live -= 1; p.queue_free())
func splat(pos: Vector3, col: Color, size: float):
	var q := splats[si]; si = (si + 1) % splats.size(); q.visible = true; q.position = Vector3(pos.x, .015 + si * .0006, pos.z); q.rotation.y = randf() * 6; q.scale = Vector3.ONE * size; (q.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, .85)
func tracer(a: Vector3, b: Vector3):
	if a.distance_to(b) < .6: return
	var q := trs[ti]; ti = (ti + 1) % trs.size(); q.look_at_from_position((a + b) / 2, b, Vector3.UP if absf((b - a).normalized().y) < .98 else Vector3.RIGHT); q.scale.z = a.distance_to(b); q.visible = true; q.set_meta("l", .055)
func boom(p: Vector3, r: float):
	burst("fire", p + Vector3.UP * .5, Color(3.2, 1.35, .35, .9), 16, r * 1.5, r * .8, .5); burst("smoke", p + Vector3.UP * .7, Color(.13, .14, .14, .75), 14, r * .9, r * .95, 1.7); burst("spark", p + Vector3.UP * .4, Color(4, 2.2, .7), 30, r * 3.2, .13, .9); burst("dirt", p, Color("4a3c2e"), 16, 8, .16, 1.0, Vector3.UP, 50)
	splat(p, Color(.02, .02, .02), r * .9); boom_l.position = p + Vector3.UP * 1.4; boom_l.light_energy = 14
func reset(): for q in splats: q.visible = false
func _process(d):
	boom_l.light_energy *= pow(.004, d)
	for q in trs:
		if q.visible:
			var l: float = q.get_meta("l") - d; q.set_meta("l", l); q.scale.x = maxf(.05, l / .055); q.scale.y = q.scale.x
			if l <= 0: q.visible = false
