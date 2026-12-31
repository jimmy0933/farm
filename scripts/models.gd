class_name Models
## 讀取 tools/make_models.py 產生的 .mdl，建立網格、材質與骨架
static var cache := {}
static var mats := {}

static func tex(n: String) -> Texture2D: return load("res://assets/tex/%s.jpg" % n)

static func mat(kind: String) -> Material:
	if mats.has(kind): return mats[kind]
	var m := ShaderMaterial.new()
	if kind == "glow": m.shader = load("res://shaders/glow.gdshader")
	elif kind == "jelly": m.shader = load("res://shaders/jelly.gdshader")
	else:
		m.shader = load("res://shaders/surf.gdshader")
		# 貼圖, 混色, 增益, uv, 凹凸, 金屬, 粗糙倍率, 輪廓光
		var d: Array = {
			"body": ["rock", 0.55, 2.0, 2.6, 0.9, 0.0, 1.0, 1.0], "stone": ["rock", 0.8, 2.1, 1.0, 1.2, 0.0, 1.15, 0.3],
			"wall": ["wall", 1.0, 2.0, 1.0, 1.4, 0.0, 1.1, 0.2], "sstone": ["wall", 0.75, 2.5, 1.0, 1.5, 0.0, 1.2, 0.15], "roof": ["roof", 1.0, 1.8, 1.0, 1.3, 0.0, 0.85, 0.3],
			"bark": ["bark", 1.0, 2.6, 1.0, 1.7, 0.0, 1.2, 0.35], "metal": ["rock", 0.35, 1.9, 2.0, 0.25, 0.85, 0.5, 0.25],
			"paint": ["rock", 0.35, 1.9, 2.0, 0.35, 0.15, 0.8, 0.4], "grip": ["bark", 0.45, 2.3, 1.5, 0.35, 0.0, 0.75, 0.2]}[kind]
		m.set_shader_parameter("tex_a", tex(d[0] + "_a")); m.set_shader_parameter("tex_n", tex(d[0] + "_n"))
		var k := ["tex_mix", "tex_gain", "uv_scale", "bump", "metal", "rough_mul", "rim"]
		m.set_shader_parameter("desat", 1.0 if kind == "sstone" else 0.0); m.set_shader_parameter("skin", 1.0 if kind == "body" else 0.0)
		for i in k.size(): m.set_shader_parameter(k[i], d[i + 1])
	mats[kind] = m
	return m

static func data(n: String) -> Dictionary:
	if cache.has(n): return cache[n]
	var f := FileAccess.open("res://assets/models/%s.mdl" % n, FileAccess.READ)
	var meta: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var rig: bool = meta.bones.size() > 0
	var out := {bones = meta.bones, surf = []}
	for s in meta.surfaces:
		var nv := int(s.nv); var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v3(f.get_buffer(nv * 12).to_float32_array()); a[Mesh.ARRAY_NORMAL] = v3(f.get_buffer(nv * 12).to_float32_array())
		a[Mesh.ARRAY_COLOR] = col(f.get_buffer(nv * 16).to_float32_array())
		a[Mesh.ARRAY_TEX_UV] = v2(f.get_buffer(nv * 8).to_float32_array()); a[Mesh.ARRAY_TEX_UV2] = v2(f.get_buffer(nv * 8).to_float32_array())
		if rig: a[Mesh.ARRAY_BONES] = f.get_buffer(nv * 16).to_int32_array(); a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv * 16).to_float32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s.ni) * 4).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(0, mat(s.name))
		out.surf.append({name = s.name, lod = int(s.lod), mesh = m})
	for s in out.surf: s.has_lod = out.surf.any(func(q): return q.name == s.name and q.lod == 1)
	cache[n] = out
	return out
static func v3(f: PackedFloat32Array) -> PackedVector3Array: return f.to_byte_array().to_vector3_array()
static func v2(f: PackedFloat32Array) -> PackedVector2Array: return f.to_byte_array().to_vector2_array()
static func col(f: PackedFloat32Array) -> PackedColorArray: return f.to_byte_array().to_color_array()

## 建立實例；有骨架時回傳的 node 帶 meta "skel"
static func make(n: String, shadow := true, lod_dist := 13.0) -> Node3D:
	var d := data(n); var root := Node3D.new(); var parent: Node3D = root; var skin: Skin
	if d.bones.size() > 0:
		var sk := Skeleton3D.new(); root.add_child(sk); root.set_meta("skel", sk); parent = sk; skin = Skin.new()
		for b in d.bones: sk.add_bone(b[0])
		for i in d.bones.size():
			var b: Array = d.bones[i]; var p := Vector3(b[2][0], b[2][1], b[2][2]); var pi := int(b[1]); var o := p
			if pi >= 0: var q: Array = d.bones[pi][2]; o = p - Vector3(q[0], q[1], q[2]); sk.set_bone_parent(i, pi)
			sk.set_bone_rest(i, Transform3D(Basis(), o)); sk.set_bone_pose_position(i, o); skin.add_bind(i, Transform3D(Basis(), -p))
	for s in d.surf:
		var m := MeshInstance3D.new(); m.mesh = s.mesh; parent.add_child(m); m.name = "%s%d" % [s.name, s.lod]
		if skin: m.skin = skin; m.skeleton = NodePath("..")
		if s.has_lod:
			if s.lod == 0: m.visibility_range_end = lod_dist
			else: m.visibility_range_begin = lod_dist
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and s.name not in ["glow", "jelly"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
