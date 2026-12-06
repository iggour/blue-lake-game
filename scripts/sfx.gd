extends Node
## Blue Lake sound: one-shot effects with variants, looping ambience layers, the underwater filter
## for the lake, and the silence that the hyper-real inserts cut into the room.
##
## The files in assets/sfx/ are placeholders synthesised by tools/gen_sfx.py (no recordings yet).
## MANIFEST is printed by that script: name -> [number of variants, loops]. A name with several
## variants is stored as name_1.wav, name_2.wav …; a single one as name.wav.
## Replace a file with a real recording of the same name and nothing here needs to change.

const DIR := "res://assets/sfx/"
const MANIFEST := {
	"amb_hum": [1, true],
	"amb_s01": [1, true],
	"amb_s02": [1, true],
	"amb_s04_bright": [1, true],
	"amb_s04_dark": [1, true],
	"amb_s05": [1, true],
	"amb_theater": [1, true],
	"arm_install": [1, false],
	"belt_loop": [1, true],
	"belt_stop": [1, false],
	"bucket_tip": [1, false],
	"bulb_on": [1, false],
	"bulb_screw": [1, false],
	"chalk_canvas": [3, false],
	"chalk_dust": [1, false],
	"chalk_glass": [3, false],
	"chalk_paper": [3, false],
	"chalk_stone": [3, false],
	"chalk_wood": [3, false],
	"closeup_close_chalk": [2, false],
	"closeup_close_cloth": [2, false],
	"closeup_close_frame": [2, false],
	"closeup_close_glass": [2, false],
	"closeup_close_paper": [2, false],
	"closeup_close_stone": [2, false],
	"closeup_open_chalk": [2, false],
	"closeup_open_cloth": [3, false],
	"closeup_open_frame": [3, false],
	"closeup_open_glass": [3, false],
	"closeup_open_paper": [3, false],
	"closeup_open_stone": [3, false],
	"curtain": [2, false],
	"door_handle": [1, false],
	"door_hinge": [1, false],
	"door_latch": [1, false],
	"door_rust": [1, false],
	"eye_lit": [1, false],
	"figure_water": [1, false],
	"frame_install": [1, false],
	"glove_off": [1, false],
	"handle_found": [1, false],
	"hyper_aperture": [1, false],
	"hyper_brass": [1, false],
	"hyper_eyeball": [1, false],
	"hyper_eyelid": [1, false],
	"hyper_fluor": [1, false],
	"hyper_hand": [1, false],
	"hyper_marble": [1, false],
	"hyper_spider": [1, false],
	"hyper_sponge": [1, false],
	"key_turn": [2, false],
	"label_peel": [1, false],
	"lake_dive": [1, false],
	"lake_surface": [1, false],
	"lamp_angle": [4, false],
	"lamp_switch": [1, false],
	"lens_notch": [2, false],
	"mirror_rise": [1, false],
	"mouse_gnaw": [1, true],
	"mouse_scurry": [3, false],
	"page_chalk": [3, false],
	"page_paper": [3, false],
	"put_wood": [1, false],
	"scrape_concrete": [3, false],
	"shadow_lock": [1, false],
	"stage_light": [1, false],
	"step_belt": [4, false],
	"step_carpet": [4, false],
	"step_concrete": [4, false],
	"step_wood": [4, false],
	"take_chalk": [1, false],
	"take_key": [1, false],
	"touch_cloth": [3, false],
	"touch_frame": [3, false],
	"touch_glass": [3, false],
	"touch_paper": [3, false],
	"touch_stone": [3, false],
	"touch_water": [3, false],
	"ui_confirm": [1, false],
	"ui_move": [1, false],
	"uv_off": [1, false],
	"uv_on": [1, false],
	"window_open": [1, false],
}

const POOL_SIZE := 12
const SFX_BUS := "SFX"
const AMB_BUS := "Ambience"
const UNDERWATER_CUTOFF := 520.0   # Hz: the room heard from under the lake
const CUT_VOLUME_DB := -60.0
## Overall levels (2026-11-16, user: "a bit noisy"). Turn these first before touching single sounds.
const SFX_BUS_DB := -6.0
const AMB_BUS_DB := -7.0

var enabled := true                 # false in tests / when the audio driver is missing
var _streams := {}                  # name -> Array[AudioStream]
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _layers := {}                   # layer -> {"player": AudioStreamPlayer, "target": float (linear), "name": String}
var _cut_left := 0.0                # seconds the ambience stays cut (hyper-real inserts, the closed eyelid)
var _amb_gain := 1.0                # 0..1, eases back after a cut
var _under := false
var _lowpass_sfx: AudioEffectLowPassFilter
var _lowpass_amb: AudioEffectLowPassFilter
var _last_played := {}              # name -> last variant index (so the same one never repeats twice)
var _recent := {}                   # name -> time of the last play (to stop machine-gunning the same sound)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		p.name = "Sfx%d" % i
		add_child(p)
		_pool.append(p)

func _setup_buses() -> void:
	for bus_name in [SFX_BUS, AMB_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(SFX_BUS), SFX_BUS_DB)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AMB_BUS), AMB_BUS_DB)
	var lp_s := AudioEffectLowPassFilter.new()
	lp_s.cutoff_hz = 20500.0
	var lp_a := AudioEffectLowPassFilter.new()
	lp_a.cutoff_hz = 20500.0
	var si := AudioServer.get_bus_index(SFX_BUS)
	var ai := AudioServer.get_bus_index(AMB_BUS)
	if AudioServer.get_bus_effect_count(si) == 0:
		AudioServer.add_bus_effect(si, lp_s)
		AudioServer.set_bus_effect_enabled(si, 0, false)
	if AudioServer.get_bus_effect_count(ai) == 0:
		AudioServer.add_bus_effect(ai, lp_a)
		AudioServer.set_bus_effect_enabled(ai, 0, false)
	_lowpass_sfx = AudioServer.get_bus_effect(si, 0) as AudioEffectLowPassFilter
	_lowpass_amb = AudioServer.get_bus_effect(ai, 0) as AudioEffectLowPassFilter

func _process(delta: float) -> void:
	# the ambience comes back after a cut, not at once
	if _cut_left > 0.0:
		_cut_left = maxf(0.0, _cut_left - delta)
		_amb_gain = 0.0
	else:
		_amb_gain = move_toward(_amb_gain, 1.0, delta * 1.6)
	for layer in _layers.keys():
		var l: Dictionary = _layers[layer]
		var p: AudioStreamPlayer = l.player
		var cur: float = l.get("current", 0.0)
		var target: float = l.target
		var rate: float = l.get("rate", 0.8)
		cur = move_toward(cur, target, delta * rate)
		l.current = cur
		var v := cur * _amb_gain
		p.volume_db = linear_to_db(maxf(v, 0.0001)) if v > 0.0005 else CUT_VOLUME_DB
		if cur <= 0.0 and target <= 0.0 and p.playing:
			p.stop()
			_layers.erase(layer)
			p.queue_free()

## --- one-shots ---------------------------------------------------------------------------------
func _stream(sound: String, variant: int = -1) -> AudioStream:
	if not MANIFEST.has(sound):
		push_warning("sfx: no such sound: " + sound)
		return null
	if not _streams.has(sound):
		var list: Array = []
		var count: int = MANIFEST[sound][0]
		var loops: bool = MANIFEST[sound][1]
		for i in count:
			var path := DIR + sound + (".wav" if count == 1 else "_%d.wav" % (i + 1))
			if not ResourceLoader.exists(path):
				continue
			var s := load(path)
			if s is AudioStreamWAV and loops:
				var w := s as AudioStreamWAV
				w.loop_mode = AudioStreamWAV.LOOP_FORWARD
				w.loop_begin = 0
				w.loop_end = w.data.size() / 2   # 16-bit mono
			if s:
				list.append(s)
		_streams[sound] = list
	var list2: Array = _streams[sound]
	if list2.is_empty():
		return null
	if variant >= 0:
		return list2[clampi(variant, 0, list2.size() - 1)]
	var idx := randi() % list2.size()
	if list2.size() > 1 and idx == int(_last_played.get(sound, -1)):
		idx = (idx + 1) % list2.size()
	_last_played[sound] = idx
	return list2[idx]

## Play a sound once. `variant` picks one of its files (0-based); -1 picks at random, never the same twice.
## `min_gap` (seconds) stops the same name firing again too soon.
func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0, pitch_var: float = 0.05, variant: int = -1, min_gap: float = 0.0) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_recent.get(sound, -100.0)) < min_gap:
		return
	_recent[sound] = now
	var s := _stream(sound, variant)
	if s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stop()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_var, pitch_var))
	p.play()

## --- ambience layers ---------------------------------------------------------------------------
## Start (or retarget) a looping layer. `volume` is linear 0..1; a layer already playing this sound
## just fades to the new volume. Playing a different sound on the same layer crossfades.
func layer(layer_name: String, sound: String, volume: float = 1.0, fade_rate: float = 0.8) -> void:
	if not enabled:
		return
	if _layers.has(layer_name):
		var l: Dictionary = _layers[layer_name]
		if l.name == sound:
			l.target = volume
			l.rate = fade_rate
			return
		# crossfade: the old one fades out under a temporary name
		var old_name := layer_name + "~" + str(Time.get_ticks_msec())
		l.target = 0.0
		l.rate = fade_rate
		_layers[old_name] = l
		_layers.erase(layer_name)
	var s := _stream(sound)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = AMB_BUS
	p.stream = s
	p.volume_db = CUT_VOLUME_DB
	p.name = "Layer_" + layer_name
	add_child(p)
	p.play(randf() * 2.0)
	_layers[layer_name] = {"player": p, "target": volume, "current": 0.0, "rate": fade_rate, "name": sound}

func stop_layer(layer_name: String, fade_rate: float = 0.8) -> void:
	if _layers.has(layer_name):
		var l: Dictionary = _layers[layer_name]
		l.target = 0.0
		l.rate = fade_rate

func has_layer(layer_name: String) -> bool:
	return _layers.has(layer_name) and float(_layers[layer_name].target) > 0.0

## Cut the ambience dead for `secs` (a hyper-real insert: only its own dry sound is left).
func cut(secs: float) -> void:
	_cut_left = maxf(_cut_left, secs)

## The lake: everything heard from under water.
func underwater(on: bool) -> void:
	if _under == on:
		return
	_under = on
	for bus_name in [SFX_BUS, AMB_BUS]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0 and AudioServer.get_bus_effect_count(idx) > 0:
			var fx := AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
			if fx:
				fx.cutoff_hz = UNDERWATER_CUTOFF if on else 20500.0
			AudioServer.set_bus_effect_enabled(idx, 0, on)
