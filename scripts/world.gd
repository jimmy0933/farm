class_name World extends Node3D
## 五張地圖的場景：地形、植被、建物、燈光、霧。cols = 碰撞圓柱 [x, z, 半徑, 高]
var map := 0; var cfg: Dictionary
func _init(i := 0): map = i; cfg = MAPS[i]
## moon = 主光方向；sun = [顏色, 強度]；amb/fog/hill = 環境、霧、遠山顏色；props = [模型, 數量, 碰撞半徑, 高, 最小縮放, 最大縮放]
const MAPS := [
	{moon = Vector3(-.45, .5, -.74), sun = [Color(.78, .9, 1.0), 1.6], fill = [Color(1, .86, .7), .38], amb = [Color(.4, .7, .75), 1.2], fog = [Color(.06, .16, .18), .016], hill = [Color(.022, .075, .088), Color(.011, .042, .048)],
		tex = ["grass", "cobble"], ground = {}, sky = {}, grass = [430, .45, 1.35], tone = {}, house = "crypt", lamp = "lamp", edge = "fence", post = "pillar", outer = ["tree0", "tree1", "tree2"], dirt = Color("4a3b2c"), mist = Color(.26, .48, .5, .1), leaf = ["8a4a1e", "a8702a", "5f3a20", "7d2f1c", "8c7a34"], fly = Color(2.2, 2.6, .6), far = "castle",
		props = [["tree0", 4, .42, 6, .9, 1.15], ["tree1", 3, .42, 6, .9, 1.15], ["tree2", 3, .42, 6, .9, 1.15], ["tomb0", 15, .48, 1.3, .92, 1.12], ["tomb1", 9, .48, 1.5, .92, 1.12], ["tomb2", 6, .48, 2, .92, 1.12], ["tomb3", 5, .48, .8, .92, 1.12], ["tomb4", 5, .48, 2, .92, 1.12], ["pumpkin", 9, .32, .5, .8, 1.3], ["rock", 12, .5, .4, .6, 1.2]]},
	{moon = Vector3(-.5, .3, -.8), sun = [Color(1, .72, .42), 2.5], fill = [Color(.65, .7, 1), .5], amb = [Color(.95, .68, .5), 1.15], fog = [Color(.62, .32, .16), .009], hill = [Color(.5, .24, .13), Color(.33, .15, .085)],
		tex = ["sand", "pave"], ground = {tint_lo = Vector3(1.0, .82, .6), tint_hi = Vector3(1.2, 1.0, .74), path_tint = Vector3(1.05, .9, .75), wet = 0.0, soil = 0.0, dune = 1.0},
		sky = {hor = Vector3(.8, .36, .16), zen = Vector3(.1, .14, .32), halo = Vector3(.36, .17, .06), disc = Vector3(2.0, 1.25, .6), cloud_lo = Vector3(.3, .16, .2), cloud_hi = Vector3(1.3, .6, .25), stars = .15, crater_on = 0.0, disc_r = .075, cloud = .8},
		grass = [60, .4, 1.0], tone = {tone_a = Color(.62, .5, .26), tone_b = Color(.72, .6, .34), dry = Color(.8, .66, .4)}, house = "temple", lamp = "obelisk", edge = "swall", post = "obelisk", outer = ["cactus", "column", "rock"], dirt = Color("c89a5c"), mist = Color(.9, .6, .35, .07), leaf = [], fly = Color(1.6, 1.1, .6, .5), far = "pyramid",
		props = [["cactus", 16, .34, 2.4, .8, 1.3], ["column", 15, .5, 1.7, .85, 1.25], ["ribs", 3, 1.0, 1.9, .8, 1.1], ["rock", 18, .5, .4, .6, 1.4]]},
	{moon = Vector3(.5, .45, -.74), sun = [Color(.72, .84, 1.0), 1.5], fill = [Color(1, .75, .6), .3], amb = [Color(.45, .62, .95), 1.1], fog = [Color(.12, .22, .36), .014], hill = [Color(.12, .2, .32), Color(.05, .1, .17)],
		tex = ["snow", "cobble"], ground = {tint_lo = Vector3(.62, .74, .9), tint_hi = Vector3(.8, .88, .98), path_tint = Vector3(.8, .92, 1.1), wet = .5, soil = 0.0, snow = 1.0},
		sky = {hor = Vector3(.06, .14, .26), zen = Vector3(.008, .02, .07), halo = Vector3(.16, .22, .34), disc = Vector3(1.1, 1.25, 1.4), cloud_lo = Vector3(.04, .07, .13), cloud_hi = Vector3(.3, .38, .5), aurora = 1.0, cloud = .5},
		grass = [50, .4, .9], tone = {tone_a = Color(.45, .55, .55), tone_b = Color(.6, .68, .7), dry = Color(.55, .5, .42)}, house = "cabin", lamp = "lamp", edge = "lfence", post = "", outer = ["pine0", "pine1", "pine0"], dirt = Color("e4eef6"), mist = Color(.6, .75, .95, .09), leaf = [], fly = Color(1.1, 1.2, 1.4), snowfall = true, far = "peaks", tint = Vector4(.9, .97, 1.1, 1),
		props = [["pine0", 13, .4, 5, .8, 1.2], ["pine1", 11, .4, 4, .75, 1.15], ["crystal", 12, .5, 1.3, .7, 1.5], ["rock", 18, .5, .4, .6, 1.5]]},
	{moon = Vector3(-.3, .42, -.85), sun = [Color(1, .5, .3), 1.35], fill = [Color(1, .35, .12), .7], amb = [Color(.9, .4, .3), 1.0], fog = [Color(.2, .055, .03), .017], hill = [Color(.11, .035, .03), Color(.045, .016, .017)],
		tex = ["ash", "cobble"], ground = {tint_lo = Vector3(.6, .5, .5), tint_hi = Vector3(.95, .8, .75), path_on = 0.0, wet = 0.0, soil = 0.0, lava = 1.0},
		sky = {hor = Vector3(.42, .09, .03), zen = Vector3(.035, .012, .018), halo = Vector3(.4, .1, .03), disc = Vector3(1.6, .55, .25), cloud_lo = Vector3(.07, .022, .02), cloud_hi = Vector3(.55, .15, .05), stars = .2, cloud = 1.2},
		grass = [0, 1, 1], tone = {}, house = "temple", lamp = "vent", edge = "spire1", post = "", outer = ["spire0", "spire1", "spire0"], dirt = Color("2a2020"), mist = Color(.5, .16, .08, .1), leaf = [], fly = Color(3.4, 1.0, .2), embers = true, far = "volcano", tint = Vector4(.42, .34, .36, 0),
		props = [["spire0", 9, .85, 4, .7, 1.15], ["spire1", 12, .8, 3.4, .6, 1.05], ["vent", 7, .95, .9, .8, 1.2], ["ribs", 4, 1.0, 1.9, .8, 1.1], ["rock", 18, .5, .4, .6, 1.6]]},
	{moon = Vector3(.4, .55, -.73), sun = [Color(.72, .62, 1.0), 1.25], fill = [Color(.4, 1, .85), .3], amb = [Color(.55, .4, .85), 1.3], fog = [Color(.09, .05, .19), .02], hill = [Color(.07, .04, .14), Color(.03, .02, .075)],
		tex = ["mud", "cobble"], ground = {tint_lo = Vector3(.42, .6, .62), tint_hi = Vector3(.72, .66, .9), path_tint = Vector3(.85, .8, 1.1), wet = 1.3, soil = 0.0},
		sky = {hor = Vector3(.13, .06, .24), zen = Vector3(.014, .008, .045), halo = Vector3(.24, .14, .36), disc = Vector3(1.25, .95, 1.4), cloud_lo = Vector3(.06, .035, .11), cloud_hi = Vector3(.4, .25, .5), stars = 1.4},
		grass = [360, .5, 1.5], tone = {tone_a = Color(.16, .4, .42), tone_b = Color(.4, .3, .6), dry = Color(.7, .35, .62)}, house = "mhouse", lamp = "mush0", edge = "fence", post = "pillar", outer = ["mush0", "tree1", "mush2"], dirt = Color("3c2c44"), mist = Color(.45, .3, .8, .11), leaf = ["5a3a8a", "8a3a7a", "3a6a8a"], fly = Color(.6, 2.4, 2.6), far = "castle",
		props = [["mush0", 8, .5, 4, .7, 1.25], ["mush1", 16, .4, 1.6, .7, 1.3], ["mush2", 9, .55, 3, .7, 1.2], ["tree1", 5, .42, 6, .9, 1.2], ["rock", 12, .5, .4, .6, 1.3], ["pumpkin", 5, .32, .5, .8, 1.2]]},
]
const HALF := 34.0
var cols: Array[PackedFloat32Array] = []; var env := Environment.new(); var moon := DirectionalLight3D.new(); var lamps: Array[OmniLight3D] = []; var grass_m: ShaderMaterial; var grass: Array[MultiMeshInstance3D] = []; var mist: Array[MeshInstance3D] = []; var t := 0.0
func sm(n: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n)
	for k in p: m.set_shader_parameter(k, p[k])
	return m
func put(n: String, x: float, z: float, r: float, h: float, ry := 0.0, s := 1.0, lod := 16.0) -> Node3D:
	var m := Models.make(n, true, lod); m.position = Vector3(x, 0, z); m.rotation.y = ry; m.scale = Vector3.ONE * s; add_child(m)
	if cfg.has("tint") and n in ["temple", "rock", "column", "ribs", "obelisk", "tomb0", "lamp"]: for g in m.find_children("*", "MeshInstance3D", true, false): if not g.name.begins_with("glow"): g.set_instance_shader_parameter("all_tint", cfg.tint)
	for g in m.find_children("jelly*", "MeshInstance3D", true, false): g.set_instance_shader_parameter("wob", 0.0)
	if r > 0:
		var bl := blob(r * (2.9 if r > 1 else 4.2)); bl.position = Vector3(x, .012 + fmod(absf(x * 7.3), .01), z); add_child(bl)
		cols.append(PackedFloat32Array([x, z, r, h]))
	return m
func multi(mesh: Mesh, xf: Array[Transform3D], shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = 1 if shadow else 0; add_child(q); return q
func _ready():
	var noise: Texture2D = load("res://assets/tex/noise.png"); var sky := Sky.new(); sky.sky_material = sm("sky", {noise_t = noise, moon_dir = cfg.moon}.merged(cfg.sky)); sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = cfg.amb[0]; env.ambient_light_sky_contribution = .55; env.ambient_light_energy = cfg.amb[1]; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.25; env.tonemap_white = 5.0
	env.fog_enabled = true; env.fog_light_color = cfg.fog[0]; env.fog_density = cfg.fog[1]; env.fog_sky_affect = 0.0; env.fog_height = 1.0; env.fog_height_density = .1; env.fog_sun_scatter = .03
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .03; env.glow_hdr_threshold = 1.05; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy = 1.5; env.tonemap_exposure = 1.1 # 舊手機備援：OpenGL 算出來偏暗
	env.adjustment_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	moon.look_at_from_position(cfg.moon * 10, Vector3.ZERO); moon.light_color = cfg.sun[0]; moon.light_energy = cfg.sun[1]; moon.shadow_enabled = true; moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_blend_splits = true; moon.directional_shadow_max_distance = 38; moon.directional_shadow_split_1 = .28; moon.shadow_bias = .05; moon.shadow_normal_bias = 1.4; moon.shadow_opacity = .92; add_child(moon)
	var fill := DirectionalLight3D.new(); fill.look_at_from_position(Vector3(5, 5, 9), Vector3.ZERO); fill.light_color = cfg.fill[0]; fill.light_energy = cfg.fill[1]; fill.light_specular = .2; fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)
	var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); var gm := MeshInstance3D.new(); gm.mesh = pm; gm.cast_shadow = 0; gm.material_override = sm("ground", {grass_a = Models.tex(cfg.tex[0] + "_a"), grass_n = Models.tex(cfg.tex[0] + "_n"), path_a = Models.tex(cfg.tex[1] + "_a"), path_n = Models.tex(cfg.tex[1] + "_n"), noise_t = noise}.merged(cfg.ground)); add_child(gm)
	for c in [[-15, -15, .8], [17, -12, -.95], [-17, 17, 2.3], [16, 18, -2.4]]: put(cfg.house, c[0], c[1], 3.0, 5, c[2], 1.0, 45.0)
	for p in [[5.5, -3.0], [-5.5, 3.0], [4.5, 17.0], [-6.0, -19.0], [-20.0, 1.5]]:
		put(cfg.lamp, p[0], p[1], {lamp = .16, obelisk = .5, vent = .95, mush0 = .5}[cfg.lamp], 3)
		if cfg.lamp == "obelisk": continue
		var lc: Color = {lamp = Color(1, .62, .25), vent = Color(1, .35, .08), mush0 = Color(.25, .8, 1)}[cfg.lamp]; var l := OmniLight3D.new(); l.position = Vector3(p[0], 1.3 if cfg.lamp == "vent" else 2.85, p[1]); l.light_color = lc; l.light_energy = 3.2; l.omni_range = 10; l.omni_attenuation = 1.3; add_child(l); lamps.append(l); halo(l.position, 3.4, Color(lc.r, lc.g * 1.15, lc.b * 1.4, .2))
	var spots := func(n: int, r: float, f: Callable):
		var i := 0
		for k in 900:
			if i >= n: break
			var x := randf_range(3 - HALF, HALF - 3); var z := randf_range(3 - HALF, HALF - 3)
			if Vector2(x, z - 8).length() > 6 and cols.all(func(o): return Vector2(o[0] - x, o[1] - z).length() > o[2] + r + 1.9): f.call(x, z, i); i += 1
	for o in cfg.props: spots.call(o[1], o[2], func(x, z, _i): put(o[0], x, z, o[2] * (o[4] + o[5]) * .5, o[3], (randf_range(-.4, .4) + (0.0 if randf() < .6 else PI)) if o[0].begins_with("tomb") else randf() * 6, randf_range(o[4], o[5]), 26.0 if o[3] >= 3 else 16.0))
	var fx: Array[Transform3D] = []; var px: Array[Transform3D] = []; var n := int(HALF)
	for i in n:
		var a := -HALF + i * 2 + 1.0
		for s in [-1, 1]: fx.append(Transform3D(Basis(), Vector3(a, 0, s * HALF))); fx.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(s * HALF, 0, a)))
	for i in range(0, n + 1, 5): for s in [-1, 1]: px.append(Transform3D(Basis(), Vector3(minf(-HALF + i * 2, HALF), 0, s * HALF))); px.append(Transform3D(Basis(), Vector3(s * HALF, 0, minf(-HALF + i * 2, HALF))))
	if cfg.edge.begins_with("spire"): for i in fx.size(): fx[i] = fx[i] * Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3.ONE * randf_range(.7, 1.25)), Vector3(0, -.1, .8))
	solid(cfg.edge, fx, 1 if cfg.edge.begins_with("spire") else 0)
	if cfg.post != "": solid(cfg.post, px)
	for v in 3: # 圍欄外的樹林
		var tx: Array[Transform3D] = []
		for i in 14: var a := (i * 3 + v) / 42.0 * TAU; var d := randf_range(43, 60); tx.append(Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3.ONE * randf_range(1.3, 2.3)), Vector3(cos(a) * d, -.1, sin(a) * d)))
		solid(cfg.outer[v], tx, 1, false)
	make_grass(); make_far(); make_dress()
	var qm := QuadMesh.new(); qm.size = Vector2(15, 4.6)
	for i in 16:
		var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/fx/smoke.png"); m.albedo_color = cfg.mist; m.transparency = 1; m.shading_mode = 0; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 2.0; m.distance_fade_max_distance = 9.0; m.disable_fog = true
		var q := MeshInstance3D.new(); q.mesh = qm; q.material_override = m; q.cast_shadow = 0; q.position = Vector3(randf_range(-32, 32), randf_range(.7, 1.5), randf_range(-32, 32)); add_child(q); mist.append(q)
## 大量重複物件：每種表面一個 MultiMesh；lod = 使用的精細度
func solid(n: String, xf: Array[Transform3D], lod := 0, shadow := true):
	for q in Models.data(n).surf:
		if q.has_lod and q.lod != lod: continue
		var m := multi(q.mesh, xf, shadow and q.name != "glow")
		if cfg.has("tint") and q.name != "glow": m.set_instance_shader_parameter("all_tint", cfg.tint)
func make_grass():
	if cfg.grass[0] == 0: return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := i * 2.4; var o := Vector3(cos(a), 0, sin(a)) * (.03 + .028 * i); var d := Vector3(cos(a + .6), 0, sin(a + .6)); var w := Vector3(-d.z, 0, d.x) * .0105; var h := .2 + .035 * (i * 5 % 7); var sh := .75 + .06 * (i % 6); var last: Array = []
		for k in 4:
			var y := k / 3.0; var c := o + d * y * y * h * .8 + Vector3.UP * h * y; var cur := [c - w * (1 - y), c + w * (1 - y), y]
			if k > 0:
				for q in [[last[0], last[2]], [last[1], last[2]], [cur[0], y], [last[1], last[2]], [cur[1], y], [cur[0], y]]: st.set_color(Color(sh, sh * 1.05, sh * .9)); st.set_uv(Vector2(0, q[1])); st.set_normal(d * .5 + Vector3.UP * .5); st.add_vertex(q[0])
			last = cur
	var mesh := st.commit(); grass_m = sm("grass", {noise_t = load("res://assets/tex/noise.png")}.merged(cfg.tone)); mesh.surface_set_material(0, grass_m); var im: Image = (load("res://assets/tex/noise.png") as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	for cx in 6: for cz in 6:
		var xf: Array[Transform3D] = []; var c0 := Vector3(-HALF + (cx + .5) * HALF / 3, 0, -HALF + (cz + .5) * HALF / 3)
		for i in cfg.grass[0]:
			var p := c0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * HALF / 6; var w := (im.get_pixel(int(fposmod(p.x * .021, 1) * 511), int(fposmod(p.z * .021, 1) * 511)).r - .5) * 5
			var road := minf(minf(absf(p.x + w), absf(p.z + w * .8)), absf(Vector2(p.x, p.z).length() - 11) + .5)
			if road < 1.9 and randf() < .93: continue
			xf.append(Transform3D(Basis(Vector3.UP, randf() * 6).scaled(Vector3(1, randf_range(cfg.grass[1], cfg.grass[2]), 1) * randf_range(.9, 1.5)), p - c0))
		var q := multi(mesh, xf, false); q.position = c0; q.visibility_range_end = 30; grass.append(q)
func tick(d: float, p: Vector3):
	t += d; if grass_m: grass_m.set_shader_parameter("push", p)
	flies.position = Vector3(p.x, 7.0 if cfg.has("snowfall") else 1.2, p.z)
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
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP); var d := 138.0 - v * 34; var c: Color = cfg.hill[v]
		for i in 181:
			var a := i / 180.0 * TAU; var p := Vector3(cos(a), 0, sin(a)); var h := (15.0 if v == 0 else 6.5) * (1.7 if cfg.far == "peaks" else (.45 if cfg.far == "pyramid" else 1.0)) * (1 + ns.get_noise_2d(p.x * 1.6 + v * 9, p.z * 1.6) * 1.3) + ns.get_noise_2d(p.x * 9, p.z * 9 + v) * (5.0 if cfg.far == "peaks" else 2.2)
			st.set_color(c * .8); st.add_vertex(p * d - Vector3.UP); st.set_color(c * (3.2 if cfg.far == "peaks" and v == 0 else 1.15)); st.add_vertex(p * d + Vector3.UP * maxf(2, h))
		var q := MeshInstance3D.new(); q.mesh = st.commit(); var m := flat(Color.WHITE); m.vertex_color_use_as_albedo = true; q.material_override = m; q.cast_shadow = 0; add_child(q)
	if cfg.far == "pyramid" or cfg.far == "volcano":
		for o in ([[-46, -112, 34], [-8, -126, 44], [40, -118, 26], [105, 30, 38]] if cfg.far == "pyramid" else [[14, -118, 46], [-90, -70, 26]]):
			var b := MeshInstance3D.new(); var cy := CylinderMesh.new(); var vol: bool = cfg.far == "volcano"; cy.top_radius = o[2] * .14 if vol else 0.0; cy.bottom_radius = o[2] * (1.15 if vol else .95); cy.height = o[2]; cy.radial_segments = 24 if vol else 4; cy.rings = 1; b.mesh = cy
			var m := StandardMaterial3D.new(); m.albedo_color = Color(.2, .1, .09) if vol else Color(.72, .5, .33); m.roughness = 1; m.disable_fog = true; m.emission_enabled = true; m.emission = cfg.hill[0] * (.5 if vol else .3); b.material_override = m; b.position = Vector3(o[0], o[2] * .5 - 1, o[1]); b.rotation.y = .5; b.cast_shadow = 0; add_child(b)
			if vol:
				halo(Vector3(o[0], o[2] + 2, o[1]), o[2] * 1.3, Color(1.6, .42, .08, .55))
				var p := CPUParticles3D.new(); p.amount = 22; p.lifetime = 9; p.preprocess = 9; p.position = Vector3(o[0], o[2] - 2, o[1]); p.direction = Vector3(.3, 1, 0); p.spread = 12; p.gravity = Vector3(.5, 0, 0); p.initial_velocity_min = 3; p.initial_velocity_max = 6; p.scale_amount_min = 9; p.scale_amount_max = 20; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 4; p.mesh = QuadMesh.new(); p.angle_max = 360; var sg := Gradient.new(); sg.set_color(0, Color(1.2, .3, .08, .5)); sg.set_color(1, Color(.05, .03, .03, 0)); sg.add_point(.3, Color(.12, .06, .055, .55)); p.color_ramp = sg; var sq := Fx.bill("smoke"); sq.disable_fog = true; p.material_override = sq; p.cast_shadow = 0; add_child(p)
				for i in 5: # 山壁上的岩漿流
					var a := -.9 + i * .45 + PI / 2; var q := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(.8 + .5 * (i % 2), o[2] * (.5 + .12 * (i % 3)), .5); q.mesh = bm; q.material_override = flat(Color(2.6, .55, .06)); var rr: float = o[2] * .5; var pv := Vector3(cos(a), 0, sin(a)); q.position = Vector3(o[0], o[2] * .66, o[1]) + pv * rr * .98; q.rotation = Vector3(-.78, PI / 2 - a, 0); q.cast_shadow = 0; add_child(q)
	if cfg.far != "castle": return
	var k := Node3D.new(); k.position = Vector3(12, -1, -122); k.scale = Vector3.ONE * 1.35; add_child(k); var dark := flat((cfg.hill[0] as Color).lerp(cfg.hill[1], .5).linear_to_srgb()); var win := flat(Color(2.4, 1.3, .4))
	for o in [[0, 9, 20], [-9, 5, 13], [9, 6, 15], [-4.5, 4, 27], [15, 4, 10], [-15, 3.6, 9]]:
		var b := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = o[1] * .42; cy.bottom_radius = o[1] * .5; cy.height = o[2]; cy.radial_segments = 8; b.mesh = cy; b.material_override = dark; b.position = Vector3(o[0], o[2] / 2.0, 0); b.cast_shadow = 0; k.add_child(b)
		var r := MeshInstance3D.new(); var co := CylinderMesh.new(); co.top_radius = 0; co.bottom_radius = o[1] * .58; co.height = o[1] * 1.7; co.radial_segments = 8; r.mesh = co; r.material_override = dark; r.position = Vector3(o[0], o[2] + o[1] * .85, 0); r.cast_shadow = 0; k.add_child(r)
		var w := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(.5, 1.2); w.mesh = qm; w.material_override = win; w.position = Vector3(o[0], o[2] * .82, o[1] * .5 + .1); w.cast_shadow = 0; k.add_child(w)
## 落葉與螢火蟲
func make_dress():
	make_air(); if cfg.leaf.is_empty(): return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var ps := [Vector3(0, 0, -.07), Vector3(.035, .012, -.01), Vector3(.022, .02, .05), Vector3(0, .008, .075), Vector3(-.022, .02, .05), Vector3(-.035, .012, -.01)]
	for i in range(1, 5): for p in [ps[0], ps[i], ps[i + 1]]: st.set_normal(Vector3.UP); st.add_vertex(p)
	var mesh := st.commit(); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = .7; mesh.surface_set_material(0, m)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = 1500; var cs: Array = cfg.leaf.map(func(q): return Color(q))
	for i in 1500: mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randf_range(-.4, .4), randf() * 6, randf_range(-.4, .4))).scaled(Vector3.ONE * randf_range(.8, 1.7)), Vector3(randf_range(-HALF, HALF), .02, randf_range(-HALF, HALF)))); mm.set_instance_color(i, cs.pick_random())
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.cast_shadow = 0; add_child(q)
func make_air():
	flies = CPUParticles3D.new(); flies.amount = 46; flies.lifetime = 7; flies.preprocess = 7; flies.local_coords = false; flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; flies.emission_box_extents = Vector3(15, .9, 15); flies.gravity = Vector3.ZERO; flies.direction = Vector3.UP; flies.spread = 180; flies.initial_velocity_min = .1; flies.initial_velocity_max = .4; flies.scale_amount_min = .05; flies.scale_amount_max = .13
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.3, Color.WHITE); g.add_point(.5, Color(1, 1, 1, .2)); g.add_point(.7, Color.WHITE); flies.color_ramp = g; flies.color = cfg.fly; flies.mesh = QuadMesh.new(); flies.material_override = Fx.bill("soft", true); flies.cast_shadow = 0; add_child(flies)
	if cfg.has("embers"): flies.amount = 90; flies.lifetime = 4; flies.gravity = Vector3(.3, .7, 0); flies.scale_amount_max = .1
	if cfg.has("snowfall"): flies.amount = 420; flies.lifetime = 6; flies.preprocess = 6; flies.emission_box_extents = Vector3(17, .5, 17); flies.gravity = Vector3(.12, 0, .05); flies.direction = Vector3.DOWN; flies.spread = 25; flies.initial_velocity_min = 1.0; flies.initial_velocity_max = 1.7; flies.scale_amount_min = .05; flies.scale_amount_max = .11; flies.color_ramp = null; flies.material_override = Fx.bill("soft")
var flies: CPUParticles3D
## 細節等級：2 全開、1 中、0 省電
func detail(v: int):
	for g in grass: g.multimesh.visible_instance_count = int(g.multimesh.instance_count * [.3, .6, 1.0][v]); g.visibility_range_end = [15.0, 24.0, 34.0][v]
	flies.visible = v > 0
