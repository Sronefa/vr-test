class_name AtNest
extends Trick
## Evelyn at your mouse hole. Before she knows it she only stops by the wall. Then she gets
## down on the floor and does one of the things in PLANS. Each is a list of steps, as in
## SockTrick: a step has a function that is called every tick and says when it is done.
##
## Her eye and lips come right up to the hole and her finger into the room, but never
## through your eyes: see `_past_your_eyes`.

const DOWN := ["go", "knock", "kneel", "down"]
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
}
## How likely each is when she finds you, and on a visit later.
const FIRST := {"sock": 4.0, "eye": 1.5, "finger": 1.5, "breath": 1.2, "siege": 1.0, "tape": 1.0}
const LATER := {"talk": 4.0, "eye": 2.0, "finger": 1.6, "sock": 1.2, "breath": 1.4, "siege": 0.7, "tape": 0.8}

const SPOT := Vector3(-30.0, 0, 9.0)  # layout units: where she kneels down
const EYE := Vector3(DenRoom.EAST + 0.5, 1.2, 0)  # in metres of the mouse hole
const LIPS := Vector3(DenRoom.EAST + 0.42, 1.15, 0)
const KNUCKLE := Vector3(DenRoom.EAST + 1.0, 1.1, 0)
const REACH := 4.4  # metres into the room
const THICK := 0.62  # half of her finger
const AIR := 0.36  # between your eyes and her
const FEELS := 26.0  # seconds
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
var _tip := Vector3.ZERO  # of her finger, in metres of the mouse hole
var _goal := Vector3.ZERO
var _notice := 0.0  # how sure she is that this is you
var _hooked := false
var _here := false  # you were at home when she looked in
var _spent := 0.0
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
	b.poke = null
	b.poke_hook = 0.0
	b.gape = 0.0
	b.watching = null
	b.floored = false
	b.bed = 0.0
	b.reach_point = null
	b.drowsy = 0.0
	if b.rig != null:
		b.rig.unpoint()
	_her._crouch_goal = 0.0
	_p.fx.set_layer("her breath", 0.0)
	if plan != "warn" and plan != "":
		_n.done(plan)


## You got out while she was at it, and she sees you.
func _outside() -> bool:
	if Kitchen.in_hole(_p.global_position, 0.2) or plan == "warn" or not _p.active:
		return false
	if _her.body.bed > 0.0 or _her.visibility() < 0.1:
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
	var spot := SPOT * Kitchen.K
	if not _her.kitchen.can_stand(spot):
		spot = _her.kitchen.lookout(_hole())
	_her._path = _her.kitchen.path(_her.body.ground, spot)


func _do_go(dt: float) -> bool:
	_her.body.look_at_point = _hole()
	_her._walk(dt, (7.0 if plan == "warn" else 6.0) * Kitchen.K)
	if not _her._path.is_empty():
		return time > 60.0
	_her._face(_hole(), dt)
	return time > 60.0 or _her._facing(_hole()) and _her._swing_foot < 0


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
	if time > 2.2 + 1.5 * _count:
		_count += 1
		_n.guard.knock()
		if _count == 2:
			_her.cut_in("A door? You made a DOOR?", 3.0)
		if _count >= 5:
			_n.guard.fall()
			return true
	return false


func _start_kneel() -> void:
	_her._crouch_goal = 1.0


func _do_kneel(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her._face(_hole(), dt)
	_her.body.look_at_point = _hole()
	return _her.body.crouch > 0.95 or time > 6.0


func _start_down() -> void:
	if _n.plug.has_sock():
		_n.plug.take_out()
	if _n.plug.tape > 0.0:
		_n.plug.tape = 0.0
		_n.plug._show_all()
		_game.sfx.play("tape", _hole(), 4.0, 0.5)
	var b := _her.body
	b.floored = true
	b.gap_part = "eye"
	b.gap = Kitchen.HOME + EYE + Vector3(0.7, 0, 0)
	b.gap_wall = Kitchen.HOME.x + DenRoom.EAST + 0.12
	b.edge_feet = [b.feet[0], b.feet[1]]
	_game.sfx.play("cloth", _hole(), 3.0, 0.6)


func _do_down(_dt: float) -> bool:
	var t := smoothstep(0.0, 1.0, minf(1.0, time / 2.6))
	_her.body.bed = maxf(0.001, t)
	_n.plug.cork = t > 0.6
	_push_in()
	if t < 1.0:
		return false
	_game.sfx.play("thud", _hole(), -4.0, 0.7)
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
	_her.body.poke = null
	_her.body.watching = null
	if _her.body.rig != null:
		_her.body.rig.unpoint()


func _do_up(_dt: float) -> bool:
	var t := 1.0 - smoothstep(0.0, 1.0, minf(1.0, time / 2.0))
	if _her.body.floored:
		_her.body.bed = maxf(0.001, t)
		_n.plug.cork = t > 0.6
		if t > 0.0:
			return false
		_her.body.floored = false
		_her.body.bed = 0.0
	_n.plug.cork = false
	_her._crouch_goal = 0.0
	return _her.body.crouch < 0.1 or time > 7.0


# --- Looking and talking --------------------------------------------------

func _start_eye() -> void:
	_here = _n.at_home()
	_her.body.gap = Kitchen.HOME + EYE
	if not _here:
		plan = "empty"
		_follow(["nobody", "up"])
		return
	if not _n.found:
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
	if plan != "eye":
		return time > 5.0
	if time > 11.0 and _count != 99:
		_count = 99
		_say("eye bye", 4.0)
	return time > 14.5


func _start_nobody() -> void:
	_her.body.gap = Kitchen.HOME + EYE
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


# --- Her finger -----------------------------------------------------------

func _start_poke() -> void:
	_her.body.gap_part = "chest"
	_her.body.gap = Kitchen.HOME + KNUCKLE
	_her.body.watching = null
	_tip = KNUCKLE + Vector3(1.0, 0, 0)
	_say("poke", 4.0)
	_n.plug.cork = true
	_notice = 0.0


func _do_poke(dt: float) -> bool:
	_her.body.look_at_point = _hole()
	if time < 1.2:
		return false
	# Her hand finds the hole first, and only then comes in.
	_her.body.poke = Kitchen.HOME + _tip
	if time < 3.4:
		return false
	_goal = Vector3(1.6, 0.9, 0)
	_feel_to(dt, 1.5)
	return _tip.distance_to(_goal) < 0.1 or time > 8.0


func _start_feel() -> void:
	_until = 0.0
	_count = 0


## Over the floor and whatever stands there. Lying flat and still you are one more lump in it.
func _do_feel(dt: float) -> bool:
	_until -= dt
	if _until <= 0.0:
		_until = _her.rng.randf_range(1.3, 2.4)
		_goal = Vector3(_her.rng.randf_range(DenRoom.EAST - REACH, 1.8), _her.rng.randf_range(0.65, 1.3), _her.rng.randf_range(-1.7, 1.7))
		if _notice > 0.35:
			_goal = _local(_p.global_position) + Vector3(0, 0.6, 0)
		_count += 1
	_feel_to(dt, 1.9 + 1.5 * _notice)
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
	if _notice >= 1.0 and _in_reach():
		_follow(["hook", "out"])
		return true
	if time > FEELS:
		_say("nothing", 3.0)
		return true
	return false


func _in_reach() -> bool:
	return Kitchen.in_hole(_p.global_position, 0.0) and _local(_p.global_position).x > DenRoom.EAST - REACH - 0.3


## Toward where she wants it, but around your eyes.
func _feel_to(dt: float, speed: float) -> void:
	var step := (_goal - _tip).limit_length(speed * dt)
	_tip = _past_your_eyes(_tip + step)
	_tip.y = clampf(_tip.y, THICK + 0.02, DenRoom.TALL - THICK - 0.05)
	_tip.z = clampf(_tip.z, -DenRoom.SIDE + THICK, DenRoom.SIDE - THICK)
	_her.body.poke = Kitchen.HOME + _tip


func _past_your_eyes(tip: Vector3) -> Vector3:
	var eyes := _local(_p.head())
	for i in 3:
		var on_it := Geometry3D.get_closest_point_to_segment(eyes, KNUCKLE, tip - Vector3(THICK * 0.6, 0, 0))
		var off := on_it - eyes
		var need := THICK + AIR + 0.1 - off.length()
		if need <= 0.0:
			break
		var way := off * Vector3(0, 1, 1)
		if way.length() < 0.05:
			way = Vector3(0, 0.3, 1.0 if eyes.z < 0.0 else -1.0)
		var share := clampf(on_it.distance_to(KNUCKLE) / maxf(0.5, tip.distance_to(KNUCKLE)), 0.3, 1.0)
		tip += way.normalized() * need / share
		if off.length() < THICK and off.x > -THICK:
			tip.x = maxf(tip.x, eyes.x + THICK + AIR + 0.1)
	return tip


## Metres between her finger and your body.
func _gap_to_you() -> float:
	if not Kitchen.in_hole(_p.global_position, 0.0):
		return INF
	var feet := _local(_p.global_position) + Vector3(0, 0.2, 0)
	var top := _local(_p.head()) - Vector3(0, 0.15, 0)
	if _p.prone:
		feet -= _p.prone_dir * 0.9
	var near := Geometry3D.get_closest_points_between_segments(feet, top, KNUCKLE, _tip)
	return near[0].distance_to(near[1]) - THICK - 0.22


## It curls around you from behind, and out you go.
func _start_hook() -> void:
	_say("hooked", 3.0)
	_p.active = false
	_hooked = true
	_p.velocity = Vector3.ZERO
	for h in _p.hands:
		h.let_go()
		h.drop(Vector3.ZERO)
	_game.sfx.play("cloth", _p.head(), 2.0, 0.8)


func _do_hook(dt: float) -> bool:
	var you := _local(_p.global_position)
	var side := -1.0 if you.z > 0.0 else 1.0
	_goal = Vector3(maxf(you.x - 0.4, DenRoom.EAST - REACH - 0.8), 0.72, you.z + side * 0.95)
	_feel_to(dt, 3.0)
	_her.body.poke_hook = minf(0.5, time * 0.5)
	return time > 1.3


func _start_out() -> void:
	_drag = _p.global_position
	_until = _tip.x - _local(_drag).x
	_game.sfx.play("scrape", _p.head(), -2.0, 0.8)


func _do_out(_dt: float) -> bool:
	var t := smoothstep(0.0, 1.0, minf(1.0, time / 2.0))
	var to := Kitchen.HOME + Vector3(DenRoom.EAST - 0.9, 0, 0)
	_p.global_position = _drag.lerp(Vector3(to.x, _drag.y, to.z), t)
	_tip = _past_your_eyes(Vector3(_local(_p.global_position).x + _until, _tip.y, lerpf(_tip.z, 0.7 * signf(_tip.z), t)))
	_her.body.poke = Kitchen.HOME + _tip
	_p.fx.blackout = smoothstep(1.3, 2.0, time)
	if time < 2.1:
		return false
	_take_you()
	return true


## From the hole into her hand, in the dark.
func _take_you() -> void:
	_p.fx.blackout = 0.0
	_n.taken()
	_her._caught()


func _start_pull() -> void:
	_goal = KNUCKLE + Vector3(0.6, 0, 0)


func _do_pull(dt: float) -> bool:
	_feel_to(dt, 3.0)
	if _tip.x > DenRoom.EAST + 0.4 or time > 4.0:
		_her.body.poke = null
		if _her.body.rig != null:
			_her.body.rig.unpoint()
		return true
	return false


# --- Her breath -----------------------------------------------------------

func _start_breathe() -> void:
	_her.body.gap_part = "mouth"
	_her.body.gap = Kitchen.HOME + LIPS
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
	if _spent < HOURS:
		return false
	_her.body.drowsy = 0.0
	_say("siege bye", 4.0)
	return true


func _start_shut() -> void:
	_her.body.gap = Kitchen.HOME + EYE + Vector3(3.5, 0, 0)
	_count = 0


func _do_shut(_dt: float) -> bool:
	if time > 1.4 + 0.7 * _count and _count < 3:
		_count += 1
		_game.sfx.play("tape", _hole(), 4.0, 0.55)
	if time < 3.6:
		return false
	if _n.plug.tape <= 0.0:
		_n.plug.stick()
		_say("tape", 4.5)
		_game.hint("Taped shut. Something with an edge would cut it.\nYour fingers can too, but it takes long.", 7.0)
	return time > 6.0


# --- The sock -------------------------------------------------------------

func _start_stuff() -> void:
	_her.body.gap = Kitchen.HOME + EYE + Vector3(4.0, 0, 0)
	_her.body.gap_part = "chest"
	_her.body.watching = null
	_say("stuff", 4.5)


func _do_stuff(_dt: float) -> bool:
	if time < 2.0:
		return false
	var before := _n.plug.full
	var t := (time - 2.0) / 3.4
	# Three shoves, each further than the last.
	var share := 0.0
	for i in 3:
		share += smoothstep(0.0, 0.16, t - i * 0.33) / 3.0
	for i in 3:
		if time - 2.0 >= i * 0.33 * 3.4 and _count <= i:
			_count = i + 1
			_game.sfx.play("stuff", _hole(), 3.0, 0.9 + 0.08 * i)
			for h in _p.hands:
				h.buzz(0.4, 0.15)
	_n.plug.stuff(maxf(before, minf(1.0, share)))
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
	_her.body.poke = null


## She walks up and down and hums, and every now and then she kneels by the wall and listens.
func _do_guard(dt: float) -> bool:
	_spent += dt
	_n.plug.cork = false
	var b := _her.body
	if b.floored:
		b.bed = maxf(0.001, b.bed - dt / 2.0)
		if b.bed <= 0.002:
			b.floored = false
			b.bed = 0.0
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
		_her._face(_hole(), dt)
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
