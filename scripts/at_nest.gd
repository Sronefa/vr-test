class_name AtNest
extends Trick
## Evelyn at your mouse hole. Before she knows it she only stops by the wall. Then she gets
## down on the floor and does one of the things in PLANS. Each is a list of steps, as in
## SockTrick: a step has a function that is called every tick and says when it is done.
##
## She kneels along the wall, puts her cheek on the floor and has her eye or her lips at the
## hole, see FriendBody.lie. Her fingers come into the room as far as they are long, but never
## through your eyes: see `_feel_to`. Nothing of her goes through the wall either.

const PLANS := {
	"warn": ["go", "wonder"],
	"empty": ["go", "knock", "kneel", "down", "nobody", "up"],
	"talk": ["go", "kneel", "talk", "up"],
	"eye": ["go", "knock", "kneel", "down", "eye", "up"],
	"finger": ["go", "knock", "kneel", "down", "eye", "poke", "feel", "pull", "up"],
	"breath": ["go", "knock", "kneel", "down", "eye", "breathe", "up"],
	"siege": ["go", "knock", "kneel", "down", "eye", "siege", "up"],
	"tape": ["go", "knock", "kneel", "down", "eye", "shut", "up"],
	"sock": ["go", "knock", "kneel", "down", "eye", "stuff", "guard", "up"],
	"false": ["go", "kneel", "down", "eye", "poke", "feel", "pull", "up"],  # see FalseEnd
}
## How likely each is when she finds you, and on a visit later.
const FIRST := {"sock": 4.0, "eye": 1.5, "finger": 1.5, "breath": 1.2, "siege": 1.0, "tape": 1.0}
const LATER := {"talk": 4.0, "eye": 2.0, "finger": 1.6, "sock": 1.2, "breath": 1.4, "siege": 0.7, "tape": 0.8}

const SPOT := Vector3(-31.9, 0, 6.5)  # layout units: where she kneels down
const AHEAD := Vector3(-0.64, 0, 0.77)  # and which way: along the wall, a little toward it
## All of these in metres of the mouse hole. The wall is 1 m thick.
const FRONT := DenRoom.EAST + 1.0  # its other side
const EYE := Vector3(FRONT + 1.95, 2.1, 0)  # the tip of her nose almost touches the wall
const LIPS := Vector3(FRONT + 0.95, 2.4, 0)
const ASIDE := Vector3(FRONT + 9.5, 5.6, 5.0)  # her chin, while it is her hand that looks for you
const REACH := 4.0  # how far her fingers come into the room
const WIDE := 1.75  # half of four fingers, and how thick they are
const THICK := 0.95
const UNDER := 1.1  # how far the rest of her hand hangs below her fingertips
const LOW := THICK / 2.0 + 0.03
const SKIMS := 0.05  # what is lowest of her hand is this far over the floor
const TOUCH := 0.14  # this near to her fingers, a hand of yours is on them
const OFF := 0.12  # her little finger needs more room in the hole than her thumb
const STOPS := 0.45  # metres in front of you when you stand in her way
const SNUG := 0.07  # and this is how near they come to your eyes when they close
const AIR := 0.36  # between your eyes and her
const HANDS := [Vector3(-33.4, 0, 14.4), Vector3(-36.4, 0, 9.4)]  # layout units: where her palms are on the floor
const FEELS := 26.0  # seconds
const BEHIND := 1.6  # her fingertips are this far behind you when she has you in her fist
const OUTSIDE := Vector3(FRONT + 2.6, 0, 0.4)  # where she drags you
const HOLDS := 0.34  # metres between your hand and something solid
const BREATHS := 3
const BLOWS := 7.5  # metres a second
const DRAWS := 6.5
const HOURS := 190.0  # seconds of a siege, and how much faster they pass
const PASSES := 3.2
const LISTENS := Vector2(9.0, 15.0)
const WANDERS := Vector2(11.0, 19.0)
const GIVES_UP := 0.8 * Needs.DAY  # seconds with a sock in your door

const LINES := {
	"warn": ["Hm. Was there always a hole down there?", "Something keeps rustling behind this wall...", "Mice? No... mice don't leave the light on."],
	"found": ["THERE you are. You LIVE in here?", "Oh my god. It has a little lamp.", "So this is where you go every night~"],
	"eye": ["I see you~", "Don't get up. I'm only looking.", "It's so cute in there."],
	"eye bye": ["Sleep well. I know where you live~", "I won't tell anybody."],
	"nobody": ["Nobody home? I can wait~", "Hm. Your lamp is on, but you're out."],
	"talk": ["Knock knock~ I know you're awake.", "You were loud last night, neighbour.", "Did you eat today? I could bring you something. Come out and get it.",
		"I put my ear on the wall sometimes. You talk in your sleep.", "You've made it so pretty in there. It would be a shame.", "I could just take the skirting board off, you know."],
	"poke": ["Let me feel your little bed~", "Where are you... where are you...", "Hold still, I can't see a thing."],
	"touched": ["Oh! What's THIS?", "That was warm.", "Was that a leg?"],
	"hooked": ["Got you~", "Out you come, little one."],
	"nothing": ["Hm. Only furniture.", "You're flat as a flea, aren't you?"],
	"breathe": ["It's cold in there. Let me warm you up.", "Say aaah~"],
	"sucked": ["Mmh! Got you."],
	"breath bye": ["There. Now it smells of me."],
	"siege": ["I've got all day.", "You have to come out some time. You have to drink.", "Go on. Do whatever you do all day."],
	"siege on": ["Still there. Me too.", "Are you thirsty yet?", "I can hear your stomach~", "Don't mind me."],
	"siege bye": ["Ugh, my shoulder. Fine. You win today.", "Fine! I need the toilet."],
	"tape": ["And... shut. Goodnight, little mouse.", "There. Now you're safe in there. Sleep tight."],
	"stuff": ["I wore this one all week. Just for you~", "Here. So you don't get a draught."],
	"guard": ["Can you smell it yet?", "Breathe in~", "It gets worse, you know.", "Just knock when you've had enough."],
	"listen": ["Shh. I'm listening.", "Quiet now. What are you doing in there?"],
	"false": ["Did you think that was it?", "You don't get to die. Not yet."],
	"heard": ["Hey! Hands off my sock.", "I HEARD that. Back in with it."],
	"sock bye": ["Still not asleep? Stubborn little thing.", "Fine. I need that sock."],
}

var on := false
var blows := Vector3.ZERO  # what her breath does to you, in metres a second
var plan := ""
var steps: Array = []
var time := 0.0
var listening := false
var _n: NestHunt
var _game: Node3D
var _her: Friend
var _p: Player
var _begun := false
var _count := 0
var _until := 0.0
var _tip := Vector3.ZERO  # of her fingers, in metres of the mouse hole
var _rise := 0.0  # how much higher her hand is than its flat fingers would need, so that none of it is in the floor
var _low := 0.0  # where its lowest skin was
var _ticks := 0
var _grip: InHand  # once you are between her fingers
var _held: Node3D  # the sock in her hand, before it goes in
var _goal := Vector3.ZERO
var _notice := 0.0  # how sure she is that this is you
var _hooked := false
var _here := false  # you were at home when she looked in
var _spent := 0.0
var _shift := 0.0  # when she next moves about
var _drag := Vector3.ZERO
var _way := 0.0  # which way her breath goes: -1 in, 1 out
var _loop: AudioStreamPlayer3D
var _blown := {}


func _init(n: NestHunt) -> void:
	id = "nest"
	_n = n
	_game = n.game
	_her = _game.friend
	_p = _game.player


func deaf() -> bool:
	return true


func blind() -> bool:
	return true


## She is down there, or as good as.
func close() -> bool:
	return on and not steps.is_empty() and plan != "warn" and steps[0] not in ["go", "up"]


## What she does this time, never the same as last time.
func choose(at_home: bool) -> String:
	if not at_home:
		return "empty"
	var from: Dictionary = LATER if _n.found else FIRST
	var all := 0.0
	for what: String in from:
		all += 0.0 if what == _n.last else float(from[what])
	var at := _her.rng.randf() * all
	for what: String in from:
		at -= 0.0 if what == _n.last else float(from[what])
		if at < 0.0:
			return what
	return "eye"


func begin(_f: Friend) -> void:
	on = true
	_her.body.gap_wall = Kitchen.HOME.x + FRONT
	_her.body.gap_hole = Vector3(Kitchen.HOME.z, DenRoom.HOLE.x, DenRoom.HOLE.y)
	steps = (PLANS[plan] as Array).duplicate()
	_begun = false
	_here = false
	_hooked = false
	_spent = 0.0
	listening = false


func tick(_f: Friend, dt: float) -> bool:
	_her._grace = maxf(_her._grace, 0.5)
	if _p.health.dead and not steps.is_empty() and steps[0] not in ["up", "go"]:
		steps = ["up"]
		_begun = false
	if steps.is_empty():
		return true
	if _outside():
		return true
	if not _begun:
		_begun = true
		time = 0.0
		_shift = 1.5
		if has_method("_start_" + steps[0]):
			call("_start_" + steps[0])
	time += dt
	var now: String = steps[0]
	if call("_do_" + now, dt) and not steps.is_empty() and steps[0] == now:
		steps.pop_front()
		_begun = false
	return steps.is_empty()


func stop(_f: Friend) -> void:
	on = false
	steps = []
	_n.plug.cork = false
	_quiet()
	blows = Vector3.ZERO
	var b := _her.body
	b.probe = null
	b.probe_hook = 0.0
	b.probe_palm = Vector3.DOWN
	b.probe_way = Vector3.LEFT
	b.plant = [null, null]
	b.gape = 0.0
	b.watching = null
	b.clear_of = null
	b.lie = 0.0
	b.gap_wall = NAN
	b.restless = 1.0
	_let_go()
	b.reach_point = null
	b.drowsy = 0.0
	_her._crouch_goal = 0.0
	_p.fx.set_layer("her breath", 0.0)
	if plan != "warn" and plan != "":
		_n.done(plan)


## You got out while she was at it, and she sees you.
func _outside() -> bool:
	if Kitchen.in_hole(_p.global_position, 0.2) or plan == "warn" or not _p.active:
		return false
	if _her.body.lie > 0.5 or _her.visibility() < 0.1:
		return false
	_her.suspicion.last_known = _p.global_position
	_her.suspicion.unseen = 0.0
	_her.suspicion.value = Suspicion.HUNT_AT
	return true


func _say(what: String, seconds := 3.5) -> void:
	var from: Array = LINES[what]
	_her.cut_in(from[_her.rng.randi() % from.size()], seconds)


func _follow(next: Array) -> void:
	steps = next
	_begun = false


func _hole() -> Vector3:
	return Kitchen.HOME + Vector3(DenRoom.EAST + 1.0, 1.0, 0)


func _local(p: Vector3) -> Vector3:
	return p - Kitchen.HOME


# --- Getting there --------------------------------------------------------

func _start_go() -> void:
	_her._crouch_goal = 0.0
	_her._path = _her.kitchen.path(_her.body.ground, SPOT * Kitchen.K)
	_her._path.append(SPOT * Kitchen.K)


## What she turns to before she kneels, so that there is room for her along the wall.
func _along() -> Vector3:
	return (SPOT + AHEAD * 30.0) * Kitchen.K


func _do_go(dt: float) -> bool:
	_her.body.look_at_point = _hole()
	_her._walk(dt, (7.0 if plan == "warn" else 6.0) * Kitchen.K)
	if not _her._path.is_empty():
		return time > 60.0
	_her._face(_along(), dt)
	return time > 60.0 or _her._facing(_along()) and _her._swing_foot < 0


## She stands there and looks at the skirting board. You hear her stop.
func _start_wonder() -> void:
	_say("warn", 4.5)


func _do_wonder(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her.body.look_at_point = _hole()
	if time > 3.0:
		_her._crouch_goal = 0.35
	if time > 7.0:
		_her._crouch_goal = 0.0
	return time > 8.5


func _start_knock() -> void:
	_count = 0


## Your door has to go first. That is the time it buys you.
func _do_knock(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her.body.look_at_point = _hole()
	if not _n.guard.door:
		return true
	_her._crouch_goal = 1.0
	var b := _her.body
	if b.crouch < 0.97:
		time = 0.0
		return false
	# With her fingertips, and between two knocks they wait just in front of it.
	var tap := fmod(time - 0.7, 1.5)
	b.probe = Kitchen.HOME + Vector3(DenRoom.EAST + 0.1 + (0.0 if time < 0.7 else 0.9 * smoothstep(0.0, 0.5, minf(tap, 1.5 - tap))), 1.5, 0.9)
	b.probe_hook = 0.12
	if time > 2.2 + 1.5 * _count:
		_count += 1
		_n.guard.knock()
		if _count == 2:
			_her.cut_in("A door? You made a DOOR?", 3.0)
		if _count >= 5:
			_n.guard.fall()
			b.probe = null
			b.probe_hook = 0.0
			return true
	return false


func _start_kneel() -> void:
	_her._crouch_goal = 1.0


func _do_kneel(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her._face(_along(), dt)
	_her.body.look_at_point = _hole()
	return _her.body.crouch > 0.97 or time > 7.0


func _start_down() -> void:
	if _n.plug.has_sock():
		_n.plug.take_out()
	if _n.plug.tape > 0.0:
		_n.plug.tape = 0.0
		_n.plug._show_all()
		_game.sfx.play("tape", _hole(), 4.0, 0.5)
	_face_at("eye", EYE + Vector3(0.8, 0, 0))
	_her.body.gap_wall = Kitchen.HOME.x + FRONT
	for i in 2:
		_her.body.plant[i] = HANDS[i] * Kitchen.K
	_game.sfx.play("cloth", _hole(), 3.0, 0.6)


## Which part of her face goes where, in metres of the mouse hole.
func _face_at(part: String, at: Vector3) -> void:
	var b := _her.body
	b.gap_part = part
	b.gap = Kitchen.HOME + at
	if b.plant[0] != null:
		# Her left hand goes along, or her arm would have to swing through the floor.
		b.plant[0] = (HANDS[0] + (Vector3(2.4, 0, 2.2) if at == ASIDE else Vector3.ZERO)) * Kitchen.K
	b.gap_way = Vector3.LEFT if part != "chin" else Vector3(-1.0, -0.25, 0.35)
	b.cheek = 1.0 if part != "chin" else 0.3


func _do_down(dt: float) -> bool:
	var b := _her.body
	b.lie = minf(1.0, b.lie + dt / 2.8)
	_n.plug.cork = b.lie > 0.6
	_push_in()
	if b.lie < 1.0:
		return false
	_game.sfx.play("thud", _hole(), -9.0, 0.7)
	_look_in()
	return true


## You stood in the doorway: her face is there now.
func _push_in() -> void:
	if not _n.plug.cork:
		return
	var at := _local(_p.global_position)
	if at.x > DenRoom.EAST - 0.9 and Kitchen.in_hole(_p.global_position, 0.0):
		_p.global_position.x = move_toward(_p.global_position.x, Kitchen.HOME.x + DenRoom.EAST - 0.9, 0.05)


func _look_in() -> void:
	var b := _her.body
	b.watching = _p.head() if Kitchen.in_hole(_p.global_position, 0.0) else null
	b.look_at_point = _p.head() if b.watching != null else Kitchen.HOME


func _start_up() -> void:
	_quiet()
	blows = Vector3.ZERO
	_her.body.probe = null
	_her.body.probe_hook = 0.0
	_her.body.plant = [null if _her.body.plant[0] == null else HANDS[0] * Kitchen.K, null]
	_her.body.watching = null
	_let_go()


func _do_up(dt: float) -> bool:
	var b := _her.body
	b.lie = maxf(0.0, b.lie - dt / 2.4)
	if b.lie < 0.4:
		b.plant[0] = null  # she pushed herself up on that one
	_n.plug.cork = b.lie > 0.6
	if b.lie > 0.0:
		return false
	_n.plug.cork = false
	_her._crouch_goal = 0.0
	return _her.body.crouch < 0.1 or time > 7.0


# --- Looking and talking --------------------------------------------------

func _start_eye() -> void:
	_here = _n.at_home()
	_face_at("eye", EYE)
	if not _here:
		plan = "empty"
		_follow(["nobody", "up"])
		return
	if plan == "false":
		_say("false", 4.0)
	elif not _n.found:
		_say("found", 4.0)
	elif plan == "eye":
		_say("eye", 4.0)
	_n.discover()


func _do_eye(_dt: float) -> bool:
	_look_in()
	_push_in()
	var b := _her.body
	b.stare = 1.0 if time < 2.0 else 0.0
	b.smug = 1.0 if time > 2.5 else 0.0
	_settle_in()
	if plan != "eye":
		return time > 5.0
	if time > 11.0 and _count != 99:
		_count = 99
		_say("eye bye", 4.0)
	return time > 14.5


## Nobody lies still on a hard floor: every few seconds she shifts, puts a hand somewhere else
## or comes a little closer to see you better.
func _settle_in() -> void:
	var b := _her.body
	if time < _shift:
		return
	_shift = time + _her.rng.randf_range(2.5, 6.0)
	var by := Vector3(_her.rng.randf_range(0.0, 0.5), 0, _her.rng.randf_range(-0.45, 0.45))
	b.gap = Kitchen.HOME + EYE + by
	if _her.rng.randf() < 0.4:
		var i := _her.rng.randi() % 2
		var at: Vector3 = HANDS[i] + Vector3(_her.rng.randf_range(-0.2, 0.5), 0, _her.rng.randf_range(-0.8, 0.8))
		b.plant[i] = at * Kitchen.K


func _start_nobody() -> void:
	_face_at("eye", EYE)
	_say("nobody", 4.0)


func _do_nobody(_dt: float) -> bool:
	_look_in()
	return time > 7.0


func _start_talk() -> void:
	_say("talk", 5.0)


func _do_talk(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her.body.look_at_point = _hole()
	return time > 8.0


# --- Her fingers ----------------------------------------------------------

## Her face goes out of the way and looks at the wall above, and four fingers come in, as flat
## as they are. She does this by touch.
func _start_poke() -> void:
	_face_at("chin", ASIDE)
	_her.body.watching = null
	_tip = Vector3(FRONT + 1.4, LOW + 0.5, 0.4)
	_say("poke", 4.0)
	_n.plug.cork = true
	_notice = 0.0
	_rise = 0.4
	_low = SKIMS


func _do_poke(dt: float) -> bool:
	_her.body.look_at_point = _hole()
	if time < 1.6:
		return false
	# Her hand finds the hole first, and only then comes in.
	_put_hand(dt)
	if time < 3.6:
		return false
	_goal = Vector3(1.9, LOW, 0)
	_feel_to(dt, 1.5)
	return _tip.distance_to(_goal) < 0.15 or time > 9.0


## No finger, thumb or heel of her hand goes into the floor, whatever shape it is in.
func _put_hand(dt: float) -> void:
	_ticks += 1
	if _ticks % 2 == 0:
		_low = INF
		for p in _her.body.hand_skin():
			_low = minf(_low, p.y - Kitchen.HOME.y)
	# On its way out it has more room over it as soon as her palm is through the hole.
	var most := lerpf(1.3, 2.0, smoothstep(DenRoom.EAST - 1.4, DenRoom.EAST, _tip.x))
	_rise = clampf(_rise + clampf(SKIMS - _low, -0.5, 1.0) * minf(1.0, dt * (18.0 if _low < 0.0 else 6.0)), 0.0, most)
	if _low < -0.02:
		_her.body.probe_hook = move_toward(_her.body.probe_hook, 0.0, dt * 1.2)
	_her.body.probe = Kitchen.HOME + _tip + Vector3(0, _rise, OFF)


func _start_feel() -> void:
	_until = 0.0
	_count = 0


## Over the floor and whatever stands there. Lying flat and still you are one more lump in it.
func _do_feel(dt: float) -> bool:
	_until -= dt
	if _until <= 0.0:
		_until = _her.rng.randf_range(1.3, 2.4)
		_goal = Vector3(_her.rng.randf_range(DenRoom.EAST - REACH, 1.8), _her.rng.randf_range(LOW, LOW + 0.5), _her.rng.randf_range(-0.55, 0.55))
		if _notice > 0.35:
			_goal = _local(_p.global_position) + Vector3(-0.4, LOW, 0)
		_count += 1
	_feel_to(dt, 1.9 + 1.5 * _notice)
	# Every now and then her fingertips press down and scrape back a little.
	# Over you they are as straight as they go.
	var hook := -0.13 if _tip.y > LOW + 0.5 else 0.02 + 0.07 * maxf(0.0, sin(time * 1.7)) * float(_tip.y < LOW + 0.2)
	_her.body.probe_hook = move_toward(_her.body.probe_hook, hook, dt * 0.4)
	if _tip.y < LOW + 0.2 and sin(time * 1.7) > 0.0 and sin((time - dt) * 1.7) <= 0.0:
		_game.sfx.play("nail_scratch", Kitchen.HOME + _tip, -2.0, Sfx.vary(0.8, 0.95))
	var gap := _gap_to_you()
	var moves := _p.motion()
	var flat := _p.prone
	if gap < 0.12:
		# Only what moves, breathes hard or stands up feels like you.
		var sure := 0.0 if flat and moves < 0.08 else 0.25 + 1.6 * moves + (0.0 if flat else 0.6)
		if sure > 0.0 and _notice <= 0.0:
			_say("touched", 2.5)
		_notice += sure * dt
		for h in _p.hands:
			h.buzz(0.3, 0.05)
	elif moves > 0.25 and gap < 2.5:
		_notice += 0.25 * moves * dt  # she feels the floor tremble
	else:
		_notice = maxf(0.0, _notice - dt * 0.12)
	if (_notice >= 1.0 or _touched() or plan == "false" and time > 5.0) and _in_reach():
		_follow(["hook", "out", "keep"])
		return true
	if time > FEELS:
		_say("nothing", 3.0)
		return true
	return false


## You put a hand on hers, or you ran into it. She has you before you can take it back.
func _touched() -> bool:
	if _p.prone and _p.motion() < 0.08:
		return false
	for h in _p.hands:
		if _her.body.to_fingers(h.global_position)[1] < TOUCH:
			return true
	return not _low_down() and _gap_to_you() < STOPS - 0.15


func _in_reach() -> bool:
	return Kitchen.in_hole(_p.global_position, 0.0) and _local(_p.global_position).x > DenRoom.EAST - REACH - 0.3


## Whether your eyes are so low that her fingers can go over you.
func _low_down() -> bool:
	return _local(_p.head()).y < 0.8


## Toward where she wants them, and over your eyes when you are down on the floor. As long as
## there is no room for that, not at all.
func _feel_to(dt: float, speed: float) -> void:
	var was := _tip
	_tip += (_goal - _tip).limit_length(speed * dt)
	var free := lerpf(0.2, DenRoom.SIDE - WIDE, smoothstep(DenRoom.EAST - 2.0, DenRoom.EAST - 3.2, _tip.x))
	_tip.z = clampf(_tip.z, -free, free)
	_tip.x = maxf(_tip.x, DenRoom.EAST - REACH)
	var eyes := _local(_p.head()) - Vector3(0, _rise, 0)
	var most := DenRoom.HOLE.y - THICK / 2.0 - 0.05 - _rise
	var side := 1.0 - smoothstep(WIDE + AIR, WIDE + AIR + 0.7, absf(eyes.z - _tip.z))
	var near := side * (1.0 - smoothstep(AIR + 0.5, AIR + 1.8, _tip.x - eyes.x))
	var over := eyes.y + UNDER + AIR
	if not _low_down():
		# Whoever stands is as solid as she is: she stops right in front of you.
		_tip.y = move_toward(was.y, LOW, dt * 2.2)
		if not _hooked and absf(eyes.z - _tip.z) < WIDE + 0.2:
			_tip.x = maxf(_tip.x, minf(was.x, eyes.x + STOPS))
	elif near > 0.0 and Kitchen.in_hole(_p.global_position, 1.0):
		_tip.y = move_toward(was.y, maxf(_tip.y, lerpf(LOW, minf(over, most), near)), dt * 2.2)
		if side > 0.0 and _tip.y < over - 0.04:
			# Not high enough yet: she waits, or draws back.
			_tip.x = maxf(_tip.x, minf(eyes.x + AIR + 0.35, was.x + dt * 4.0))
	else:
		_tip.y = move_toward(was.y, _tip.y, dt * 2.2)
	_tip.y = clampf(_tip.y, LOW, maxf(LOW, most))
	_put_hand(dt)
	_aim()


## Her hand is wider than it looks: it turns around the middle of the hole, so that it never
## goes through the edges.
func _aim() -> void:
	var middle := Vector3(DenRoom.EAST + 0.5, clampf(_tip.y, LOW + 0.1, 1.42), 0.0)
	var inside := smoothstep(DenRoom.EAST + 0.5, DenRoom.EAST - 1.5, _tip.x)
	_her.body.probe_way = Vector3.LEFT.lerp((_tip - middle).normalized(), inside).normalized()


## Metres between her fingers and your body.
func _gap_to_you() -> float:
	if not Kitchen.in_hole(_p.global_position, 0.0):
		return INF
	var feet := _local(_p.global_position) + Vector3(0, 0.2, 0)
	var top := _local(_p.head()) - Vector3(0, 0.15, 0)
	if _p.prone:
		feet -= _p.prone_dir * 0.9
	var least := INF
	for n in 5:
		var at := feet.lerp(top, n / 4.0)
		var off := Vector3(maxf(0.0, _tip.x - at.x), maxf(0.0, absf(at.y - _tip.y - _rise) - THICK / 2.0), maxf(0.0, absf(at.z - _tip.z) - WIDE))
		least = minf(least, off.length())
	return least - 0.22


## The hand that is in there closes on you, there and then: over you, down on you, and her
## fingers curl in behind you.
func _start_hook() -> void:
	_say("hooked", 3.0)
	_p.active = false
	_p.is_pinned = true
	_hooked = true
	_p.velocity = Vector3.ZERO
	for h in _p.hands:
		h.let_go()
		h.drop(Vector3.ZERO)
		h.buzz(1.0, 0.4)
	if not _p.prone:
		_p._set_prone(true, _p.facing())
	_game.sfx.play("slap", _p.head(), 0.0, 0.5)
	_game.sfx.play("cloth", _p.head(), 2.0, 0.8)


func _do_hook(dt: float) -> bool:
	const OVER := 0.9  # seconds until she is over you
	var you := _local(_p.global_position)
	var b := _her.body
	_goal = Vector3(maxf(you.x - BEHIND, DenRoom.EAST - REACH - 1.0), LOW, clampf(you.z, -0.55, 0.55))
	if time < OVER and _tip.x > _local(_p.head()).x - BEHIND * 0.6:
		_feel_to(dt, 9.0 * smoothstep(0.1, 0.35, time))
		return false
	_tip = _tip.move_toward(_goal, dt * 3.0)
	_clutch(dt)
	_p.fx.set_layer("grip", 0.45 * smoothstep(OVER, OVER + 0.8, time))
	return time > OVER + 1.1


## Down until she is on you, and shut as far as your eyes leave her room.
func _clutch(dt: float) -> void:
	var b := _her.body
	var room := b.eye_room(_p.eyes())
	b.probe_hook = move_toward(b.probe_hook, 0.3, dt * (0.6 if room > SNUG * 2.0 and _low > 0.0 else 0.0))
	if room < SNUG or _low < -0.02:
		b.probe_hook = move_toward(b.probe_hook, 0.0, dt * 0.8)
	_put_hand(dt)
	if room < SNUG:
		_rise += (SNUG - room) * minf(1.0, dt * 30.0)
	if steps[0] == "hook" and _rise > 1.1 and _low > 0.03 and room > SNUG:
		_rise = move_toward(_rise, 1.1, dt * 2.0)  # or her palm is in the wall over the hole
	_aim()


func _start_out() -> void:
	_drag = _p.global_position
	_until = _tip.x - _local(_drag).x
	_game.sfx.play("scrape", _p.head(), -2.0, 0.8)


## In her fist through your own door, and into the light of the kitchen.
func _do_out(dt: float) -> bool:
	const LONG := 2.2
	var t := smoothstep(0.0, 1.0, minf(1.0, time / LONG))
	var to := Kitchen.HOME + OUTSIDE
	_p.global_position = _drag.lerp(Vector3(to.x, _drag.y, to.z), t)
	_tip = Vector3(_local(_p.global_position).x + _until, _tip.y, lerpf(_tip.z, _local(_p.global_position).z, t))
	_clutch(dt)
	_her.body.clear_of = _p.head()  # her coat lies in front of the hole
	for h in _p.hands:
		h.buzz(0.3, 0.05)
	return time > LONG + 0.2


## Out there her fingers find a better hold, she pushes herself up on her other hand and takes
## you along. From here on it is Trip that carries you.
func _start_keep() -> void:
	var b := _her.body
	_grip = InHand.new(null, _game)
	var head := _p.head()
	b.spares = _p.camera
	b.probe = null
	b.watching = _p.head()
	_grip.take_hold()
	_grip.put_head(head)
	_drag = head
	_game.sfx.play("cloth", _p.head(), 0.0, 0.7)


func _do_keep(dt: float) -> bool:
	const LONG := 3.4
	var b := _her.body
	var t := smoothstep(0.0, 1.0, (time - 0.5) / (LONG - 0.5))
	b.look_at_point = _p.head()
	b.watching = _p.head()
	b.clear_of = _p.head()
	b.lie = 1.0 - smoothstep(0.0, 0.85, t)
	if b.lie < 0.4:
		b.plant[0] = null
	_n.plug.cork = b.lie > 0.6
	var to := b.ground + _her._forward() * InHand.APART * Kitchen.K + Vector3(0, 2.6 * Kitchen.K, 0)
	var at := _drag.lerp(to, t)
	at.y = lerpf(_drag.y, to.y, smoothstep(0.0, 0.8, t))
	_grip.put_head(at)
	b.grasp_thumb = 0.0  # it would lie across your eyes
	_grip.hold(dt)
	_p.fx.set_layer("grip", 0.45 * (1.0 - t))
	if time < LONG:
		return false
	_take_you()
	return true


## She has you. Captivity goes on from however she holds you.
func _take_you() -> void:
	_p.fx.blackout = 0.0
	_n.taken()
	_her._caught()


func _start_pull() -> void:
	_goal = Vector3(FRONT + 1.6, LOW + 0.3, 0)


func _do_pull(dt: float) -> bool:
	_feel_to(dt, 3.0)
	_her.body.probe_hook = move_toward(_her.body.probe_hook, -0.13 if _tip.y > LOW + 0.5 else 0.05, dt * 0.4)
	if _tip.x > FRONT + 1.2 or time > 5.0:
		_her.body.probe = null
		return true
	return false


# --- Her breath -----------------------------------------------------------

func _start_breathe() -> void:
	_face_at("mouth", LIPS)
	_her.body.watching = null
	_say("breathe", 3.0)
	_until = 3.2
	_count = 0
	_way = 0.0
	_game.hint("Hold on to something!", 4.0)


## In and out. What is loose flies about, and so do you unless you hold on to something.
func _do_breathe(dt: float) -> bool:
	_push_in()
	_until -= dt
	if _until <= 0.0:
		if _way == 0.0 and _count >= BREATHS:
			_say("breath bye", 3.5)
			_quiet()
			blows = Vector3.ZERO
			_her.body.gape = 0.0
			_p.fx.set_layer("her breath", 0.0)
			return true
		if _way == 0.0:
			_way = -1.0
			_until = 2.6
			_play("draw")
		elif _way < 0.0:
			_way = 1.0
			_until = 3.6
			_play("gust")
			_blown.clear()
		else:
			_way = 0.0
			_until = 1.1
			_count += 1
			_quiet()
	_her.body.gape = move_toward(_her.body.gape, 0.55 if _way != 0.0 else 0.0, dt * 1.6)
	var strong := 0.0
	if _way < 0.0:
		strong = sin(PI * clampf((2.6 - _until) / 2.6, 0.0, 1.0))
	elif _way > 0.0:
		strong = smoothstep(0.0, 0.3, 3.6 - _until) * smoothstep(0.0, 0.8, _until)
	_p.fx.set_layer("her breath", 0.32 * strong if _way > 0.0 else 0.0, Color(0.93, 0.86, 0.84))
	var here := Kitchen.in_hole(_p.global_position, 0.0)
	var held := holding()
	if here and strong > 0.0:
		if held:
			blows = Vector3.ZERO
			for h in _p.hands:
				if h.gripping:
					h.buzz(0.5 * strong, 0.05)
		else:
			var hard := 0.6 if _p.prone else 1.0
			blows = Vector3(-_way * strong * hard * (BLOWS if _way > 0.0 else DRAWS), 0, 0)
			if _way > 0.0 and _local(_p.global_position).x < DenRoom.WEST + 0.7 and not _blown.has("you") and strong > 0.7:
				_blown.you = true
				_p.health.damage(BodyHealth.Part.THORAX, 7.0, "her breath threw you against the wall")
				_game.sfx.play("thud", _p.head(), 0.0, 1.3)
				for h in _p.hands:
					h.buzz(1.0, 0.2)
	else:
		blows = Vector3.ZERO
	_fly(strong * _way, dt)
	if here and _way < 0.0 and not held and _local(_p.global_position).x > DenRoom.EAST - 1.25:
		# Her lips close on you.
		_say("sucked", 2.5)
		_quiet()
		_p.active = false
		blows = Vector3.ZERO
		_follow(["lips"])
		return true
	return false


func _do_lips(dt: float) -> bool:
	_her.body.gape = move_toward(_her.body.gape, 0.2, dt)
	_p.fx.blackout = smoothstep(0.1, 0.8, time)
	if time < 0.9:
		return false
	_take_you()
	return true


## With a fist on something that doesn't move.
func holding() -> bool:
	for h in _p.hands:
		if h.climbing != null:
			return true
		if not h.gripping or h.item != null and not h.item.freeze:
			continue
		var at: Vector3 = _game.den.decor.to_local(h.global_position)
		var wall: Dictionary = _game.den.decor.contact(at, HOLDS, true)
		if not wall.is_empty() or absf(at.y) < HOLDS and _p.prone:
			return true
		for i: Item in _p.get_tree().get_nodes_in_group("items"):
			if i.freeze and i.holder == null and i.kind in DenThings.SOLID and i.global_position.distance_to(h.global_position) < i._size.length() / 2.0 + HOLDS * 0.5:
				return true
	return false


## Only what lies about loosely. Nothing leaves the room and nothing breaks.
func _fly(way: float, dt: float) -> void:
	for i: Item in _p.get_tree().get_nodes_in_group("items"):
		if i.freeze or i.holder != null or i.stowed or i.is_heavy() or not Kitchen.in_hole(i.global_position, 0.0):
			continue
		var at := _local(i.global_position)
		var room := at.x - DenRoom.WEST if way > 0.0 else DenRoom.EAST - 1.2 - at.x
		if way < 0.0:
			# It comes to rest before the doorway, however fast it came: nothing of yours is lost.
			i.linear_velocity.x = minf(i.linear_velocity.x, maxf(0.0, room) * 4.0)
		if room < 0.5:
			continue
		i.sleeping = false
		i.linear_velocity += Vector3(-way * 16.0, absf(way) * 9.0 * float(at.y < 1.4), sin(time * 5.0 + i.get_index()) * 6.0 * absf(way)) * dt


func _play(sound: String) -> void:
	_quiet()
	_loop = _game.sfx.play(sound, Kitchen.HOME + Vector3(DenRoom.EAST, 1.1, 0), 4.0)


func _quiet() -> void:
	if _loop != null and is_instance_valid(_loop) and _loop.playing and _way != 0.0:
		_loop.stop()
	_loop = null


# --- Waiting --------------------------------------------------------------

func _start_siege() -> void:
	_say("siege", 4.0)
	_spent = 0.0
	_until = 40.0
	_game.hint("She isn't going anywhere.\nYou have to outlast her.", 6.0)


## Hours go by with her eye in your doorway. You get hungry and thirsty as fast as they pass.
func _do_siege(dt: float) -> bool:
	_look_in()
	_push_in()
	_spent += dt
	_until -= dt
	if _until <= 0.0:
		_until = _her.rng.randf_range(30.0, 50.0)
		_say("siege on", 4.0)
	# Now and then her eye falls shut.
	_her.body.drowsy = clampf(sin(_spent * 0.07) * 2.0 - 1.0, 0.0, 1.0)
	_settle_in()
	if _spent < HOURS:
		return false
	_her.body.drowsy = 0.0
	_say("siege bye", 4.0)
	return true


## Three strips, each smoothed down with her fingertips from one side to the other.
func _start_shut() -> void:
	_face_at("chin", ASIDE)
	_her.body.watching = null
	_n.plug.laid = 0.0
	_count = 0
	_taped = 0


func _do_shut(_dt: float) -> bool:
	const EACH := 1.7
	var b := _her.body
	b.look_at_point = _hole()
	if time < 1.4:
		return false
	var at := (time - 1.4) / EACH
	var strip := mini(int(at), 2)
	var t := smoothstep(0.35, 0.95, at - strip) if at < 3.0 else 1.0
	b.probe_way = Vector3(-0.2, -0.45, 1.0)
	b.probe_palm = Vector3.LEFT
	# Her fingertips are at the end of what already sticks, just off the wall.
	var from := -DenRoom.HOLE.x - 0.4
	var to := DenRoom.HOLE.x + 0.6
	var back := smoothstep(0.0, 0.33, at - strip) if strip > 0 else 1.0  # to where the next one starts
	b.probe = null if at >= 3.0 else Kitchen.HOME + Vector3(FRONT + 0.75 + 0.8 * sin(PI * back), 0.75 + 0.95 * (strip - 1.0 + back), lerpf(lerpf(to, from, back), to, t))
	if at > _count and _count < 3:
		_count += 1
	if t > 0.0 and at < 3.0:
		if _n.plug.tape <= 0.0:
			_n.plug.stick()
		_n.plug.lay(strip + t)
		if _taped < strip + 1:
			_taped = strip + 1
			_game.sfx.play("tape", _hole(), 4.0, 0.55)
	if at < 3.0:
		return false
	if _taped < 9:
		_taped = 9
		_n.plug.lay(3.0)
		_say("tape", 4.5)
		_game.hint("Taped shut. Something with an edge would cut it.\nYour fingers can too, but it takes long.", 7.0)
	if at > 3.8:
		b.probe_way = Vector3.LEFT
		b.probe_palm = Vector3.DOWN
	return at > 4.3


var _taped := 0


# --- The sock -------------------------------------------------------------

func _start_stuff() -> void:
	_count = 0
	_face_at("chin", ASIDE)
	_her.body.watching = null
	_say("stuff", 4.5)
	_held = _ball()
	_game.add_child(_held)


## Her sock, crumpled up under her fingers.
func _ball() -> Node3D:
	var out := Node3D.new()
	var luck := RandomNumberGenerator.new()
	luck.seed = 4
	for i in 7:
		var lump := Toon.ball(1.0, Toon.mat([Smells.KNIT, Smells.KNIT.darkened(0.12), Smells.KNIT_STRIPE][i % 3], 0.02))
		lump.scale = Vector3(luck.randf_range(0.7, 1.1), luck.randf_range(0.6, 0.85), luck.randf_range(0.8, 1.2))
		lump.position = Vector3(luck.randf_range(-0.5, 0.5), luck.randf_range(-0.2, 0.5), luck.randf_range(-1.0, 1.0))
		out.add_child(lump)
	return out


func _let_go() -> void:
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null


## Three shoves, each further than the last, with her fingertips behind it.
func _do_stuff(_dt: float) -> bool:
	const SHOVES := 3.6
	var b := _her.body
	b.look_at_point = _hole()
	if time < 1.2:
		if is_instance_valid(_held):
			_held.global_position = b.fingertips_flat() + Vector3(-0.4, 0.3, 0)
		return false
	var t := (time - 2.8) / SHOVES
	var share := 0.0
	for i in 3:
		share += smoothstep(0.0, 0.16, t - i * 0.33) / 3.0
	var draw_back := 0.7 * absf(sin(PI * clampf((t + 0.17) / 0.33, 0.0, 3.0))) * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.75, 0.85, t))
	b.probe_hook = 0.1
	b.probe = Kitchen.HOME + Vector3(lerpf(FRONT + 1.7, DenRoom.EAST + 0.55, share) + draw_back * (1.0 - share), 1.3, 0.0)
	if t < 0.0:
		if is_instance_valid(_held):
			_held.global_position = b.fingertips_flat() + Vector3(-0.9, 0.1, 0)
		return false
	_let_go()
	for i in 3:
		if t >= i * 0.33 and _count <= i:
			_count = i + 1
			_game.sfx.play("stuff", _hole(), 3.0, 0.9 + 0.08 * i)
			for h in _p.hands:
				h.buzz(0.4, 0.15)
	_n.plug.stuff(maxf(_n.plug.full, minf(1.0, share)))
	var at := _local(_p.global_position)
	if at.x > DenRoom.EAST - 1.0:
		_p.global_position.x = Kitchen.HOME.x + DenRoom.EAST - 1.0
	return t > 1.0


func _start_guard() -> void:
	_n.plug.stuff(1.0)
	_spent = 0.0
	listening = false
	_until = 6.0
	_game.hint("Cover your mouth, or sit still and breathe slowly.\nGrip the loose threads and pull them out while she isn't listening.", 9.0)
	_get_up()


func _get_up() -> void:
	_her.body.probe = null
	_her.body.probe_hook = 0.0
	_her.body.plant = [null if _her.body.plant[0] == null else HANDS[0] * Kitchen.K, null]


## She walks up and down and hums, and every now and then she kneels by the wall and listens.
func _do_guard(dt: float) -> bool:
	_spent += dt
	_n.plug.cork = false
	var b := _her.body
	if b.lie > 0.0:
		b.lie = maxf(0.0, b.lie - dt / 2.4)
		if b.lie < 0.4:
			b.plant[0] = null
		return false
	if not _n.plug.has_sock() or not Kitchen.in_hole(_p.global_position, 0.4):
		# You are out, or as good as: she finds out in her own time.
		return true
	if _spent > GIVES_UP:
		_say("sock bye", 4.0)
		_n.plug.take_out()
		return true
	_until -= dt
	if listening:
		_her._walk(dt, 0.0)
		_her._face(_along(), dt)
		b.look_at_point = _hole()
		_her._crouch_goal = 1.0
		if _until <= 0.0:
			listening = false
			_until = _her.rng.randf_range(WANDERS.x, WANDERS.y)
			_say("guard", 3.5)
			_her._crouch_goal = 0.0
			_stroll()
		return false
	_her._crouch_goal = 0.0
	b.look_at_point = _hole() if _her._path.is_empty() else b.ground + Vector3(0, 30, 0) + b.gaze() * 60.0
	_her._walk(dt, 5.0 * Kitchen.K)
	if _until <= 0.0:
		if _her._path.is_empty():
			_her._path = _her.kitchen.path(b.ground, SPOT * Kitchen.K)
			if b.ground.distance_to(SPOT * Kitchen.K) < 3.0 * Kitchen.K:
				_her._path.clear()
				listening = true
				_until = _her.rng.randf_range(LISTENS.x, LISTENS.y)
				_say("listen", 3.0)
	elif _her._path.is_empty():
		_stroll()
	return false


func _stroll() -> void:
	var to := Vector3(_her.rng.randf_range(-22.0, 4.0), 0, _her.rng.randf_range(-8.0, 20.0)) * Kitchen.K
	if _her.kitchen.can_stand(to):
		_her._path = _her.kitchen.path(_her.body.ground, to)


## You tore at the sock or cut the tape. While she listens, that is a mistake.
func heard(hard: float) -> void:
	if not on or not listening or _n.plug.threads <= 0:
		if on and not steps.is_empty() and steps[0] == "guard" and hard > 0.8:
			_until = minf(_until, 2.0)  # that was loud enough to make her come and see
		return
	_say("heard", 3.0)
	_n.plug.mend(4)
	_game.sfx.play("stuff", _hole(), 3.0)
	for h in _p.hands:
		h.buzz(0.8, 0.2)
	_until = LISTENS.y
