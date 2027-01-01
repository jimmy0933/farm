class_name Hud extends Control
## 介面：戰鬥資訊用 _draw 直接繪製，選單與卡片用 Control
const BONE := Color("f6ebcd"); const INK := Color("081a1f"); const DEEP := Color("0f2f35"); const MID := Color("1f5054"); const HOT := Color("ff5b35"); const GOLD := Color("ffc14d")
var g: Game; var big: Font = load("res://assets/fonts/title.ttf"); var txt: Font = load("res://assets/fonts/text.ttf"); var panel := Control.new(); var vig := ColorRect.new()
var mark := 0.0; var mark_head := false; var hurt := 0.0; var dir_t := 0.0; var dir_a := 0.0; var toast_s := ""; var toast_t := 0.0; var pop_s := ""; var pop_t := 0.0; var pressed := {}; var btn := {}; var ins := Vector4.ZERO
func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT); panel.mouse_filter = MOUSE_FILTER_IGNORE
	vig.set_anchors_and_offsets_preset(PRESET_FULL_RECT); vig.mouse_filter = MOUSE_FILTER_IGNORE; vig.show_behind_parent = true; var s := Shader.new(); s.code = "shader_type canvas_item; uniform float hurt = 0.0; void fragment(){ vec2 p = UV * 2.0 - 1.0; float r = dot(p * vec2(0.8, 0.9), p * vec2(0.8, 0.9)); float a = smoothstep(0.45, 1.5, r); COLOR = vec4(mix(vec3(0.0, 0.02, 0.03), vec3(0.75, 0.08, 0.02), clamp(hurt * 2.0, 0.0, 1.0)), a * (0.55 + hurt * 0.4) + hurt * 0.08); }"
	var m := ShaderMaterial.new(); m.shader = s; vig.material = m; add_child(vig); add_child(panel)
	var th := Theme.new(); th.default_font = txt; th.default_font_size = 22; theme = th; resized.connect(show_mode)
func toast(s: String): toast_s = s; toast_t = 1.7
func pop(s: String): pop_s = s; pop_t = .8
func _process(d): mark -= d; hurt = maxf(0, hurt - d * 1.6); dir_t -= d; toast_t -= d; pop_t -= d; for k in pressed: pressed[k] -= d
# ---------- 戰鬥畫面 ----------
func label(p: Vector2, s: String, sz: int, c := BONE, al := 0, f: Font = null, out := 5):
	if f == null: f = txt
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x; p.x -= w * al * .5
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, out, Color(INK, c.a)); draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func bar(r: Rect2, v: float, c: Color):
	draw_style_box(box(Color(INK, .85), 7), r.grow(4)); if v > .01: draw_style_box(box(c, 4), Rect2(r.position, Vector2(maxf(8, r.size.x * v), r.size.y)))
static func box(c: Color, r := 10) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); return s
func safe_rect():
	ins = Vector4(16, 14, 16, 14)
	if OS.has_feature("mobile"):
		var a := DisplayServer.get_display_safe_area(); var w := DisplayServer.window_get_size(); var k := size.x / maxf(1, w.x); ins.x = maxf(16, a.position.x * k + 6); ins.z = maxf(16, (w.x - a.end.x) * k + 6)
func _draw():
	var hv := maxf(hurt, .32 + sin(g.time * 5) * .1 if g.mode == "play" and g.hp < g.max_hp() * .3 else 0.0); (vig.material as ShaderMaterial).set_shader_parameter("hurt", hv)
	if g.mode != "play": return
	safe_rect(); var W := size.x; var H := size.y; var x0 := ins.x; var x1 := W - ins.z; btn.clear()
	bar(Rect2(x0 + 4, 20, 250, 20), g.hp / g.max_hp(), GOLD if g.god else HOT); label(Vector2(x0 + 4, 66), "無敵模式" if g.god else "生命 %d / %d" % [ceili(g.hp), g.max_hp()], 19, GOLD if g.god else BONE)
	radar(Vector2(x0 + 66, 146))
	label(Vector2(W / 2, 40), "第 %d 關" % g.wave.n, 34, BONE, 1, big); var r: int = g.foes.size() + g.wave.left + (1 if g.wave.boss != "" else 0); label(Vector2(W / 2, 64), "剩下 %d 隻" % r if r else "清場完成", 18, BONE, 1)
	var pr := Rect2(x1 - 58, 14, 58, 52); btn.pause = pr; draw_style_box(box(Color(DEEP, .8)), pr); for i in 2: draw_rect(Rect2(pr.position + Vector2(19 + i * 13, 15), Vector2(7, 22)), BONE)
	label(Vector2(x1 - 74, 44), sep(g.score), 34, BONE, 2, big); if g.combo > 2: label(Vector2(x1 - 74, 70), "連殺 %d  ×%s" % [g.combo, str(g.mult())], 19, GOLD, 2)
	for e in g.foes: if e.boss: label(Vector2(W / 2, 98), e.b.n, 20, BONE, 1); bar(Rect2(W / 2 - 230, 108, 460, 12), e.hp / e.mx, Color("b6e04a")); break
	# 武器列
	var own: Array = Data.GN.filter(func(k): return g.mag.has(k)); var gx := W / 2 - own.size() * 59.0
	for k in own:
		var q := Rect2(gx, H - 62, 112, 48); gx += 118; btn["g_" + k] = q.grow(4); var on: bool = k == g.gun; draw_style_box(box(BONE if on else Color(DEEP, .75)), q)
		var s: String = Data.GUN[k].n; var w := txt.get_string_size(s, 0, -1, 21).x; draw_string(txt, q.position + Vector2(56 - w / 2, 32), s, 0, -1, 21, INK if on else BONE)
	var am: String = "換彈中" if g.re > 0 else str(g.mag.get(g.gun, 0)); label(Vector2(W / 2 - 6, H - 74), am, 46 if g.re <= 0 else 32, HOT if g.mag.get(g.gun, 0) <= 2 and g.re <= 0 else BONE, 2, big); label(Vector2(W / 2 + 4, H - 76), "/ %s" % ("無限" if not Data.GUN[g.gun].give else str(g.ammo.get(g.gun, 0))), 21)
	# 動作鈕
	round_btn("nade", Vector2(x1 - 56, H - 236), 46, "手榴彈", str(g.gren), g.gren > 0); round_btn("jump", Vector2(x1 - 56, H - 66), 50, "跳", ""); round_btn("load", Vector2(x1 - 56, H - 152), 32, "換彈", "", true, 18)
	var b := Vector2(x0 + 130, H - 130); var kn := b
	if not g.stick.is_empty(): b = g.stick.p; kn = b + g.stick.d.limit_length(58)
	draw_circle(b, 74, Color(BONE, .08)); draw_arc(b, 74, 0, TAU, 48, Color(BONE, .28), 2.5, true); draw_circle(kn, 32, Color(BONE, .5 if not g.stick.is_empty() else .22))
	cross(); if dir_t > 0: draw_arc(size / 2, 170, -PI / 2 + (g.yaw - dir_a) - .42, -PI / 2 + (g.yaw - dir_a) + .42, 24, Color(1, .2, .08, minf(1, dir_t)), 13, true)
	if toast_t > 0: label(Vector2(W / 2, H * .31), toast_s, 72, Color(BONE, minf(1, toast_t * 3)), 1, big, 10)
	if pop_t > 0: label(Vector2(W / 2, H * .5 + 78 - (1 - pop_t) * 16), pop_s, 26, Color(GOLD, minf(1, pop_t * 3)), 1, null, 7)
func cross():
	var c := g.tap if g.tap.x >= 0 else size / 2; var gap := 9 + g.rec * 12 + minf(6, g.vel.length())
	for q in [[INK, 6.0], [BONE, 2.5]]: for i in 4: var d := Vector2.RIGHT.rotated(i * PI / 2); draw_line(c + d * gap, c + d * (gap + 11), q[0], q[1], true)
	if mark > 0: for i in 4: var d := Vector2.RIGHT.rotated(i * PI / 2 + PI / 4); draw_line(c + d * 9, c + d * 22, HOT if mark_head else BONE, 4.5 if mark_head else 3.0, true)
func round_btn(k: String, c: Vector2, r: float, s: String, sub: String, on := true, sz := 20):
	btn[k] = Rect2(c - Vector2.ONE * (r + 6), Vector2.ONE * (r + 6) * 2); var p: bool = pressed.get(k, 0.0) > 0; draw_circle(c, r, Color(HOT if p else DEEP, .8)); draw_arc(c, r, 0, TAU, 40, Color(BONE, .5 if on else .2), 2.5, true)
	var w := txt.get_string_size(s, 0, -1, sz).x; draw_string(txt, c + Vector2(-w / 2, 7 if sub == "" else -1), s, 0, -1, sz, Color(BONE, 1.0 if on else .4)); if sub: w = txt.get_string_size(sub, 0, -1, 24).x; draw_string(txt, c + Vector2(-w / 2, 25), sub, 0, -1, 24, GOLD if on else Color(BONE, .4))
func radar(c: Vector2):
	draw_circle(c, 62, Color(INK, .72)); var fan := PackedVector2Array([c]); for i in 9: fan.append(c + Vector2.UP.rotated((i - 4) * .16) * 62)
	draw_colored_polygon(fan, Color(BONE, .12)); var f := func(p: Vector3, r: float, col: Color): var v := Vector2(p.x - g.pos.x, p.z - g.pos.z).rotated(g.yaw) * 2.2; draw_circle(c + v.limit_length(57), r, col)
	for o in g.loot: f.call(o.p, 3.0, BONE if o.k == "hp" else GOLD)
	for e in g.foes: f.call(e.position, 8.0 if e.boss else 4.2, HOT)
	draw_colored_polygon([c + Vector2(0, -6), c + Vector2(5, 5), c + Vector2(-5, 5)], BONE); draw_arc(c, 62, 0, TAU, 48, Color(BONE, .25), 2, true)
static func sep(n: int) -> String:
	var s := str(n); var o := ""
	for i in s.length(): o += ("," if i and (s.length() - i) % 3 == 0 else "") + s[i]
	return o
func button_at(p: Vector2) -> String:
	for k in btn: if btn[k].has_point(p): return k
	return ""
func press(k: String):
	pressed[k] = .15
	match k:
		"pause": g.pause()
		"nade": g.throw_nade()
		"jump": g.jump()
		"load": g.reload()
		_: g.set_gun(k.substr(2))
# ---------- 選單 ----------
func lab(s: String, sz: int, f: Font = null, c := BONE) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_outline_color", INK); l.add_theme_constant_override("outline_size", 8 if sz > 30 else 5); if f: l.add_theme_font_override("font", f)
	return l
func but(s: String, f: Callable, main := false) -> Button:
	var b := Button.new(); b.text = s; b.focus_mode = FOCUS_NONE; b.add_theme_font_size_override("font_size", 27 if main else 22); b.custom_minimum_size = Vector2(0, 66 if main else 58)
	for q in ["normal", "hover", "pressed"]:
		var st := box(HOT if main else MID, 11); st.content_margin_left = 30; st.content_margin_right = 30; st.border_width_bottom = 6; st.border_color = Color("a42d12") if main else Color("0a2125"); if q == "pressed": st.border_width_bottom = 0; st.expand_margin_top = -5; st.bg_color = st.bg_color.lightened(.1)
		b.add_theme_stylebox_override(q, st)
	for q in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(q, INK if main else BONE)
	b.pressed.connect(func(): g.sfx.play("ui"); f.call()); return b
func row(a: Array, gap := 16) -> HBoxContainer:
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", gap)
	for q in a: h.add_child(q)
	return h
func sheet(a: Array):
	var bg := ColorRect.new(); bg.color = Color(.015, .06, .075, .78); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT); panel.add_child(bg); var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); panel.add_child(c); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 18); c.add_child(v)
	for q in a:
		if q is Label: q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(q)
func show_mode():
	if g == null or not is_inside_tree(): return
	for c in panel.get_children(): c.queue_free()
	match g.mode:
		"menu":
			safe_rect(); var v := VBoxContainer.new(); v.position = Vector2(ins.x + 44, 40); v.add_theme_constant_override("separation", 14); panel.add_child(v); v.add_child(lab("怪獸墓園 3D", 92, big)); v.add_child(lab("墳土鬆動，牠們正朝你走來。\n舉槍、瞄準頭部，闖過五張地圖、二十五關。", 23)); var bs := [but("開始射擊", func(): g.new_game(), true)]
			if g.check.get("wave", 1) > 1: bs.append(but("繼續第 %d 關" % g.check.wave, func(): g.new_game(g.check)))
			bs.append(but("選地圖", maps)); bs.append(but("設定", func(): settings(func(): show_mode()))); var h := row(bs); h.alignment = BoxContainer.ALIGNMENT_BEGIN; v.add_child(h); if g.best.score > 0: v.add_child(lab("最高分 %s，最遠第 %d 關" % [sep(g.best.score), g.best.wave], 20, null, GOLD))
			var b := PanelContainer.new(); var st := box(Color(INK, .82), 0); st.set_content_margin_all(12); b.add_theme_stylebox_override("panel", st); b.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); b.grow_vertical = GROW_DIRECTION_BEGIN; b.add_child(row([lab("點畫面：射向該處", 20), lab("按住：連續射擊", 20), lab("左下拖曳：移動", 20), lab("其他地方拖曳：轉視角", 20)], 40)); panel.add_child(b)
		"pause": sheet([lab("暫停", 66, big), lab("點哪裡就打哪裡，按住不放會連續射擊。\n左下角拖曳移動，推到底會奔跑；其他地方拖曳轉視角。", 22), row([but("繼續", func(): g.resume(), true), but("設定", func(): settings(func(): show_mode())), but("回主畫面", func(): g.menu())])])
		"up": cards()
func settings(back: Callable):
	for c in panel.get_children(): c.queue_free()
	var s := HSlider.new(); s.min_value = .4; s.max_value = 2.4; s.step = .1; s.value = g.sens; s.custom_minimum_size = Vector2(360, 50); s.value_changed.connect(func(v): g.sens = v)
	var q := but("畫質：" + ["自動", "極致", "省電"][g.quality], func(): pass); q.pressed.connect(func(): g.quality = (g.quality + 1) % 3; g.apply_quality(); q.text = "畫質：" + ["自動", "極致", "省電"][g.quality])
	var a := but("音效：" + ("開" if g.sound else "關"), func(): pass); a.pressed.connect(func(): g.sound = not g.sound; g.apply_audio(); a.text = "音效：" + ("開" if g.sound else "關"))
	var m := but("音樂：" + ("開" if g.music else "關"), func(): pass); m.pressed.connect(func(): g.music = not g.music; g.apply_audio(); m.text = "音樂：" + ("開" if g.music else "關"))
	var w := but("無敵模式：" + ("開" if g.god else "關"), func(): pass); w.name = "god"; w.pressed.connect(func(): g.god = not g.god; g.save(); w.text = "無敵模式：" + ("開" if g.god else "關"))
	sheet([lab("設定", 66, big), row([lab("視角靈敏度", 22), s]), row([q, a, m]), row([w, lab("開啟後完全不會受傷", 20)]), row([but("完成", (func(): g.save(); back.call()), true)])])
func cards():
	var ks: Array = Data.UP.keys().filter(func(k): return g.lv(k) < Data.UP[k].max); ks.shuffle(); var cs := []; var t0 := Time.get_ticks_msec()
	for k in ks.slice(0, 3):
		var b := Button.new(); b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(300, 300); b.name = "card_" + k
		for q in ["normal", "hover", "pressed"]: var st := box(BONE if q != "pressed" else Color.WHITE, 16); st.border_width_bottom = 8; st.border_color = Color("a89a72"); b.add_theme_stylebox_override(q, st)
		var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = MOUSE_FILTER_IGNORE; v.add_theme_constant_override("separation", 8); b.add_child(v)
		var i := TextureRect.new(); i.texture = load("res://assets/icons/%s.svg" % k); i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; i.custom_minimum_size = Vector2(0, 104); i.mouse_filter = MOUSE_FILTER_IGNORE; v.add_child(i)
		for z in [[Data.UP[k].n, 29], [Data.UP[k].d, 20], ["目前等級 %d" % g.lv(k) if g.lv(k) else "尚未擁有", 17]]: var l := lab(z[0], z[1], null, INK if z[1] != 17 else Color("4b5b50")); l.add_theme_constant_override("outline_size", 0); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
		b.pressed.connect(func(): if Time.get_ticks_msec() - t0 > 400 and g.mode == "up": g.sfx.play("pick"); g.pick(k)); cs.append(b)
	sheet([lab("挑一項強化", 62, big), lab("第 %d 關完成，下一關%s。" % [g.wave.n, "前往" + Data.MAPS[Data.map_of(g.wave.n + 1)].n if int(g.wave.n) % 5 == 0 else ("有魔王出現" if int(g.wave.n) % 5 == 4 else "更兇猛")], 22), row(cs, 20)])
func show_end(rec: bool):
	for c in panel.get_children(): c.queue_free()
	var st := []
	for q in [[sep(g.score), "分數"], [str(g.kills), "擊殺"], [str(g.heads), "爆頭"], [str(g.wave.n), "關卡"]]: 
		var v := VBoxContainer.new(); st.append(v)
		for z in [[q[0], 52, big], [q[1], 19, txt]]: var l := lab(z[0], z[1], z[2]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	if g.won: sheet([lab("你打敗所有魔王了", 64, big), lab("殭屍王倒下，屍潮退去。想看看自己能撐多久，就繼續挑戰無盡模式。", 22), row(st, 54), row([but("無盡模式", go_endless, true), but("回主畫面", to_menu)])])
	else: sheet([lab("你被怪獸淹沒了", 64, big), lab("新的最高分！" if rec else "最高分 " + sep(g.best.score), 22, null, GOLD), row(st, 54), row([but("再戰第 %d 關" % g.wave.n, func(): g.new_game(g.check), true), but("從頭開始", func(): g.new_game()), but("回主畫面", func(): g.menu())])])
func go_endless(): g.won = false; g.endless = true; g.set_mode("up")
func to_menu(): g.check = {}; g.save(); g.menu()
func maps():
	for c in panel.get_children(): c.queue_free()
	var cs := []
	for i in Data.MAPS.size():
		var m: Dictionary = Data.MAPS[i]; var b := Button.new(); b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(216, 300); b.clip_contents = true; b.name = "map%d" % i
		for q in ["normal", "hover", "pressed"]: var st := box(Color(m.c).darkened(.35) if q != "pressed" else Color(m.c), 14); st.border_width_bottom = 8; st.border_color = Color(m.c).darkened(.65); b.add_theme_stylebox_override(q, st)
		var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10); v.mouse_filter = MOUSE_FILTER_IGNORE; v.add_theme_constant_override("separation", 6); b.add_child(v)
		var t := TextureRect.new(); t.texture = load("res://assets/maps/%d.jpg" % i); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.custom_minimum_size = Vector2(0, 150); t.mouse_filter = MOUSE_FILTER_IGNORE; v.add_child(t)
		for z in [[m.n, 27], ["第 %d 到 %d 關" % [i * 5 + 1, i * 5 + 5], 18], ["魔王：" + Data.FOE[m.boss].n, 17]]: var l := lab(z[0], z[1]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
		b.pressed.connect(func(): g.sfx.play("ui"); g.start_map(i)); cs.append(b)
	sheet([lab("選地圖", 60, big), row(cs, 14), row([but("返回", func(): show_mode())])])
