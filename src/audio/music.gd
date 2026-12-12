extends Node
## One persistent player per app, across menus, world replacement and runs.
## Store positions, not streams, when a region is out of earshot.

const Score := preload("res://src/audio/score.gd")
const Preferences := preload("res://src/input/preferences.gd")
const POLL := 0.08
const REGION_HOLD := 0.48
const RELEASE_HOLD := 1.15

class Voice extends AudioStreamPlayer:
	var power := 0.0
	var initial := 0.0
	var release := 0.0

var current := ""
var voices: Dictionary[String, Voice] = {}
var _positions := {}
var _pending := ""
var _stable := 0.0
var _safe := 0.0
var _poll := 0.0
var _elapsed := 0.0
var _initial_power := 0.0
var _duration := 1.0
var _duck := 1.0
var _duck_target := 1.0
var _app: Node
var _standalone: bool
var _focused := true
var _suspended := false


func _init(standalone := false) -> void:
	_standalone = standalone
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_app = get_parent()


func _exit_tree() -> void:
	for voice: Voice in voices.values():
		voice.stop()
		voice.stream = null


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: _focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN: _focused = true
		NOTIFICATION_APPLICATION_PAUSED: _suspended = true
		NOTIFICATION_APPLICATION_RESUMED: _suspended = false
		_: return
	for voice: Voice in voices.values():
		voice.stream_paused = not _focused or _suspended


func _process(delta: float) -> void:
	if not _focused or _suspended: return
	var volume := float(_app.settings.get("music_volume", Preferences.DEFAULTS.music_volume))
	if volume <= 0.0:
		if not voices.is_empty():
			for cue: String in voices.keys(): _retire(cue)
			current = ""
			_poll = 0.0
		return
	_poll += delta
	if _poll >= POLL or current.is_empty():
		_request(_select(), _poll)
		_poll = 0.0
	_duck = move_toward(_duck, _duck_target, delta * 1.3)
	_mix(delta, volume * _duck)


func _select() -> String:
	_duck_target = 1.0
	if _standalone:
		if _app.modal in ["title", "journey_options", "credits", "licence", "seed"]: return "title"
		if _app.modal == "load" and _app.load_from_title: return "title"
		if _app.settings_from_title and _app.modal in ["settings", "controls", "settings_advanced",
				"rebind", "rebind_confirm", "rebind_reset"]: return "title"
		if _app.modal not in ["", "settings"]: _duck_target = 0.62
		return Score.legacy(_app)
	if is_instance_valid(_app.authored):
		var journey: Node = _app.authored
		if journey.modal not in ["", "camp", "audio"]: _duck_target = 0.62
		return Score.story(journey)
	if is_instance_valid(_app.arcade):
		var run: Node = _app.arcade
		if run.state in ["pause", "upgrade", "cache", "cashout", "event"] and not run.hud.audio_settings_open:
			_duck_target = 0.62
		return Score.survival(run)
	if _app.session == null: return "title"
	if _app.checkpoint_loading: return ""
	if _app.modal not in ["", "Settings"]: _duck_target = 0.62
	return Score.legacy(_app._journey_audio_host())


func _request(cue: String, interval := POLL) -> void:
	# An unfinished world keeps the previous score. Don't let a flickering
	# border, a short search gap or one fallen member of a pack restart it.
	if cue != _pending:
		_pending = cue
		_stable = 0.0
	if cue.is_empty(): return
	var combat := cue in Score.COMBAT
	# Time out of combat keeps accumulating across safe region boundaries.
	_safe = 0.0 if combat else _safe + interval
	if cue == current: return
	if not current.is_empty() and not combat and cue not in ["title", "lobby", "victory", "defeat"]:
		_stable += interval
		if current in Score.COMBAT:
			if _safe < RELEASE_HOLD: return
		elif _stable < REGION_HOLD: return
	_transition(cue, 0.75 if combat else (1.4 if current.is_empty() else 2.6))


func _transition(cue: String, seconds: float) -> void:
	if not voices.has(cue):
		var voice := Voice.new()
		voice.stream = load("res://assets/audio/music/%s.ogg" % cue)
		voice.volume_linear = 0.0
		add_child(voice)
		voice.play(_positions.get(cue, 0.0))
		voices[cue] = voice
	# A third cue can arrive mid-fade. Capture the instantaneous power, then
	# finish older tails promptly without extending their original deadlines.
	_initial_power = 0.0
	for id: String in voices:
		var voice: Voice = voices[id]
		_initial_power += voice.power
		voice.initial = voice.power
		if id == current:
			voice.release = seconds
		elif id != cue:
			voice.release = minf(0.35, voice.release - _elapsed)
	current = cue
	_duration = seconds
	_elapsed = 0.0


func _mix(delta: float, gain: float) -> void:
	if current.is_empty(): return
	_elapsed = minf(_duration, _elapsed + delta)
	# Equal-power crossfade. Give the destination exactly the power released
	# by the outgoing voices, including any unfinished fade from silence.
	var incoming := lerpf(_initial_power, 1.0, smoothstep(0.0, _duration, _elapsed))
	for cue: String in voices.keys():
		if cue == current: continue
		var voice: Voice = voices[cue]
		if _elapsed >= voice.release:
			_retire(cue)
			continue
		voice.power = voice.initial * (1.0 - smoothstep(0.0, voice.release, _elapsed))
		voice.volume_linear = sqrt(voice.power) * gain
		incoming -= voice.power
	var destination: Voice = voices[current]
	destination.power = clampf(incoming, 0.0, 1.0)
	destination.volume_linear = sqrt(destination.power) * gain


func _retire(cue: String) -> void:
	var voice: Voice = voices[cue]
	_positions[cue] = fmod(voice.get_playback_position(), voice.stream.get_length())
	voice.stop()
	voice.stream = null
	voice.queue_free()
	voices.erase(cue)
