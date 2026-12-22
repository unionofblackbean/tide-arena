extends Node
## Pre-rendered, bounded polyphony. One instance lives across all rounds.
const EVENTS = ["a", "e", "q", "step", "hit", "heavy", "kill", "hurt", "death", "spawn"]
const DB = {"step":-20, "a":-9, "e":-7, "q":-5, "hit":-9, "heavy":-6, "kill":-4, "hurt":-8, "death":-6, "spawn":-8, "ui":-8, "win":-4, "item":-7, "pad":-8, "mud":-13}
const PRIORITY = {"step":0, "a":1, "e":2, "q":3, "hit":1, "heavy":2, "kill":4, "hurt":2, "death":3, "spawn":2, "ui":3, "win":4, "item":2, "pad":2, "mud":0}
const MIN_INTERVAL = {"step":108, "a":43, "e":70, "q":90, "hit":74, "heavy":95, "kill":420, "hurt":220, "death":130, "spawn":150, "ui":45, "win":1000, "item":140, "pad":120, "mud":260}
const VOICES = 14
const MUSIC_BUS = &"ArenaMusic"
const SFX_BUS = &"ArenaEffects"
var _clips: Dictionary
var _tracks: Dictionary
var _voices: Array[AudioStreamPlayer2D]
var _decks: Array[AudioStreamPlayer]
var _last: Dictionary
var _mode := ""
var _active := 0
var _fade: Tween
var _rng := RandomNumberGenerator.new()

var speech=AudioStreamPlayer.new()
var lines={}
var spoken_at=-5000
func say(hero,event):
	if hero!=18 or event=="pick" or not lines.has(event) or AudioServer.is_bus_mute(AudioServer.get_bus_index(SFX_BUS)): return
	var now=Time.get_ticks_msec()
	if event=="a" and (speech.playing or now-spoken_at<4200): return
	if event=="kill" and speech.playing: return
	speech.stream=lines[event]
	speech.play()
	spoken_at=now

func _ready() -> void:
	add_child(speech)
	if DisplayServer.get_name() == "headless" and not "--test-audio" in OS.get_cmdline_user_args():
		return
	for bus in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1, bus)
	speech.bus=SFX_BUS
	speech.volume_db=-7.0
	for k in ["a","e","q","death","kill","ready"]: lines[k]=load("res://audio/remi_%s.wav"%k)
	var limiter_exists := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectLimiter:
			limiter_exists = true
	if not limiter_exists:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.8
		limiter.threshold_db = 0.0
		AudioServer.add_bus_effect(0, limiter)
	set_levels(.8, .9)
	for event in EVENTS:
		var samples: Array[AudioStream] = []
		for hero in preload("res://roster.gd").DATA.size():
			var path="res://audio/%02d_%s.wav" % [hero, event]
			if not ResourceLoader.exists(path): path="res://audio/16_%s.wav" % event
			samples.append(load(path))
		_clips[event] = samples
	for event in ["win", "ui", "item", "pad", "mud"]:
		_clips[event] = [load("res://audio/%s.wav" % event)]
	for name_ in ["menu", "play", "end"]:
		var track := load("res://audio/%s.ogg" % name_) as AudioStreamOggVorbis
		track.loop = true
		_tracks[name_] = track
	for i in 2:
		var deck := AudioStreamPlayer.new()
		deck.bus = MUSIC_BUS
		add_child(deck)
		_decks.append(deck)
	for i in VOICES:
		var v := AudioStreamPlayer2D.new()
		v.bus = SFX_BUS
		v.max_distance = 5000.0
		v.attenuation = .05
		v.panning_strength = 1.55
		v.top_level = true
		add_child(v)
		_voices.append(v)

func set_levels(music_volume: float, sfx_volume: float) -> void:
	_level(MUSIC_BUS, music_volume)
	_level(SFX_BUS, sfx_volume)

func _level(bus: StringName, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0: return
	var level := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, level == 0.0)
	AudioServer.set_bus_volume_linear(idx, level * level)

func music(mode: String) -> void:
	if _decks.is_empty(): return
	if not _tracks.has(mode): mode = "menu"
	if mode == _mode: return
	_mode = mode
	if _fade: _fade.kill()
	var old := _decks[_active]
	_active = 1 - _active
	var next := _decks[_active]
	next.stream = _tracks[mode]
	next.volume_linear = 0.0
	next.play()
	_fade = create_tween().set_parallel()
	_fade.tween_property(old, "volume_linear", 0.0, .27)
	_fade.tween_property(next, "volume_linear", .64 if mode=="play" else .86, .47)
	_fade.chain().tween_callback(old.stop)

func play(hero: int, event: String, pan: float = 0.0) -> void:
	if not _clips.has(event) or AudioServer.is_bus_mute(AudioServer.get_bus_index(SFX_BUS)): return
	var bank: Array = _clips[event]
	var index := clampi(hero, 0, bank.size()-1)
	var now := Time.get_ticks_msec()
	var key := event+str(index)
	if now - int(_last.get(key, -2000)) < int(MIN_INTERVAL[event]): return
	var pick: AudioStreamPlayer2D
	var lowest: int = PRIORITY[event]
	for v in _voices:
		if not v.playing:
			pick = v
			break
		var rank := int(v.get_meta(&"priority",0))
		if rank < lowest:
			pick = v
			lowest = rank
	if not pick: return
	_last[key] = now
	pick.set_meta(&"priority", PRIORITY[event])
	var center := get_viewport().get_visible_rect().size * .5
	var side := clampf(pan, -1.0, 1.0)
	pick.position = center + Vector2.RIGHT * side * center.x * .8
	pick.stream = bank[index]
	pick.volume_db = float(DB[event]) - 4.5*absf(side) + _rng.randf_range(-.6,.6)
	pick.pitch_scale = _rng.randf_range(.91,1.09) if event in ["step","hit","a","heavy"] else 1.0
	pick.play()

func silence():
	speech.stop()
	if _fade: _fade.kill()
	for deck in _decks: deck.stop()
	for v in _voices: v.stop()
