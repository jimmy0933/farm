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
	if r > 0: cols.append(PackedFloat32Array([x, z, r, h]))
	return m
func multi(mesh: Mesh, xf: Array[Transform3D], shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = 1 if shadow else 0; add_child(q); return q
func _ready():
	var noise: Texture2D = load("res://assets/tex/noise.png"); var sky := Sky.new(); sky.sky_material = sm("sky", {noise_t = noise, moon_dir = MOON}); sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(.4, .7, .75); env.ambient_light_sky_contribution = .55; env.ambient_light_energy = 1.35; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.25; env.tonemap_white = 5.0
	env.fog_enabled = true; env.fog_light_color = Color(.06, .16, .18); env.fog_density = .016; env.fog_sky_affect = 0.0; env.fog_height = 1.0; env.fog_height_density = .1; env.fog_sun_scatter = .1
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .03; env.glow_hdr_threshold = 1.05; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 1.5; env.tonemap_exposure = 1.1 # 舊手機備援：OpenGL 算出來偏暗
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	moon.look_at_from_position(MOON * 10, Vector3.ZERO); moon.light_color = Color(.78, .9, 1.0); moon.light_energy = 1.5; moon.shadow_enabled = true; moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_max_distance = 38; moon.directional_shadow_split_1 = .28; moon.shadow_bias = .05; moon.shadow_normal_bias = 1.4; moon.shadow_opacity = .92; add_child(moon)
	var fill := DirectionalLight3D.new(); fill.look_at_from_position(Vector3(5, 5, 9), Vector3.ZERO); fill.light_color = Color(1, .86, .7); fill.light_energy = .38; fill.light_specular = .2; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)
	var pm := PlaneMesh.new(); pm.size = Vector2(180, 180); var gm := MeshInstance3D.new(); gm.mesh = pm; gm.cast_shadow = 0; gm.material_override = sm("ground", {grass_a = Models.tex("grass_a"), grass_n = Models.tex("grass_n"), path_a = Models.tex("cobble_a"), path_n = Models.tex("cobble_n"), noise_t = noise}); add_child(gm)
	for c in [[-15, -15, .8], [17, -12, -.95], [-17, 17, 2.3], [16, 18, -2.4]]: put("crypt", c[0], c[1], 3.0, 5, c[2], 1.0, 45.0)
	for p in [[5.5, -3.0], [-5.5, 3.0], [4.5, 17.0], [-6.0, -19.0], [-20.0, 1.5]]:
		put("lamp", p[0], p[1], .16, 3); var l := OmniLight3D.new(); l.position = Vector3(p[0], 2.85, p[1]); l.light_color = Color(1, .62, .25); l.light_energy = 3.2; l.omni_range = 10; l.omni_attenuation = 1.3; add_child(l); lamps.append(l)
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
	make_grass()
	var qm := QuadMesh.new(); qm.size = Vector2(15, 4.6)
	for i in 16:
		var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/fx/smoke.png"); m.albedo_color = Color(.36, .62, .64, .13); m.transparency = 1; m.shading_mode = 0; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 2.0; m.distance_fade_max_distance = 9.0; m.disable_fog = true
		var q := MeshInstance3D.new(); q.mesh = qm; q.material_override = m; q.cast_shadow = 0; q.position = Vector3(randf_range(-32, 32), randf_range(.7, 1.5), randf_range(-32, 32)); add_child(q); mist.append(q)
func make_grass():
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := i * 2.4; var o := Vector3(cos(a), 0, sin(a)) * (.03 + .018 * i); var d := Vector3(cos(a + .6), 0, sin(a + .6)); var w := Vector3(-d.z, 0, d.x) * .016; var h := .2 + .035 * (i * 5 % 7); var sh := .75 + .06 * (i % 6); var last: Array = []
		for k in 4:
			var y := k / 3.0; var c := o + d * y * y * h * .55 + Vector3.UP * h * y; var cur := [c - w * (1 - y), c + w * (1 - y), y]
			if k > 0:
				for q in [[last[0], last[2]], [last[1], last[2]], [cur[0], y], [last[1], last[2]], [cur[1], y], [cur[0], y]]: st.set_color(Color(sh, sh * 1.05, sh * .9)); st.set_uv(Vector2(0, q[1])); st.set_normal(d * .5 + Vector3.UP * .5); st.add_vertex(q[0])
			last = cur
	var mesh := st.commit(); grass_m = sm("grass", {}); mesh.surface_set_material(0, grass_m); var im: Image = (load("res://assets/tex/noise.png") as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	for cx in 6: for cz in 6:
		var xf: Array[Transform3D] = []; var c0 := Vector3(-HALF + (cx + .5) * HALF / 3, 0, -HALF + (cz + .5) * HALF / 3)
		for i in 210:
			var p := c0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * HALF / 6; var w := (im.get_pixel(int(fposmod(p.x * .021, 1) * 511), int(fposmod(p.z * .021, 1) * 511)).r - .5) * 5
			var road := minf(minf(absf(p.x + w), absf(p.z + w * .8)), absf(Vector2(p.x, p.z).length() - 11) + .5)
			if road < 1.9 and randf() < .93: continue
			xf.append(Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3(1, randf_range(.7, 1.7), 1) * randf_range(.9, 1.5)), p - c0))
		var q := multi(mesh, xf, false); q.position = c0; q.visibility_range_end = 30; grass.append(q)
func tick(d: float, p: Vector3):
	t += d; grass_m.set_shader_parameter("push", p)
	for i in lamps.size(): lamps[i].light_energy = 3.2 * (.9 + .1 * sin(t * 9 + i * 2) + .06 * sin(t * 23 + i))
	for i in mist.size(): var m := mist[i]; m.position.x += d * (.25 + .05 * (i % 4)); if m.position.x > 38: m.position.x = -38
