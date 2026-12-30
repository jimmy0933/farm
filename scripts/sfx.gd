class_name Sfx extends Node
## 音效池：2D 給玩家自己，3D 給場景中的怪物（有方位感）
var bank := {}; var p2: Array[AudioStreamPlayer] = []; var p3: Array[AudioStreamPlayer3D] = []; var i2 := 0; var i3 := 0
var amb := AudioStreamPlayer.new(); var mus := AudioStreamPlayer.new()
func _ready():
	process_mode = PROCESS_MODE_ALWAYS
	for n in ["pistol", "shotgun", "smg", "rocket", "boom", "hit", "head", "moan0", "moan1", "moan2", "attack", "die", "roar", "bat", "spit", "splash", "hurt", "dirt", "reload0", "reload1", "empty", "swap", "pick", "up", "ui", "step0", "step1", "step2", "throw", "wave", "ambient", "music"]: bank[n] = load("res://assets/audio/%s.wav" % n)
	for i in 14: var a := AudioStreamPlayer.new(); add_child(a); p2.append(a)
	for i in 14: var a := AudioStreamPlayer3D.new(); a.unit_size = 5.0; a.max_distance = 45.0; a.attenuation_filter_cutoff_hz = 9000; add_child(a); p3.append(a)
	for a in [amb, mus]:
		var s: AudioStreamWAV = bank["ambient" if a == amb else "music"]; s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = s.data.size() / 2; a.stream = s; add_child(a)
	amb.volume_db = -13; amb.play(); mus.volume_db = -60
func play(n: String, vol := 1.0, pitch := 1.0):
	var a := p2[i2]; i2 = (i2 + 1) % p2.size(); a.stream = bank[n]; a.volume_db = linear_to_db(vol); a.pitch_scale = pitch * randf_range(.96, 1.04); a.play()
func at(n: String, pos: Vector3, vol := 1.0, pitch := 1.0):
	var a := p3[i3]; i3 = (i3 + 1) % p3.size(); a.stream = bank[n]; a.global_position = pos; a.volume_db = linear_to_db(vol) + 3.0; a.pitch_scale = pitch * randf_range(.92, 1.08); a.play()
func music(on: bool):
	if on and not mus.playing: mus.play()
	var t := create_tween(); t.tween_property(mus, "volume_db", -17.0 if on else -60.0, 1.2)
	if not on: t.tween_callback(mus.stop)
