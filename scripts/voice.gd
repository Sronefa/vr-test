class_name Voice
extends AudioStreamPlayer3D
## Her voice, from the recordings in voices/ (see tools/lock_voices.py). Some of her lines were
## recorded, and she says those out loud. For all others there is a murmur in the same voice that
## fits what you read. Without the recordings she is as silent as she always was.

const FOLDER := "res://voices"
const LOUD := 2.0  # dB
const PAUSE := 3.0  # seconds between two murmurs
const SLEEPS := ["asleep", "snooze", "cheese in her sleep"]
## Part of the name of a moment, or of what she says, and the mood that goes with it.
const BY_WORDS := [["ugh", "disgusted"], ["eww", "disgusted"], ["bleh", "disgusted"], ["gross", "disgusted"], ["stink", "disgusted"], ["shh", "hush"], ["aww", "amused"]]
const BY_MOMENT := [["yawn", "yawn"], ["bed", "tired"], ["home", "tired"], ["room searched", "annoyed"], ["lost", "annoyed"], ["slip", "annoyed"], ["gives up", "annoyed"],
	["you win", "annoyed"], ["clever", "annoyed"], ["itch", "annoyed"], ["stubborn", "annoyed"], ["noise", "search"], ["listens", "search"], ["under there", "search"],
	["not here", "search"], ["same room", "search"], ["come out", "search"], ["waits", "search"], ["traces", "search"], ["checks", "search"], ["where", "search"],
	["nurs", "warm"], ["gift", "warm"], ["good as new", "warm"], ["obeyed", "warm"], ["fridge", "think"], ["stove", "think"], ["dishes", "think"], ["phone lost", "think"],
	["mirror", "think"], ["wardrobe", "think"], ["perfume", "think"], ["shoes", "think"], ["record", "think"], ["laundry", "think"], ["watching", "think"], ["crumbs", "annoyed"]]

static var _files := {}  # name without number: how many takes, or 0 for the only one
static var _read := false
static var _letters := RegEx.create_from_string("[^a-z0-9]")

var sfx: Sfx
var her: Friend
var said := ""  # the file she said last, for tests
var _next: Array[String] = []
var _left := 0.0  # seconds of what she is saying. The clock of the game, not of the speakers
var _since := 99.0
var _loud := 0.0
var _last := {}  # mood: the take you heard last
var _in_your_ear := false  # nobody is there to be heard, only her words on a card


static func any() -> bool:
	if not _read:
		_read = true
		for file in ResourceLoader.list_directory(FOLDER):
			var name_ := file.get_basename()
			if name_.begins_with("line_") or not name_.right(1).is_valid_int():
				_files[name_] = 0
			else:
				var kind := name_.left(name_.rfind("_"))
				_files[kind] = int(_files.get(kind, 0)) + 1
	return not _files.is_empty()


static func takes(kind: String) -> int:
	return maxi(1, _files[kind]) if any() and _files.has(kind) else 0


static func stream_of(file: String) -> AudioStream:
	return load(FOLDER.path_join(file + ".ogg"))


## The same as key() in tools/lock_voices.py: only letters and digits count.
static func key(text: String) -> int:
	var n := 5381
	for c in _letters.sub(text.to_lower(), "", true).to_ascii_buffer():
		n = (n * 33 + c) & 0xFFFFFFFF
	return n


static func file_of(text: String) -> String:
	var file := "line_%d" % key(text)
	return file if any() and _files.has(file) else ""


static func recorded(text: String) -> bool:
	return file_of(text) != ""


## One of her tunes, going round, or the one that the game has always had.
func tune(which: String) -> AudioStream:
	if not any() or not _files.has("her_" + which):
		return sfx.sounds[which]
	var out := stream_of("her_" + which) as AudioStreamOggVorbis
	out.loop = true
	return out


func _ready() -> void:
	panning_strength = Sfx.SIDES
	max_distance = 158.0 * Kitchen.K
	unit_size = Sfx.REACH * 1.4 * Kitchen.K


func talking() -> bool:
	return _left > 0.0


## Says it, or murmurs. Returns how many seconds the words take, 0 if they were not recorded.
func tell(text: String, moment := "", in_your_ear := false) -> float:
	if not any():
		return 0.0
	quiet()
	_in_your_ear = in_your_ear
	var all := 0.0
	for part in [text] if recorded(text) else text.split("\n"):
		var file := file_of(part)
		if file != "":
			_next.append(file)
			all += stream_of(file).get_length() + 0.2
	if in_your_ear and not _next.is_empty():
		_left = Recap.APPEAR[2]  # together with the words on the card
	elif not _next.is_empty():
		_begin(_next.pop_front())
	elif in_your_ear or moment in SLEEPS:
		pass
	elif text.begins_with("*cough*"):
		utter("choke")
	elif not text.begins_with("*") and _since > PAUSE:
		utter(mood(moment, text))
	return all


static func mood(moment: String, text: String) -> String:
	var low := text.to_lower()
	for w: Array in BY_WORDS:
		if low.contains(w[0]):
			return w[1]
	for w: Array in BY_MOMENT:
		if moment.contains(w[0]):
			return w[1]
	if text.ends_with("!") or text.ends_with("~"):
		return "delighted"
	return "amused" if text.ends_with("?") or Sfx.dice.randf() < 0.5 else "cold"


func has(what: String) -> bool:
	return takes("her_" + what) > 0


## A sound without words. False if there is none, or if she is saying something.
func utter(what: String, loud := 0.0) -> bool:
	var n := takes("her_" + what)
	if n == 0 or talking():
		return false
	var i := Sfx.dice.randi_range(1, n)
	if n > 1 and i == _last.get(what, 0):
		i = i % n + 1
	_last[what] = i
	_begin("her_%s_%d" % [what, i], loud)
	return true


func quiet() -> void:
	_next.clear()
	_left = 0.0
	stop()


func _begin(file: String, loud := 0.0) -> void:
	said = file
	stream = stream_of(file)
	_left = stream.get_length()
	_loud = loud
	_carry()
	play()


func _carry() -> void:
	if _in_your_ear:
		global_position = sfx._ears + Vector3(0, 0.2, 0)
		volume_db = -4.0
		max_db = -4.0
		bus = &"Master"
	elif her.whispers != Vector3.INF:
		# A breath more than a voice, and right there.
		global_position = her.whispers
		volume_db = -9.0
		max_db = -6.0
		bus = Sfx.CLOSE
	else:
		max_db = 3.0
		sfx.carry(self, her.body.eye() - Vector3(0, 1.6 * Kitchen.K, 0), LOUD + _loud)


func _process(dt: float) -> void:
	if _left <= 0.0:
		_since += dt
		return
	_since = 0.0
	_left -= dt
	if _left <= 0.0 and not _next.is_empty():
		_begin(_next.pop_front())
	else:
		_carry()
