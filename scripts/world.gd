class_name World extends Node3D
## 月夜墓園場景：地形、草、建物、燈光、霧。cols = 碰撞圓柱 [x, z, 半徑, 高]
const HALF := 34.0
var cols: Array[PackedFloat32Array] = []; var env := Environment.new(); var moon := DirectionalLight3D.new(); var lamps: Array[OmniLight3D] = []; var grass_m: ShaderMaterial; var grass: Array[MultiMeshInstance3D] = []; var mist: Array[MeshInstance3D] = []; var t := 0.0
const MOON := Vector3(-.45, .5, -.74)
func sm(n: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n)
	for k in p: m.set_shader_parameter(k, p[k])
	return m
func put(n: String, x: float, z: float, r: float, h: float, ry := 0.0, s := 1.0, lod := 16.0) -> Node3D:
	var m := Models.make(n, true, lod); m.position = Vector3(x, 0, z); m.rotation.y = ry; m.scale = Vector3.ONE * s; add_child(m)
	if r > 0:
		var bl := blob(r * (2.9 if r > 1 else 4.2)); bl.position = Vector3(x, .012 + fmod(absf(x * 7.3), .01), z); add_child(bl)
		cols.append(PackedFloat32Array([x, z, r, h]))
	return m
func multi(mesh: Mesh, xf: Array[Transform3D], shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = 1 if shadow else 0; add_child(q); return q
func _ready():
	var noise: Texture2D = load("res://assets/tex/noise.png"); var sky := Sky.new(); sky.sky_material = sm("sky", {noise_t = noise, moon_dir = MOON}); sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(.4, .7, .75); env.ambient_light_sky_contribution = .55; env.ambient_light_energy = 1.2; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.25; env.tonemap_white = 5.0
	env.fog_enabled = true; env.fog_light_color = Color(.06, .16, .18); env.fog_density = .016; env.fog_sky_affect = 0.0; env.fog_height = 1.0; env.fog_height_density = .1; env.fog_sun_scatter = .03
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .03; env.glow_hdr_threshold = 1.05; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 1.5; env.tonemap_exposure = 1.1 # 舊手機備援：OpenGL 算出來偏暗
	env.adjustment_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	moon.look_at_from_position(MOON * 10, Vector3.ZERO); moon.light_color = Color(.78, .9, 1.0); moon.light_energy = 1.6; moon.shadow_enabled = true; moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_blend_splits = true; moon.directional_shadow_max_distance = 38; moon.directional_shadow_split_1 = .28; moon.shadow_bias = .05; moon.shadow_normal_bias = 1.4; moon.shadow_opacity = .92; add_child(moon)
	var fill := DirectionalLight3D.new(); fill.look_at_from_position(Vector3(5, 5, 9), Vector3.ZERO); fill.light_color = Color(1, .86, .7); fill.light_energy = .38; fill.light_specular = .2; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)
	var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); var gm := MeshInstance3D.new(); gm.mesh = pm; gm.cast_shadow = 0; gm.material_override = sm("ground", {grass_a = Models.tex("grass_a"), grass_n = Models.tex("grass_n"), path_a = Models.tex("cobble_a"), path_n = Models.tex("cobble_n"), noise_t = noise}); add_child(gm)
	for c in [[-15, -15, .8], [17, -12, -.95], [-17, 17, 2.3], [16, 18, -2.4]]: put("crypt", c[0], c[1], 3.0, 5, c[2], 1.0, 45.0)
	for p in [[5.5, -3.0], [-5.5, 3.0], [4.5, 17.0], [-6.0, -19.0], [-20.0, 1.5]]:
		put("lamp", p[0], p[1], .16, 3); var l := OmniLight3D.new(); l.position = Vector3(p[0], 2.85, p[1]); l.light_color = Color(1, .62, .25); l.light_energy = 3.2; l.omni_range = 10; l.omni_attenuation = 1.3; add_child(l); lamps.append(l); halo(l.position, 3.4, Color(1, .72, .36, .2))
	var spots := func(n: int, r: float, f: Callable):
		var i := 0
		for k in 900:
			if i >= n: break
			var x := randf_range(3 - HALF, HALF - 3); var z := randf_range(3 - HALF, HALF - 3)
			if Vector2(x, z - 8).length() > 6 and cols.all(func(o): return Vector2(o[0] - x, o[1] - z).length() > o[2] + r + 1.9): f.call(x, z, i); i += 1
	spots.call(10, .5, func(x, z, i): put("tree%d" % (i % 3), x, z, .42, 6, randf() * 6, randf_range(.9, 1.15), 26.0))
	spots.call(40, .5, func(x, z, i): put("tomb%d" % [0, 1, 0, 3, 2, 1, 4, 0][i % 8], x, z, .48, 1.3, randf_range(-.4, .4) + (0.0 if randf() < .6 else PI), randf_range(.92, 1.12)))
	spots.call(9, .3, func(x, z, _i): put("pumpkin", x, z, .32, .5, randf() * 6, randf_range(.8, 1.3)))
	spots.call(12, .5, func(x, z, _i): put("rock", x, z, .5, .4, randf() * 6, randf_range(.6, 1.2)))
	var fx: Array[Transform3D] = []; var px: Array[Transform3D] = []; var n := int(HALF)
	for i in n:
		var a := -HALF + i * 2 + 1.0
		for s in [-1, 1]: fx.append(Transform3D(Basis(), Vector3(a, 0, s * HALF))); fx.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(s * HALF, 0, a)))
	for i in range(0, n + 1, 5): for s in [-1, 1]: px.append(Transform3D(Basis(), Vector3(minf(-HALF + i * 2, HALF), 0, s * HALF))); px.append(Transform3D(Basis(), Vector3(s * HALF, 0, minf(-HALF + i * 2, HALF))))
	multi(Models.data("fence").surf[0].mesh, fx); multi(Models.data("pillar").surf[0].mesh, px)
	for v in 3: # 圍欄外的樹林
		var tx: Array[Transform3D] = []
		for i in 14: var a := (i * 3 + v) / 42.0 * TAU; var d := randf_range(43, 60); tx.append(Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3.ONE * randf_range(1.3, 2.3)), Vector3(cos(a) * d, -.1, sin(a) * d)))
		multi(Models.data("tree%d" % v).surf[1].mesh, tx, false)
	make_grass(); make_far(); make_dress()
	var qm := QuadMesh.new(); qm.size = Vector2(15, 4.6)
	for i in 16:
		var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/fx/smoke.png"); m.albedo_color = Color(.26, .48, .5, .1); m.transparency = 1; m.shading_mode = 0; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 2.0; m.distance_fade_max_distance = 9.0; m.disable_fog = true
		var q := MeshInstance3D.new(); q.mesh = qm; q.material_override = m; q.cast_shadow = 0; q.position = Vector3(randf_range(-32, 32), randf_range(.7, 1.5), randf_range(-32, 32)); add_child(q); mist.append(q)
func make_grass():
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := i * 2.4; var o := Vector3(cos(a), 0, sin(a)) * (.03 + .028 * i); var d := Vector3(cos(a + .6), 0, sin(a + .6)); var w := Vector3(-d.z, 0, d.x) * .0105; var h := .2 + .035 * (i * 5 % 7); var sh := .75 + .06 * (i % 6); var last: Array = []
		for k in 4:
			var y := k / 3.0; var c := o + d * y * y * h * .8 + Vector3.UP * h * y; var cur := [c - w * (1 - y), c + w * (1 - y), y]
			if k > 0:
				for q in [[last[0], last[2]], [last[1], last[2]], [cur[0], y], [last[1], last[2]], [cur[1], y], [cur[0], y]]: st.set_color(Color(sh, sh * 1.05, sh * .9)); st.set_uv(Vector2(0, q[1])); st.set_normal(d * .5 + Vector3.UP * .5); st.add_vertex(q[0])
			last = cur
	var mesh := st.commit(); grass_m = sm("grass", {noise_t = load("res://assets/tex/noise.png")}); mesh.surface_set_material(0, grass_m); var im: Image = (load("res://assets/tex/noise.png") as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	for cx in 6: for cz in 6:
		var xf: Array[Transform3D] = []; var c0 := Vector3(-HALF + (cx + .5) * HALF / 3, 0, -HALF + (cz + .5) * HALF / 3)
		for i in 430:
			var p := c0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * HALF / 6; var w := (im.get_pixel(int(fposmod(p.x * .021, 1) * 511), int(fposmod(p.z * .021, 1) * 511)).r - .5) * 5
			var road := minf(minf(absf(p.x + w), absf(p.z + w * .8)), absf(Vector2(p.x, p.z).length() - 11) + .5)
			if road < 1.9 and randf() < .93: continue
			xf.append(Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3(1, randf_range(.45, 1.35), 1) * randf_range(.9, 1.5)), p - c0))
		var q := multi(mesh, xf, false); q.position = c0; q.visibility_range_end = 30; grass.append(q)
func tick(d: float, p: Vector3):
	t += d; grass_m.set_shader_parameter("push", p); flies.position = Vector3(p.x, 1.2, p.z)
	for i in lamps.size(): lamps[i].light_energy = 3.2 * (.9 + .1 * sin(t * 9 + i * 2) + .06 * sin(t * 23 + i))
	for i in mist.size(): var m := mist[i]; m.position.x += d * (.25 + .05 * (i % 4)); if m.position.x > 38: m.position.x = -38
## 落地陰影：讓物體和怪物真正「踩」在地上
static var blob_m: StandardMaterial3D; static var blob_q: PlaneMesh
static func blob(s: float) -> MeshInstance3D:
	if blob_m == null:
		blob_m = StandardMaterial3D.new(); blob_m.albedo_texture = load("res://assets/tex/fx/soft.png"); blob_m.albedo_color = Color(0, .01, .015, .8); blob_m.transparency = 1; blob_m.shading_mode = 0; blob_m.render_priority = -2; blob_q = PlaneMesh.new(); blob_q.size = Vector2.ONE
	var q := MeshInstance3D.new(); q.mesh = blob_q; q.material_override = blob_m; q.cast_shadow = 0; q.scale = Vector3(s, 1, s); return q
func halo(p: Vector3, s: float, c: Color):
	var m := Fx.bill("soft", true); m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.albedo_color = c; var qm := QuadMesh.new(); qm.size = Vector2(s, s); var q := MeshInstance3D.new(); q.mesh = qm; q.material_override = m; q.cast_shadow = 0; q.position = p; add_child(q)
func flat(c: Color) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.shading_mode = 0; m.albedo_color = c; m.disable_fog = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m
## 遠景：兩層山巒與山頂古堡剪影
func make_far():
	var ns := FastNoiseLite.new(); ns.seed = 11; ns.frequency = .9
	for v in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); var d := 138.0 - v * 34; var c := Color(.022, .075, .088) if v == 0 else Color(.011, .042, .048)
		for i in 181:
			var a := i / 180.0 * TAU; var p := Vector3(cos(a), 0, sin(a)); var h := (15.0 if v == 0 else 6.5) * (1 + ns.get_noise_2d(p.x * 1.6 + v * 9, p.z * 1.6) * 1.3) + ns.get_noise_2d(p.x * 9, p.z * 9 + v) * 2.2
			st.set_color(c * .8); st.add_vertex(p * d - Vector3.UP); st.set_color(c * 1.15); st.add_vertex(p * d + Vector3.UP * maxf(2, h))
		var q := MeshInstance3D.new(); q.mesh = st.commit(); var m := flat(Color.WHITE); m.vertex_color_use_as_albedo = true; q.material_override = m; q.cast_shadow = 0; add_child(q)
	var k := Node3D.new(); k.position = Vector3(12, -1, -122); k.scale = Vector3.ONE * 1.35; add_child(k); var dark := flat(Color(.1, .225, .245)); var win := flat(Color(2.4, 1.3, .4))
	for o in [[0, 9, 20], [-9, 5, 13], [9, 6, 15], [-4.5, 4, 27], [15, 4, 10], [-15, 3.6, 9]]:
		var b := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = o[1] * .42; cy.bottom_radius = o[1] * .5; cy.height = o[2]; cy.radial_segments = 8; b.mesh = cy; b.material_override = dark; b.position = Vector3(o[0], o[2] / 2.0, 0); b.cast_shadow = 0; k.add_child(b)
		var r := MeshInstance3D.new(); var co := CylinderMesh.new(); co.top_radius = 0; co.bottom_radius = o[1] * .58; co.height = o[1] * 1.7; co.radial_segments = 8; r.mesh = co; r.material_override = dark; r.position = Vector3(o[0], o[2] + o[1] * .85, 0); r.cast_shadow = 0; k.add_child(r)
		var w := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(.5, 1.2); w.mesh = qm; w.material_override = win; w.position = Vector3(o[0], o[2] * .82, o[1] * .5 + .1); w.cast_shadow = 0; k.add_child(w)
## 落葉與螢火蟲
func make_dress():
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var ps := [Vector3(0, 0, -.07), Vector3(.035, .012, -.01), Vector3(.022, .02, .05), Vector3(0, .008, .075), Vector3(-.022, .02, .05), Vector3(-.035, .012, -.01)]
	for i in range(1, 5): for p in [ps[0], ps[i], ps[i + 1]]: st.set_normal(Vector3.UP); st.add_vertex(p)
	var mesh := st.commit(); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = .7; mesh.surface_set_material(0, m)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = 1500; var cs := [Color("8a4a1e"), Color("a8702a"), Color("5f3a20"), Color("7d2f1c"), Color("8c7a34")]
	for i in 1500: mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randf_range(-.4, .4), randf() * 6, randf_range(-.4, .4))).scaled(Vector3.ONE * randf_range(.8, 1.7)), Vector3(randf_range(-HALF, HALF), .02, randf_range(-HALF, HALF)))); mm.set_instance_color(i, cs.pick_random())
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = 0; add_child(q)
	flies = CPUParticles3D.new(); flies.amount = 46; flies.lifetime = 7; flies.preprocess = 7; flies.local_coords = false; flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; flies.emission_box_extents = Vector3(15, .9, 15); flies.gravity = Vector3.ZERO; flies.direction = Vector3.UP; flies.spread = 180; flies.initial_velocity_min = .1; flies.initial_velocity_max = .4; flies.scale_amount_min = .05; flies.scale_amount_max = .13
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.3, Color.WHITE); g.add_point(.5, Color(1, 1, 1, .2)); g.add_point(.7, Color.WHITE); flies.color_ramp = g; flies.color = Color(2.2, 2.6, .6); flies.mesh = QuadMesh.new(); flies.material_override = Fx.bill("soft", true); flies.cast_shadow = 0; add_child(flies)
var flies: CPUParticles3D
## 細節等級：2 全開、1 中、0 省電
func detail(v: int):
	for g in grass: g.multimesh.visible_instance_count = int(g.multimesh.instance_count * [.3, .6, 1.0][v]); g.visibility_range_end = [15.0, 24.0, 34.0][v]
	flies.visible = v > 0
