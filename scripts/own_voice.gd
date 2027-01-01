class_name OwnVoice
extends AudioStreamPlayer
## Your own voice, from the recordings in voices/ (see tools/lock_voices.py): pain, effort, fear,
## coughing and all the rest. It is only for you. She hears what you do, not this, so nothing
## changes in the game. Without the recordings every call returns false and the old sound plays.

## Who gets the breath when two things happen at once: the higher one.
const RANK := {broken = 6, hurt = 5, gasp = 5, gag = 4, gag_shut = 4, land_hurt = 4, ouch = 4, crushed = 3, fright = 4, land = 3, groan = 3, cough = 3,
	bite = 2, tasty = 2, awful = 3, drink = 2, refreshed = 2, bandage = 2, sting = 2, better = 2, relieved = 2, medin = 2, medout = 2}
const LOUDER := {broken = 3.0, hurt = 2.0, land_soft = -8.0, effort = -5.0, hiding = -6.0, relieved = -4.0, lying = -4.0, no = -8.0, think = -8.0, found = -6.0,
	done = -5.0, home = -4.0, yawn = -5.0, busy = -8.0, bite = -5.0, tasty = -5.0, drink = -4.0, refreshed = -4.0, cold = -5.0, daze = -4.0, cry = -4.0,
	groan = -3.0, medin = -8.0, medout = -8.0}
const COVERED := -10.0  # dB behind your hand
const BREAKS := 0.2  # seconds from the crack to the scream
## Things that go on, and the seconds between two sounds about them.
const AGAIN := {crushed = [3.0, 6.0], effort = [6.0, 11.0], hiding = [22.0, 45.0], cough = [22.0, 45.0], cold = [18.0, 35.0], lying = [14.0, 28.0],
	daze = [25.0, 50.0], cry = [50.0, 100.0], yawn = [45.0, 90.0]}
const BREATHS := ["run", "spent", "scared", "hurt", "dying"]

var mute := false  # she has cut out your tongue
var on := false  # set by the game: you are alive and in it
var shut_in := false  # and in the place where she keeps you
var squeezed := false  # in her fist
var last := ""  # what you heard last, for tests
var _p: Player
var _left := 0.0
var _rank := 0
var _took := {}  # kind: the take you heard last
var _wait := {}  # kind: seconds until it may be heard again
var _sore := 0.0  # small hurts that add up
var _broken_in := -1.0
var _hit_ago := 99.0
var _feared := 0.0  # seconds that she has been close
var _calm := 0.0
var _breath := ""
var _about := ""  # what you made a sound about last


func _init(p: Player) -> void:
	_p = p
	bus = Sfx.CLOSE


func talking() -> bool:
	return _left > 0.0


## Lets out a sound of this kind, and not again within `every` seconds. False only if there is no
## recording of it: then the old sound has to do.
func cry(kind: String, loud := 0.0, every := 0.0) -> bool:
	var n := Voice.takes("you_" + kind)
	var rank: int = RANK.get(kind, 1)
	if n == 0:
		return false
	if (mute or _p.senses.lips > 0.0) and kind not in ["broken", "hurt", "ouch", "groan", "cry", "gag", "gasp"]:
		return true
	if not on or _wait.get(kind, 0.0) > 0.0 or _left > 0.0 and rank <= _rank:
		return true  # you have only one mouth
	var i := Sfx.dice.randi_range(1, n)
	if n > 1 and i == _took.get(kind, 0):
		i = i % n + 1
	_took[kind] = i
	last = kind
	var shut := mute or _p.senses.lips > 0.0
	bus = &"Walls" if shut else Sfx.CLOSE  # nothing in there to make words or a scream with
	stream = Voice.stream_of("you_%s_%d" % [kind, i])
	volume_db = loud + LOUDER.get(kind, 0.0) + (COVERED if _p.mouth_covered and kind != "gag_shut" else 0.0)
	pitch_scale = Sfx.vary(0.98, 1.03)
	_left = stream.get_length()
	_rank = rank
	_wait[kind] = maxf(every, 0.01)
	play()
	return true


func hush() -> void:
	_left = 0.0
	_broken_in = -1.0
	_sore = 0.0
	stop()


## A new body, that can be hurt.
func belong_to(health: BodyHealth) -> void:
	hush()
	mute = false
	_wait.clear()
	_feared = 0.0
	_calm = 0.0
	health.hit.connect(_on_hit)
	health.part_fractured.connect(_on_broken)
	health.part_crushed.connect(_on_broken)
	health.died.connect(func(_cause: String) -> void: hush())


func _on_hit(part: int, amount: float) -> void:
	_hit_ago = 0.0
	if _broken_in >= 0.0:
		return
	if amount < 2.0:
		_sore += amount
		if _sore < 4.0:
			return
	_sore = 0.0
	if amount > BodyHealth.MAX_HP[part] * 0.25:
		cry("hurt", 0.0, 1.0)
	else:
		cry("ouch", 0.0, 1.6)


func _on_broken(_part: int) -> void:
	if _broken_in < 0.0 and not (_rank == RANK.broken and _left > 0.0):
		_broken_in = BREAKS


## Panting, as a loop: one of BREATHS.
func breathe(going: bool, how: String, volume: float, pitch := 1.0) -> void:
	var loop := _p.sfx.breath
	going = going and not talking()
	if Voice.takes("you_breath_run") == 0:
		_p.sfx.set_loop(loop, going, volume, pitch)
		return
	if going and how != _breath and (not loop.playing or _wait.get("breath", 0.0) <= 0.0):
		_breath = how
		_wait["breath"] = 3.0
		loop.stop()
		loop.stream = Voice.stream_of("you_breath_" + how)
		(loop.stream as AudioStreamOggVorbis).loop = true
	# A voice that is played faster is somebody else's.
	_p.sfx.set_loop(loop, going, volume, clampf(pitch, 0.94, 1.06))


func _physics_process(dt: float) -> void:
	_hit_ago += dt
	if _left > 0.0:
		_left -= dt
	for kind: String in _wait:
		_wait[kind] -= dt
	if not on or _p.health.dead:
		return
	if _broken_in >= 0.0:
		_broken_in -= dt
		if _broken_in < 0.0:
			cry("broken")
			_broken_in = -1.0
	var close := _p.dread > 0.5
	_feared = _feared + dt if close else _feared
	_calm = 0.0 if _p.dread > 0.12 else _calm + dt
	if _calm > 2.5 and _feared > 0.0:
		if _feared > 4.0 and not _p.held and not shut_in:
			cry("relieved", 0.0, 30.0)
		_feared = 0.0
	_go_on(_on_your_mind(close))


## What you would make a sound about by now, the worst first, or "".
func _on_your_mind(close: bool) -> String:
	if not _p.pinned_parts.is_empty() or squeezed or _hit_ago < 4.0 and (_p.glued or _p.trampled or _p.is_pinned and not _p.held):
		return "crushed"
	if _p.mouth_covered:
		return ""
	if _p.climbing() and _p.velocity.length() > 0.6 or (_p.hauling() or _p.towing()) and _p.velocity.length() > 0.3:
		return "effort"
	if _p.needs.sick > 0.0 or _p.needs.level.water < 12.0:
		return "cough"
	if close:
		return "hiding" if not _p.held and not shut_in and _p.still_time + _feared > 5.0 else ""
	if _p.cold > 0.35:
		return "cold"
	if _p.health.pain() > 0.3:
		return "lying"
	if _p.mind.share() < 0.3:
		return "daze"
	if shut_in and _p.mind.share() < 0.65:
		return "cry"
	if _p.needs.level.energy < 18.0:
		return "yawn"
	return ""


func _go_on(what: String) -> void:
	if what == "":
		_about = ""
		return
	var gap: Array = AGAIN[what]
	if what != _about:
		_about = what
		# Not all at once: it has to get to you first.
		_wait[what] = maxf(_wait.get(what, 0.0), Sfx.vary(0.4, 1.2) if what in ["crushed", "effort"] else Sfx.vary(3.0, 9.0))
	cry(what, 0.0, Sfx.vary(gap[0], gap[1]))
