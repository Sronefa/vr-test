class_name Friend
extends Node3D
## The friend, 94 m tall from where the player stands. She walks foot by foot,
## and every landing can crush. When hostile she looks, listens, hunts, stomps
## and grabs.

signal posed  # she is where she is going to be drawn
signal captured
signal found_helpless  # she stands over someone who can't get up any more
signal stepped(pos: Vector3, weight: float)
signal dropped_crumb(pos: Vector3)
signal laid_bait(kind: String, pos: Vector3)

enum Mode { CLUELESS, HUNTER, UNPREDICTABLE }
enum State { ROUTINE, INVESTIGATE, PEEK, HUNT, STOMP, REACH, PINNING, STUNNED, GRAB, IDLE, NOTICED, PRETEND, MEAL, CLEAN, LEAVING, AWAY, SNACK, VACUUM, LAUNDRY, BED, SOFA, HOME, FELL, TRICK, KICK, TOES }

static var K: float:
	get: return Kitchen.K
const VIEW_ANGLE := 0.82  # radians either side of where she looks
static var VIEW_RANGE: float:
	get: return 80.0 * K
static var STOMP_RANGE: float:
	get: return 8.0 * K
const WALK_FORCE := 220.0
const STOMP_FORCE := 300.0
static var SEAT: Vector3:
	get: return Vector3(18, 0, 20) * K
## Where her feet rest when she sits.
static var UNDER_TABLE: Vector3:
	get: return Vector3(18, 0, 11.5) * K
## Beside the chair.
static var STAND: Vector3:
	get: return Vector3(30, 0, 22) * K
## Beside the table.
static var KNEEL: Vector3:
	get: return Vector3(30, 0, 12) * K
## Just inside the front door.
static var DOOR: Vector3:
	get: return Vector3(27.5, 0, 84) * K
## On the stairs, outside the front door.
static var OUTSIDE: Vector3:
	get: return Vector3(27.5, 0, 103) * K
## Beside the table in the hallway, where the bowl for her keys is.
static var AT_BOWL: Vector3:
	get: return Vector3(26, 0, 70) * K
static var FRIDGE: Vector3:
	get: return Vector3(28, 0, -9) * K
const SNACK_TIME := 45.0
const DIRT_PER_STEP := 0.000065  # about 1500 steps a day
const DIRT_PER_NIGHT := 0.05
const WASH_CHANCE := 0.35
const LOW := 6.0  # units: she kneels for anything below this
const REACH_FOR_IT := 16.0  # units from her shoulder when she kneels
const TEASE := 9.0  # seconds she waits for you to come nearer
const SPENT := 9.0  # stamina: from here on you can't get away from her hand
const TOE_FORCE := 14.0
const TOUCH := 0.2  # her hand counts as touching you from here, a third of a centimetre
const MEAL_TIME := 80.0
const MESSY := 6  # crumbs on the floor that make her clean
const NOTICE_TIME := 3.2  # she goes still and only her head turns
const NOTICE_AGAIN := 25.0  # lost sight for this long before it happens again
const BY_PLAN := 0.5  # share of her tricks that belong to a plan
const SCHEME_REST := Vector2(35.0, 80.0)  # seconds of chores between two tricks
const TURN_CHANCE := 0.15  # on every walk
const BUSY := [State.STOMP, State.REACH, State.PINNING, State.GRAB, State.MEAL, State.CLEAN, State.LEAVING,
	State.AWAY, State.BED, State.SOFA, State.IDLE, State.FELL, State.NOTICED, State.STUNNED, State.KICK, State.TOES]  # no time for a trick

var mode := Mode.HUNTER
var hostile := true
var state := State.ROUTINE
var suspicion := Suspicion.new()
var wits := Wits.new()  # what she has learned about you
var past := Past.new()  # and what there has been between you
var tricks := Tricks.all() + Schemes.all()  # add yours, see trick.gd
var moods := Moods.new()  # how she feels about you
var lessons := Lessons.new()  # which of her tricks work, and which of yours
var theories := Theories.new()  # where she thinks you live
var plan := Plan.new()  # and what she is going to do about it
var life := HerLife.new()  # her habits
var flour := Flour.new()
var nest_known := false  # set by Game
var phone_hums := false  # it plays her humming, and she is somewhere else
var weak_for := 0.0  # seconds since she saw you bleed or limp, counted down
var weak_at := Vector3.ZERO
var _flick := 6.0  # seconds until her eyes go to the place she suspects
var _flick_to := Vector3.INF
var quiet_with_you := 0.0  # how often she doesn't bother to talk to you any more
var _by_hand := false  # you can't run any more, so she picks you up from the open floor
var _thing_at := Vector3.INF  # where something made a noise by itself, perhaps
var misses := 0.0  # metres in front of you where her foot comes down, for the ActionList
var _feint := false
var _re_aim := 0.0
var _aim := Vector3.ZERO  # where you were when her foot was about to come down
var _kick_way := Vector3.ZERO
var _kick_far := 0.0  # metres
var _hit_you := false
var _pushes := 0.0  # metres per second that her foot still does behind you
var _stooped := false
var _tried_back := false
var startle := Startle.new()  # when she sees you with your eyes closed
var sweep := Sweep.new()  # when a room keeps making noise
var trick: Trick  # the one she is in, or null
var ears := Ears.new()  # what she hears of you, and what it tells her
var hunch := Hunch.new()  # and where she thinks you could be
var listening := false  # she has stopped to do just that
var _way := Vector3.FORWARD  # where the last noise came from
var _only_way := false  # and she knows no more about it
var pin: PinState
var body := FriendBody.new()
var kitchen: Kitchen
var player: Player
var sfx: Sfx
var rng := RandomNumberGenerator.new()
var enabled := false
var sees_player := 0.0
var captured_count := 0
## What makes her different in every run. Rolled at the start, kept until the end.
const PLAIN := {patience = 1.0, hearing = 1.0, sight = 1.0, pretend = 0.35, sneak = 0.4, cunning = 0.0}
var traits := PLAIN:
	set(value):
		traits = value
		pretend_chance = value.pretend
		sneak_chance = value.sneak
		if value.cunning == 0.0:
			life = HerLife.new()  # and her day is the usual one
## Chance that she acts as if she had not seen you, and comes for you later.
var pretend_chance := 0.35

var _time := 0.0  # time spent in the current state
var _mood_timer := 0.0
var _scheme_in := 40.0
var _way_on := PackedVector3Array()  # where she was going before she stopped
var _turn_at := -1.0  # units left of a walk when she looks behind her, or -1
var _path := PackedVector3Array()
var _repath := 0.0
var _spot := 0
var _wait := 0.0
const ANKLE_BACK := 1.1  # from the middle of a foot, where it is placed, to the ankle
const TOES_OUT := 0.1  # radians a foot turns outward
const HEEL_DOWN := 0.86  # share of a step after which the heel is on the floor
var _swing_foot := -1
var _swing_t := 0.0
var _swing_len := 0.55
var _pace := 1.0  # below 1 while she waits for a foot in a corner
var only_stares := false  # the scene from the action menu: she doesn't let you go instead
var _closer := 0.0  # she kneels this many units nearer after her hand fell short
var _reach_on := -1.0  # for a step in a walk: seconds from the landing until she stands over the foot
var _both_down := 0.0  # seconds since the last foot landed
var _swing_from := Vector3.ZERO
var _swing_to := Vector3.ZERO
var _last_foot := 1
var _speed := 0.0
var _stomp_foot := 0
var _stomp_from := Vector3.ZERO
var _stomp_target := Vector3.ZERO
var _hand := Vector3.ZERO
var _crouch_goal := 0.0
var _crouch_speed := 0.0
var _lean_goal := Vector2.ZERO  # bend and squat, see FriendBody
var _lean_speed := Vector2.ZERO
var _lunge_goal := 0.0
var _stand_for := Vector3.INF
var _stand_at := Vector3.ZERO
var _out_of_reach := 0.0  # seconds she has stood before you with too short an arm
var _sit_speed := 0.0
var _turn_speed := 0.0
var _turned := 0  # the last frame in which she did
var _grace := 0.0
var _since_hunt := INF
var _pretend_time := 0.0
var _sidelong := 0.0  # when she peeks at you while she pretends
var _patience := 0.0  # seconds of searching left, different every time
const MOST_BLOOD := 0.65
var soles: Array = [[], []]  # blood on each: across, along, how wide and how much, in layout units
var alertness := 1.0  # grows by the day
## False until she gets a close look: before that, the player is just an insect.
var knows := false
var _just_recognised := false
var hungry := false
var sleepy := false  # bedtime: she goes to her room
var come_back_to_bed := false  # something woke her, and she will lie down again
signal took_laundry
signal arrived(spot: int)  # at one of Kitchen.SPOTS
signal came_home
signal found_home  # she has seen, or read in the flour, where you live
var accidents: Accidents
var underfoot: Underfoot  # you, under her foot while no scene is running
var washing := false  # laundry day: she is about to fetch the basket
var dusty := false  # time to vacuum
var _lane := 0
var _nozzle: Node3D
var film := false  # there is something on television
var errand := false  # she has to go out for a moment
var _back_in := -1.0  # seconds until she comes home, or -1
var peckish := false  # she comes down for a midnight snack
var away := false
var sneak_chance := 0.4  # to fake giving up, then come back on tiptoe
var quiet_feet := false  # half asleep or on tiptoe
var _sneak_in := -1.0  # seconds until she creeps back, or -1
var _lost_at := Vector3.ZERO
var _fell_at := Vector3.ZERO  # where she heard something come down
var _fell_wait := 0.0
var crumbs: Array = []
var _meal := 0.0  # seconds since she sat down, negative while walking there
var _bite := 0.0
var _knife := 0.0  # seconds until her fork scrapes over the plate again
var _chews := 0.0  # and until she chews on what she has just bitten off
var _fidget := 0.0
var _glance := 0.0
var _bug_stomps := 0
var _seat_aim := Vector3.ZERO  # where those go
var _foot_t := -1.0  # progress of a seated foot move, -1 when both rest
var _foot_hard := false
var _seat_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _sweep := 0
var _shadows: Array[MeshInstance3D] = []
var dirt := 0.0:  # on her soles: 0 clean, 1 filthy
	set(value):
		dirt = clampf(value, 0.0, 1.0)
		body.soil(dirt)
var _foot_bodies: Array[StaticBody3D] = []
var whispers := Vector3.INF  # where her voice comes from while she whispers in your ear
var _bubble := Speech.new()
var voice := Voice.new()
var _bubble_time := 0.0
var _said := 0.0  # seconds her voice takes for it, or 0
var _shown := 0.0  # seconds you have had for the line she is on
var _silent := 99.0  # and since her last word
var _waits: Array = []  # the lines that come after it: words and seconds


func setup(k: Kitchen, p: Player, s: Sfx) -> void:
	kitchen = k
	k.her = self
	Talk.her = self
	player = p
	sfx = s
	add_child(body)
	var blob := GradientTexture2D.new()
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	blob.gradient = Gradient.new()
	blob.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	blob.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	for i in 2:
		var plane := PlaneMesh.new()
		plane.size = Vector2(3.4, 7.2) * K
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = blob
		var m := Toon.mesh(plane, mat)
		add_child(m)
		_shadows.append(m)
		var foot := StaticBody3D.new()
		foot.collision_layer = Layers.FOOT
		foot.collision_mask = 0
		var shape := CollisionShape3D.new()
		if body.foot_skin[i].is_empty():
			var b := BoxShape3D.new()
			b.size = Vector3(Footprint.HALF.x * 2.0, 2.0, Footprint.HALF.y * 2.0)
			shape.shape = b
			shape.position.y = 1.0
		else:
			var skin := body.foot_skin[i].duplicate()
			for n in skin.size():
				skin[n] *= K
			var solid := ConcavePolygonShape3D.new()
			solid.backface_collision = true
			solid.set_faces(skin)
			shape.shape = solid
		foot.add_child(shape)
		add_child(foot)
		_foot_bodies.append(foot)
	add_child(flour)
	flour.top_level = true
	add_child(_bubble)
	voice.sfx = s
	voice.her = self
	add_child(voice)


func reset(new_mode: Mode) -> void:
	only_stares = false
	hush()
	mode = new_mode
	hostile = mode == Mode.HUNTER or (mode == Mode.UNPREDICTABLE and rng.randf() < 0.5)
	_mood_timer = rng.randf_range(90.0, 150.0)
	suspicion = Suspicion.new()
	ears = Ears.new()
	hunch.stop()
	_only_way = false
	phone_hums = false
	weak_for = 0.0
	pin = null
	if underfoot != null:
		underfoot.stop()
	_grace = 0.0
	_since_hunt = INF
	_patience = 0.0
	alertness = 1.0
	soles = [[], []]
	knows = false
	hungry = false
	sleepy = false
	come_back_to_bed = false
	peckish = false
	dusty = false
	washing = false
	film = false
	errand = false
	_back_in = -1.0
	_sneak_in = -1.0
	_scheme_in = rng.randf_range(SCHEME_REST.x, SCHEME_REST.y)
	_appear(FRIDGE)
	crumbs.clear()
	body.sit = 0.0
	body.reach_point = null
	body.grasp = null
	body.lounge = 0.0
	body.crouch = 0.0
	_crouch_goal = 0.0
	_place_at(Kitchen.SPOTS[0].pos * K, 0.0)
	_spot = 0
	_wait = 6.0
	_swing_foot = -1
	body.step.fill(-1.0)
	_path.clear()
	_set_state(State.ROUTINE)
	enabled = true


func roll_traits() -> void:
	# She has one favourite trick, and uses it far more than the other.
	var favourite := rng.randi() % 3
	traits = {
		patience = rng.randf_range(0.6, 1.6), hearing = rng.randf_range(0.8, 1.25), sight = rng.randf_range(0.85, 1.2),
		pretend = 0.7 if favourite == 0 else 0.2, sneak = 0.75 if favourite == 1 else 0.25,
		cunning = rng.randf_range(0.7, 1.4), favourite = tricks[rng.randi() % tricks.size()].id,
	}
	life.roll(rng)


## A new run: nothing of the last one is left in her head.
func forget() -> void:
	wits = Wits.new()
	past = Past.new()
	moods = Moods.new()
	lessons = Lessons.new()
	theories = Theories.new()
	plan = Plan.new()
	life = HerLife.new()
	nest_known = false
	quiet_with_you = 0.0
	_thing_at = Vector3.INF
	flour.sweep_up()


func mind_to_dict() -> Dictionary:
	return {moods = moods.to_dict(), lessons = lessons.to_dict(), theories = theories.to_dict(), plan = plan.to_dict(), life = life.to_dict(), flour = flour.to_dict()}


func mind_from_dict(d: Dictionary) -> void:
	for what: String in d:
		get(what).from_dict(d[what])


## Without it she does the plain things only, for tests.
func clever() -> bool:
	return float(traits.get("cunning", 1.0)) > 0.0


func trick_of(id: String) -> Trick:
	for t in tricks:
		if t.id == id:
			return t
	return null


## You have got out where she had made it easy for you, and she has waited for it, far enough
## away. She goes after you to see where you live.
func comes_after(you: Vector3, from: Vector3) -> void:
	var at := you * Vector3(1, 0, 1)
	for p in kitchen.path(from, Captivity.EXIT * K):
		at = p
		if p.distance_to(you * Vector3(1, 0, 1)) > 28.0 * K:
			break
	var to := you - at
	_place_at(at, atan2(-to.x, -to.z))
	suspicion.last_known = you
	perform(trick_of("follow"))


## The night has gone by, and she was not in bed all of it.
func night() -> void:
	moods.slept()
	theories.sleep()
	life.new_day()
	if hostile and clever():
		plan.night(self)


## Put her somewhere at once, for scenes such as the dollhouse.
func stage(pos: Vector3, look: Vector3, crouch: float) -> void:
	enabled = false
	pin = null
	var d := look - pos
	away = false
	_place_at(pos, atan2(-d.x, -d.z))
	body.crouch = crouch
	_crouch_goal = crouch
	_crouch_speed = 0.0
	body.look_at_point = look
	body.reach_point = null
	body.grasp = null
	body.rest_on = [null, null]
	body.fist_at = [null, null]
	body.fist_open = [0.0, 0.0]
	body.lounge = 0.0
	lean(Vector2.ZERO, 0.0, true)
	body.angry = 0.0
	body.sit = 0.0
	_appear(pos)
	_set_state(State.IDLE)


## Down on her knees and up again: she gathers speed, and slows down before the floor.
func _kneel(dt: float) -> void:
	const FASTEST := 0.5
	var left := _crouch_goal - body.crouch
	if _crouch_goal > 0.99 or body.crouch > 0.99:
		body.by_knees = true
	elif left != 0.0 and _crouch_goal > 0.0 or body.crouch == 0.0:
		body.by_knees = false  # she only bends for this
	_crouch_speed = move_toward(_crouch_speed, clampf(left * 2.6, -FASTEST, FASTEST), dt * 1.3)
	body.crouch = clampf(body.crouch + _crouch_speed * dt, 0.0, 1.0)
	if absf(left) < 0.004:
		body.crouch = _crouch_goal
		_crouch_speed = 0.0


## Bows her over a table or a shelf: bend and squat, see FriendBody.
func lean(to: Vector2, lunge := 0.0, at_once := false) -> void:
	_lean_goal = to
	_lunge_goal = lunge
	if at_once:
		_lean_speed = Vector2.ZERO
		body.bend = to.x
		body.squat = to.y


func _bow(dt: float) -> void:
	var now := Vector2(body.bend, body.squat / 7.0)
	var left := _lean_goal / Vector2(1.0, 7.0) - now
	for i in 2:
		_lean_speed[i] = move_toward(_lean_speed[i], clampf(left[i] * 4.0, -1.1, 1.1), dt * 3.5)
	now += _lean_speed * dt
	body.bend = clampf(now.x, 0.0, 1.0)
	body.squat = clampf(now.y, 0.0, 1.0) * 7.0


## Your blood sticks to her sole, thinly, and wears off as she walks.
func bloody(i: int, at: Vector3, amount: float) -> void:
	var frame := body.sole_frame(i)
	var p := frame * at / K
	var spots: Array = soles[i]
	for n in spots.size():
		var s: Vector4 = spots[n]
		if Vector2(s.x, s.y).distance_to(Vector2(p.x, p.z)) < s.z:
			spots[n] = Vector4(s.x, s.y, minf(0.75, s.z + amount * 0.15), minf(MOST_BLOOD, s.w + amount))
			return
	if spots.size() >= 4:
		spots.pop_front()
	spots.append(Vector4(p.x, p.z, 0.3 + 0.3 * amount, minf(MOST_BLOOD, amount + 0.15)))


## Every step leaves some of it on the floor.
func _wear_off(i: int) -> void:
	var spots: Array = soles[i]
	for n in range(spots.size() - 1, -1, -1):
		spots[n].w *= 0.97
		if spots[n].w < 0.04:
			spots.remove_at(n)


## Up from a crouch, at her own pace.
func rise() -> void:
	_crouch_goal = 0.0


## Her next line. If you have not had time to read the last one, it waits for that.
func say(text: String, time := 3.0) -> void:
	if quiet_with_you > 0.0 and randf() < quiet_with_you:
		return
	text = Talk.instead(text)
	if text == "":
		return  # she only looks at you
	if not _waits.is_empty() or _bubble_time > 0.0 and _shown < _reading():
		_waits.append([text, time])
		if _waits.size() > 2:
			_waits.pop_front()  # too long ago to still make sense
		return
	_begin(text, time)


## This one she says, however little she talks to you by now.
func speaks_up(text: String) -> void:
	var was := quiet_with_you
	quiet_with_you = 0.0
	say(text, 4.0)
	quiet_with_you = was


## Something she can't hold back: a shout, a sneeze, an order in a game.
func cut_in(text: String, time := 3.0) -> void:
	text = Talk.instead(text)
	if text == "":
		return
	_waits.clear()
	_begin(text, time)


func _begin(text: String, time: float) -> void:
	_bubble.write(text, _bubble_time <= 0.0)
	_said = voice.tell(text, Talk.moment)
	time = maxf(time, _reading())
	_bubble_time = time
	_shown = 0.0
	_silent = 0.0
	body.living.say(text, time, _said > 0.0)


func talking() -> bool:
	return _bubble_time > 0.0 or not _waits.is_empty()


## Nothing to say, and nothing said just now. Remarks in passing are only for such moments.
func quiet(pause := 1.5) -> bool:
	return not talking() and _silent >= pause


func hush() -> void:
	_bubble_time = 0.0
	_said = 0.0
	voice.quiet()
	body.living.hush()
	_waits.clear()


## Seconds it takes to read the line she is on.
func _reading() -> float:
	return maxf(_said, minf(8.0, 0.9 + _bubble.text.length() * 0.05))


func _speak(dt: float) -> void:
	_silent = 0.0 if _bubble_time > 0.0 else _silent + dt
	_bubble_time -= dt
	_shown += dt
	if not _waits.is_empty() and (_bubble_time <= 0.0 or _shown >= _reading()):
		var next: Array = _waits.pop_front()
		_begin(next[0], next[1])


## A noise of yours, see Ears. She learns no more from it than Ears says.
func hear(what: String, pos: Vector3, loudness := 0.5) -> void:
	if enabled and state == State.BED:
		kitchen.bedroom.bed.hear(pos, loudness)
		return
	if away or not enabled or not hostile or state in [State.PINNING, State.GRAB, State.VACUUM]:
		return
	if what == "long fall":
		return  # hear_fall() is called for it as well
	var here := Kitchen._between_walls(body.ground)
	var there := Kitchen._between_walls(pos)
	var drowned := kitchen.living.lounge.drowns(body.ground)
	var told := ears.hear(what, _ear_to(pos) / moods.ears(), here == there, _next_door(here, there), careful(), drowned)
	if told == Ears.WAY:
		_heard_over_there(pos, Ears.REACH[Ears.MEDIUM] * (Ears.CAREFUL if careful() else 1.0))
	elif told == Ears.SPOT:
		_only_way = false
		var level: int = Ears.KINDS.get(what, Ears.MEDIUM)
		if not sees_you():
			hunch.at(self, pos)
			_thing_at = pos if what in Ears.THINGS and not suspicion.level == Suspicion.Level.HUNTING else Vector3.INF
			if _thing_at != Vector3.INF and knows and clever() and lessons.decoys > 0:
				pos = _sent_from(pos)
		match level:
			Ears.STEP: suspicion.know(pos, suspicion.value + 7.0)
			Ears.QUIET: suspicion.know(pos, suspicion.value + 32.0)
			Ears.MEDIUM: suspicion.know(pos, Suspicion.SEARCH_AT + 15.0)
			_: suspicion.know(pos, Suspicion.HUNT_AT - 10.0)
		if suspicion.hold < 3.0:
			suspicion.hold = 3.0
		if level > Ears.STEP and suspicion.level < Suspicion.Level.HUNTING:
			wits.heard(pos)
			theories.clue(kitchen, "noise", pos)
			if trick == sweep:
				sweep.heard(self, pos)
			elif wits.fed_up(pos):
				suspicion.value = maxf(suspicion.value, Suspicion.SEARCH_AT + 5.0)
		wits.note(pos, 0.12 * loudness)


## You have fooled her like that before. This time she goes where you could have done it from.
func _sent_from(pos: Vector3) -> Vector3:
	const RAN := 7.0  # seconds you may have had
	hunch.at(self, pos, RAN)
	hunch.looked(pos)
	_thing_at = Vector3.INF
	var next := hunch.best(self)
	return next if next != Vector3.INF else pos


## She has come to a noise, and there is nobody. It was only a thing.
func _fooled() -> void:
	if _thing_at == Vector3.INF or suspicion.last_known.distance_to(_thing_at) > 9.0 * K:
		return
	_thing_at = Vector3.INF
	lessons.decoys += 1
	if knows and clever():
		moods.annoy(0.08)
		say(["You threw that. Clever.", "Oh, I see. You wanted me over HERE.", "That's one trick. I know it now."][rng.randi() % 3], 3.0)


## The first noise from far away. She stops, turns her head that way and listens, for as long
## as she likes. If nothing follows she goes and looks where she would hide over there.
func _heard_over_there(pos: Vector3, reach: float) -> void:
	var way := _flat(pos).normalized()
	if ears.starts():
		_way = way.rotated(Vector3.UP, rng.randf_range(-0.2, 0.2))
		if not sees_you():
			hunch.toward(self, _way, reach)
	if suspicion.level >= Suspicion.Level.SEARCHING:
		if ears.starts() and state in [State.INVESTIGATE, State.PEEK]:
			var next := hunch.best(self)
			if next != Vector3.INF:
				suspicion.last_known = next
				_set_state(State.INVESTIGATE)
		return
	suspicion.know(body.ground + _way * reach * 0.5 + Vector3(0, 0.5, 0), Suspicion.CURIOUS_AT + 20.0)
	if ears.starts():
		suspicion.hold = rng.randf_range(6.0, 16.0)
	_only_way = true


## She touches you, or you her: no ears needed.
func feel(pos: Vector3) -> void:
	if away or not enabled or not hostile or in_bed() or state in [State.PINNING, State.GRAB]:
		return
	if not sees_you():
		hunch.at(self, pos)
	suspicion.know(pos, Suspicion.HUNT_AT - 10.0)
	suspicion.hold = maxf(suspicion.hold, 3.0)


## From whichever part of her is closest to it.
func _ear_to(pos: Vector3) -> float:
	var least := _flat(pos).length()
	for p: Vector3 in [body.feet[0], body.feet[1], body.eye()]:
		least = minf(least, Vector2(pos.x - p.x, pos.z - p.z).length())
	return least


## Whether one door leads from one to the other.
static func _next_door(a: int, b: int) -> bool:
	const DOORS := [[Kitchen.KITCHEN, -1], [Kitchen.KITCHEN, Kitchen.BEDROOM], [Kitchen.KITCHEN, Kitchen.HALL], [Kitchen.HALL, Kitchen.LIVING]]
	return DOORS.any(func(d: Array) -> bool: return a in d and b in d and a != b)


## Resting, or on her guard: then she hears twice as far.
func careful() -> bool:
	return body.sit > 0.5 or listening or lurking() or trick == sweep or moods.silent() or suspicion.level >= Suspicion.Level.CURIOUS


## Right now, or so short a while ago that she still knows where you are.
func sees_you() -> bool:
	return sees_player > 0.0 or suspicion.level == Suspicion.Level.HUNTING and suspicion.unseen < 0.2


## Something fell from high up. She drops what she is doing and comes to look.
func hear_fall(pos: Vector3) -> void:
	if away or not enabled or player.health.dead or state in [State.PINNING, State.GRAB, State.VACUUM, State.LEAVING] \
			or trick != null and trick.blind():
		return
	if state == State.BED:
		kitchen.bedroom.bed.hear(pos, 2.0)
		return
	_fell_at = pos
	if not hostile:
		if state == State.ROUTINE:
			say("Hm? Did something fall?")
			_path = kitchen.path(body.ground, kitchen.lookout(pos))
		return
	ears.note("fall")
	if not sees_you():
		hunch.at(self, pos)
	if state in [State.STOMP, State.REACH]:
		return  # _hunt() takes it from there
	suspicion.last_known = pos
	_go_and_look()


func _go_and_look() -> void:
	cut_in(["What was THAT?", "Something fell...", "Oh? That sounded like it hurt."][rng.randi() % 3] if not knows else ["Did you FALL? Oh, you poor thing~", "That was you, wasn't it?", "I heard that~"][rng.randi() % 3], 3.5)
	var seated := body.sit > 0.1
	_path.clear()
	_set_state(State.FELL)
	_fell_wait = 0.0
	if seated:
		_path = PackedVector3Array([Sofa.STAND * K if Kitchen.room_of(body.ground) == Kitchen.LIVING else STAND])


## Straight to the noise. Whoever still lies there is hers.
func _look_at_fall(dt: float) -> void:
	const PAUSE := 1.4
	if player.floored > 0.0:
		_fell_at = player.global_position
	body.look_at_point = _fell_at + Vector3(0, 0.5, 0)
	if _time < PAUSE:
		_walk(dt, 0.0)
		return
	var near := _flat(_fell_at).length() < 13.0 * K and Kitchen._between_walls(body.ground) == Kitchen._between_walls(_fell_at)
	if not near or _fell_wait == 0.0:
		_repath -= dt
		if _repath <= 0.0 and body.sit < 0.1 and _flat(_fell_at).length() > 7.5 * K:
			_repath = 1.0
			_path = kitchen.path(body.ground, kitchen.lookout(_fell_at))
		_walk(dt, 8.0 * K)
		if not near or not _path.is_empty() and _flat(_fell_at).length() > 7.5 * K:
			if _time > 60.0:
				_set_state(State.ROUTINE)
			return
		_path.clear()
	_fell_wait += dt
	_walk(dt, 0.0)
	_face(_fell_at, dt)
	if not _facing(_fell_at) or _swing_foot >= 0 or _fell_wait < 0.8:
		return
	if player.floored > 0.0 and not Kitchen.in_hole(player.global_position):
		found_helpless.emit()
	elif _fell_wait > 3.0:
		# You crawled off in time.
		suspicion.last_known = _fell_at
		suspicion.persistent = true
		suspicion.value = Suspicion.SEARCH_AT + 15.0
		suspicion.level = Suspicion.Level.SEARCHING
		say("It was right here. It can't have gone far.")
		_set_state(State.INVESTIGATE)


## How exposed the player is to her eyes right now, 0 to 1.
func visibility() -> float:
	if away or in_bed():
		return 0.0
	var eye := body.eye()
	var gaze := body.gaze()
	var space := get_world_3d().direct_space_state
	var points := player.body_points()
	var seen := 0.0
	for part: int in [0, 1, 5]:
		var p: Vector3 = points[part][1]
		var d := p - eye
		if d.length() > VIEW_RANGE or gaze.angle_to(d) > VIEW_ANGLE:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, p, Layers.WORLD)
		if space.intersect_ray(ray).is_empty():
			seen += 1.0 / 3.0
	if seen <= 0.0:
		return 0.0
	var near := 1.0 - eye.distance_to(player.head()) / (VIEW_RANGE * 1.2)
	if Kitchen.in_hole(player.global_position):
		# It's dark in there. She has to come close to make you out.
		near *= smoothstep(16.0 * K, 7.0 * K, eye.distance_to(player.head()))
	var stance := player.shows()
	return minf(1.0, seen * near * stance * lerpf(0.4, 1.0, player.motion()) * player.marks.bright() * player.gadgets.bright() * player.lit)


## How much the player should fear her right now, 0 to 1.
func dread() -> float:
	if not enabled:
		return 0.0
	if in_bed():
		var bed := kitchen.bedroom.bed
		return 0.7 if bed.warning >= 0.0 or bed.turning >= 0.0 else clampf(bed.stir, 0.0, 1.0) * 0.6
	if not hostile:
		return 0.0
	match state:
		State.NOTICED: return 1.0
		State.HUNT, State.STOMP, State.REACH, State.PINNING, State.GRAB, State.CLEAN: return 0.7
		State.PEEK: return 0.6
		State.INVESTIGATE: return 0.3
		State.FELL: return 0.8
		State.MEAL: return 0.8 if _bug_stomps > 0 else 0.0
	return 0.0  # PRETEND stays silent on purpose


## True while the whole kitchen holds its breath.
func holds_breath() -> bool:
	return enabled and state in [State.NOTICED, State.GRAB]


func foot_over_player() -> float:
	if in_your_face:
		return 0.2
	var best := 0.0
	for i in 2:
		var f := body.feet[i]
		if f.y < 0.4:
			continue
		var flat_d := Vector2(f.x - player.global_position.x, f.z - player.global_position.z).length()
		best = maxf(best, clampf(1.0 - (flat_d - 1.5 * K) / (3.0 * K), 0.0, 1.0) * clampf(1.3 - f.y / (9.0 * K), 0.0, 1.0))
	return best


func _physics_process(dt: float) -> void:
	if underfoot != null:
		underfoot.give_back()
	if enabled:
		_think(dt)
	var calm_face := state in [State.NOTICED, State.PRETEND]
	if state not in [State.MEAL, State.PINNING, State.REACH, State.GRAB, State.BED, State.SOFA] and not (trick != null and trick.seated()):
		_sit_speed = move_toward(_sit_speed, minf(0.8, body.sit * 3.0 + 0.02), dt * 1.8)
		body.sit = move_toward(body.sit, 0.0, dt * _sit_speed)
	else:
		_sit_speed = 0.0
	_kneel(dt)
	_bow(dt)
	body.angry = move_toward(body.angry, 1.0 if enabled and hostile and not calm_face and suspicion.level >= Suspicion.Level.SEARCHING else 0.0, dt * 2.0)
	var stares := state == State.NOTICED or trick != null and trick.has_method("staring")
	body.stare = move_toward(body.stare, 1.0 if stares else 0.0, dt * 1.5)
	if enabled:
		body.smug = 1.0 if knows and hostile and state in [State.HUNT, State.REACH, State.PINNING, State.GRAB, State.PEEK] else 0.0
		body.sullen = hostile and moods.is_now(Moods.BORED)
		if hostile and not calm_face and not stares and moods.is_now(Moods.ANGRY):
			body.angry = maxf(body.angry, 0.45)
	body.lunge = move_toward(body.lunge, _lunge_goal, dt * 1.2)
	body.drowsy = 1.0 if state == State.SNACK else 0.0
	body.chewing = state in [State.MEAL, State.SNACK] and _meal > 2.0 or state == State.SOFA and kitchen.living.sofa.phase == Sofa.Phase.WATCHING
	for i in 2:
		if enabled:
			body.toe_grip[i] = 1.0 if state == State.PINNING and i == _stomp_foot else 0.0
		else:  # a scene asks for it again every tick
			body.toe_grip[i] = move_toward(body.toe_grip[i], 0.0, dt * 2.0)
	body.neck_speed = 1.3 if state == State.NOTICED else 5.0
	body.hostile = hostile
	body.watching = _watched()
	if underfoot != null:
		underfoot.tick(dt, state == State.PINNING or state == State.STOMP and body.feet[_stomp_foot].y <= 0.0)
	if not away:  # nobody sees her out there
		body.pose(dt, _speed > 0.5)
	if not enabled:
		body.smug = 0.0  # a scene asks for it again every tick
	body.show_blood(soles)
	posed.emit()
	_update_feet_nodes()
	_speak(dt)


## Where you are if her eyes are on you, or null. They only are when she really sees you: from
## a hiding place you can trust that she looks at something else.
func _watched() -> Variant:
	if not player.active or away or in_bed():
		return null
	var you := player.head()
	if enabled:
		if state == State.PRETEND:
			# One look out of the corner of her eye, while her head stays with the chores.
			return you if sees_player > 0.0 and absf(_time - _sidelong) < 0.35 else null
		var after_you := state in [State.HUNT, State.NOTICED, State.STOMP, State.KICK, State.TOES, State.REACH, State.GRAB, State.PEEK]
		if trick != null and trick.has_method("staring"):
			after_you = true
		return you if after_you and sees_player > 0.0 else null
	# In a scene she looks your way, if nothing is in between.
	var eye := body.eye()
	if (body.look_at_point - eye).angle_to(you - eye) > 0.5:
		return null
	var ray := PhysicsRayQueryParameters3D.create(eye, you, Layers.WORLD | Layers.HOUSE)
	return you if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else null


func _process(dt: float) -> void:
	_bubble.visible = _bubble_time > 0.0
	if _bubble.visible:
		_bubble.place(player.camera.global_transform, body.eye() if whispers == Vector3.INF else whispers, dt)


## A hint is showing in the middle of the view, so her words keep clear of it.
func mind_hint(on: bool) -> void:
	_bubble.hint = on


func _think(dt: float) -> void:
	_time += dt
	_grace -= dt
	_scheme_in -= dt
	if mode == Mode.UNPREDICTABLE:
		_mood_timer -= dt
		if _mood_timer <= 0.0 and state == State.ROUTINE:
			_mood_timer = rng.randf_range(90.0, 150.0)
			hostile = not hostile
			suspicion.calm()
			say("..." if hostile else "What a lovely day~")

	sees_player = visibility() * alertness * float(traits.sight) * (0.35 if state == State.SNACK else 1.0) * (1.6 if lurking() else 1.0) if hostile and player.active else 0.0
	if hostile:
		var before := suspicion.level
		suspicion.see(sees_player, player.global_position, dt)
		suspicion.tick(dt)
		_react(before)
	ears.tick(dt)
	if hostile:
		if sees_player > 0.0:
			hunch.seen(self, dt)
		hunch.tick(self, dt)
	wits.tick(self, dt)
	if hostile:
		moods.tick(self, dt)
		lessons.tick(self, dt)
		flour.tick(dt, player)
		_notice_weakness(dt)
	if trick == null and state not in BUSY:
		startle.watch(self, dt)
	if trick == null and state not in BUSY:
		for t in tricks:
			t.watch(self, dt)
			if trick != null:
				break
	_patience -= dt
	if suspicion.level == Suspicion.Level.HUNTING:
		if _since_hunt > 0.0:
			# Once she has lost the player she may look for one minute or for ten.
			# An insect is only worth a short look.
			_patience = float(traits.patience) * 60.0 * pow(10.0, rng.randf()) * moods.patience() if knows else rng.randf_range(10.0, 40.0)
		_since_hunt = 0.0
		_lost_at = suspicion.last_known
	else:
		_since_hunt += dt
	match state:
		State.ROUTINE: _routine(dt)
		State.INVESTIGATE: _investigate(dt)
		State.PEEK: _peek()
		State.HUNT: _hunt(dt)
		State.NOTICED: _noticed(dt)
		State.PRETEND: _pretend(dt)
		State.MEAL: _eat(dt)
		State.CLEAN: _clean(dt)
		State.LEAVING: _leave(dt)
		State.AWAY: _stay_away(dt)
		State.SNACK: _snack(dt)
		State.VACUUM: _vacuum(dt)
		State.LAUNDRY: _laundry(dt)
		State.BED: _in_bed(dt)
		State.SOFA: kitchen.living.sofa.tick(dt)
		State.HOME: _come_home(dt)
		State.FELL: _look_at_fall(dt)
		State.TRICK: _do_trick(dt)
		State.STOMP: _stomp(dt)
		State.REACH: _reach(dt)
		State.PINNING: _pinning(dt)
		State.GRAB: _grab(dt)
		State.KICK: _kick(dt)
		State.TOES: _toes(dt)
		State.STUNNED:
			_walk(dt, 0.0)
			if _time > 2.5:
				_set_state(State.ROUTINE)
	if hostile and knows and clever():
		_look_aside(dt)


## You bleed or you limp, and she sees it: that is when she looks for you hardest.
func _notice_weakness(dt: float) -> void:
	weak_for = maxf(0.0, weak_for - dt)
	if sees_player > 0.05 and knows and (player.health.locomotion() != BodyHealth.Move.NORMAL or player.health.bleed.max() > BodyHealth.Bleed.NONE):
		_weak_now(player.global_position)


func _weak_now(at: Vector3) -> void:
	if weak_for < 60.0:
		_scheme_in = minf(_scheme_in, 12.0)
	weak_for = 240.0
	weak_at = at


## Her head stays with what she is doing, but for a moment her eyes go to the place she really
## thinks of. While she pretends, that look is a lie.
func _look_aside(dt: float) -> void:
	_flick -= dt
	if _flick < -0.55:
		_flick = rng.randf_range(5.0, 12.0)
		_flick_to = Vector3.INF
	elif _flick < 0.0:
		if _flick_to == Vector3.INF:
			var free := state in [State.ROUTINE, State.INVESTIGATE, State.TRICK] and sees_player <= 0.0 and body.sit < 0.1 and not player.held
			if trick != null and (trick.has_method("mute") or trick.has_method("staring")) or not free:
				_flick = rng.randf_range(3.0, 6.0)
				return
			if trick != null and trick.has_method("lie"):
				_flick_to = trick.call("lie")
			elif hunch.on and hunch.ready() and hunch.sure() > 0.12:
				_flick_to = hunch.best(self)
			if _flick_to == Vector3.INF or Kitchen._between_walls(_flick_to) != Kitchen._between_walls(body.ground) \
					or _forward().angle_to(_flat(_flick_to)) > 1.3:
				_flick_to = Vector3.INF
				_flick = rng.randf_range(4.0, 9.0)
				return
		body.glance = _flick_to


func _react(before: int) -> void:
	if state in [State.STOMP, State.KICK, State.TOES, State.REACH, State.PINNING, State.GRAB, State.STUNNED,
			State.NOTICED, State.PRETEND, State.MEAL, State.CLEAN,
			State.LEAVING, State.AWAY, State.BED, State.SOFA]:
		return
	if state == State.FELL and player.floored > 0.0:
		return
	var level := suspicion.level
	if trick != null and trick.blind():
		return
	if trick != null and trick.deaf():
		if level < Suspicion.Level.HUNTING:
			return
		if lurking():
			# This is what she was waiting for, so no second of surprise.
			wits.note(player.global_position, 1.5)
			lessons.worked(past.day)
			cut_in(["Right on time~", "I KNEW it.", "Hello there~"][rng.randi() % 3], 2.5)
			_set_state(State.HUNT)
			return
	if level == Suspicion.Level.HUNTING and before < level:
		plan.upset("she saw you")
	if knows and level == Suspicion.Level.HUNTING and state != State.HUNT and _since_hunt > NOTICE_AGAIN:
		# No shout and no warning: everything just goes quiet.
		hush()
		_path.clear()
		_set_state(State.NOTICED)
		return
	if level > before:
		match level:
			Suspicion.Level.CURIOUS: cut_in("Hm? What was that?")
			Suspicion.Level.SEARCHING: cut_in("I know I heard something..." if knows else "Is there a bug in here?")
			Suspicion.Level.HUNTING: cut_in("FOUND YOU~!" if knows else "EW! A BUG!", 2.5)
	if level == Suspicion.Level.HUNTING:
		# On her knees she stays down to look, unless you are on the open floor again.
		if state != State.HUNT and (state != State.PEEK or level > before
				or not _by_hand and sees_player > 0.0 and player.global_position.y < 1.5
				and not kitchen.is_covered(player.global_position)):
			_set_state(State.HUNT)
	elif state == State.HUNT:
		say("Where did you go, little thing?" if knows else "Where did it crawl off to?")
		wits.lost(self)
		# Her hand has just fallen short of you under there. She hasn't lost you, she tries again.
		var in_there := _closer > 0.0 and kitchen.is_covered(suspicion.last_known)
		if not in_there:
			lessons.slipped(suspicion.last_known, hunch.heading)
			_after_you()
		_set_state(State.INVESTIGATE)
		if knows and clever() and not in_there:
			_think_first()
	elif level >= Suspicion.Level.CURIOUS and state in [State.ROUTINE, State.SNACK, State.VACUUM, State.LAUNDRY, State.HOME, State.TRICK]:
		_set_state(State.INVESTIGATE)


## She has lost you, and goes to where you must have gone. First to where you looked, if she
## saw your eyes go there.
func _after_you() -> void:
	if suspicion.last_known.y >= 1.5:
		return  # you are still up there, for all she knows
	var next := hunch.gave_away()
	if next == Vector3.INF:
		next = hunch.best(self)
	if next != Vector3.INF:
		suspicion.last_known = next


## Before she runs after you she may stand still first, or act as if she were stupid.
func _think_first() -> void:
	var luck := rng.randf()
	if moods.is_now(Moods.ANGRY):
		return
	var dumb := trick_of("play dumb")
	if luck < 0.12 * Moods.suits(moods.now(), "play dumb") * lessons.weight("play dumb", past.day):
		dumb.real = suspicion.last_known
		perform(dumb)
	elif luck > 0.6:
		perform(trick_of("ponder"))


func _set_state(s: State) -> void:
	if state == State.BED and s != State.BED:
		kitchen.bedroom.bed.leave()
	if state == State.SOFA and s != State.SOFA:
		kitchen.living.sofa.leave()
	if state == State.TRICK and s != State.TRICK:
		_end_trick()
	state = s
	_time = 0.0
	_repath = 0.0
	if s not in [State.PEEK, State.REACH, State.GRAB, State.IDLE, State.NOTICED, State.CLEAN]:
		_crouch_goal = 0.0
	if s != State.VACUUM and _nozzle != null:
		_nozzle.visible = false
		sfx.set_loop(sfx.motor, false)
	if s not in [State.REACH, State.GRAB, State.MEAL, State.CLEAN, State.SNACK, State.VACUUM, State.LAUNDRY, State.SOFA, State.HOME]:
		body.reach_point = null
	if s not in [State.REACH, State.GRAB]:
		body.grasp = null
		_stooped = false
	if s not in [State.REACH, State.GRAB, State.IDLE]:
		lean(Vector2.ZERO)
		body.lean_on = null
	elif s == State.IDLE and body.crouch > 0.5:
		_lunge_goal = 0.0
	if s not in [State.PEEK, State.REACH]:
		_by_hand = false
	if s != State.HUNT:
		_out_of_reach = 0.0
		_stand_for = Vector3.INF
	if s == State.ROUTINE:
		wits.give_up()
		_closer = 0.0
		_path.clear()
	if s not in [State.MEAL, State.PINNING]:
		_bug_stomps = 0
		_foot_t = -1.0


# --- Behaviour ------------------------------------------------------------

func _routine(dt: float) -> void:
	if sleepy and _swing_foot < 0:
		sleepy = false
		say("*yawn* ...Bed.")
		_go_to_bed()
		return
	if come_back_to_bed and _swing_foot < 0:
		come_back_to_bed = false
		say("...I'm going back to bed.")
		_go_to_bed()
		return
	if hungry and _swing_foot < 0:
		hungry = false
		_meal = -1.0
		_path = kitchen.path(body.ground, STAND)
		say("Finally, food!")
		kitchen.hot = 1.0  # she has just cooked
		_set_state(State.MEAL)
		return
	if dusty and _swing_foot < 0:
		dusty = false
		if life.drops(self, "vacuum"):
			return
		_lane = 0
		_path.clear()
		say("Ugh, dust everywhere. Vacuum time~")
		_set_state(State.VACUUM)
		return
	if washing and _swing_foot < 0:
		washing = false
		if life.drops(self, "laundry"):
			return
		say("Right. Laundry.")
		_set_state(State.LAUNDRY)
		_path = kitchen.path(body.ground, Bathroom.AT_BASKET * K)
		return
	if errand and _swing_foot < 0:
		if life.drops(self, "errand"):
			errand = false
			return
		if _stays_in():
			errand = false
			return
		# Not without shoes. Those take her a moment.
		var picks := tricks.filter(func(t: Trick) -> bool: return t is ShoeTrick)
		if not picks.is_empty() and not picks[0].done_for and perform(picks[0]):
			return
		if not picks.is_empty():
			picks[0].done_for = false
		errand = false
		life.outs += 1
		say("Just popping out for a minute~")
		_back_in = rng.randf_range(45.0, 70.0)
		_go_away()
		return
	if film and _swing_foot < 0:
		film = false
		if life.drops(self, "show"):
			return
		say("Ooh, my show's on!")
		_set_state(State.SOFA)
		kitchen.living.sofa.go(self)
		return
	var spot: Dictionary = Kitchen.SPOTS[_spot]
	if _spot == 1 and _path.is_empty():
		kitchen.hot = minf(1.0, kitchen.hot + dt * 0.25)
	if _path.is_empty():
		_wait -= dt
		_face(spot.look * K, dt)
		if _spot == Kitchen.AT_SINK:
			body.reach_point = kitchen.sink.tap() if kitchen.sink.running >= 0.0 and _wait > 0.0 else null
		body.look_at_point = (spot.look + Vector3(0, 14, 0)) * K
		_walk(dt, 0.0)
		if _wait <= 0.0:
			if _scheme():
				return
			_spot = wits.next_spot(self, _spot)
			_path = kitchen.path(body.ground, Kitchen.SPOTS[_spot].pos * K)
			_wait = rng.randf_range(5.0, 11.0)
			_turn_at = rng.randf_range(0.3, 0.7) * _path.size() if hostile and rng.randf() < TURN_CHANCE * float(traits.get("cunning", 1.0)) else -1.0
	elif _path.size() <= _turn_at and _swing_foot < 0:
		_turn_at = -1.0
		var rest_of_way := _path.duplicate()
		if perform(Tricks.TurnRound.new()):
			_way_on = rest_of_way
	else:
		body.look_at_point = body.ground + (_forward() * 30.0 + Vector3(0, 12, 0)) * K
		_walk(dt, 8.0 * K)
		if _path.is_empty():
			say(Kitchen.SPOTS[_spot].text)
			arrived.emit(_spot)


## You have heard her leave at this time for days, and nothing happened. Not today.
func _stays_in() -> bool:
	if not hostile or not knows or not clever() or life.outs < 2 or Schemes.your_door(self) == Vector3.INF:
		return false
	var wants := 0.35 * Moods.suits(moods.now(), "double back") * lessons.weight("false leave", past.day)
	if rng.randf() > wants or not perform(trick_of("false leave")):
		return false
	life.outs = 0
	return true


# --- Tricks ----------------------------------------------------------------

## Instead of the next chore. The more she knows about you, the more often.
func _scheme() -> bool:
	var cunning := float(traits.get("cunning", 1.0))
	if hostile and knows and clever() and _scheme_in <= 0.0:
		# Not everything she does is part of it, or you would soon know what comes next.
		var step := trick_of("weak") if weak_for > 0.0 and rng.randf() < 0.6 else plan.next(self) if rng.randf() < BY_PLAN else null
		if step != null and perform(step):
			return true
	if not hostile or _scheme_in > 0.0 or rng.randf() > (0.45 + 0.08 * minf(wits.total(), 5.0)) * cunning:
		return false
	var next := wits.scheme(self)
	return next != null and perform(next)


## Starts a trick at once. False if she can't right now.
func perform(t: Trick) -> bool:
	if away or not enabled or state in BUSY or trick != null or body.sit > 0.1 or player.health.dead:
		return false
	_path.clear()
	_way_on.clear()
	_set_state(State.TRICK)
	body.reach_point = null
	trick = t
	if t in tricks:
		wits.did(t.id)
		lessons.begin(t.id)
	t.begin(self)
	return true


func _do_trick(dt: float) -> void:
	if trick == null or trick.tick(self, dt):
		if state == State.TRICK:
			var on := _way_on.duplicate()
			_set_state(State.ROUTINE)
			_path = on


func _end_trick() -> void:
	var over := trick
	trick = null
	quiet_feet = false
	listening = false
	_way_on.clear()
	if over in tricks:
		_scheme_in = rng.randf_range(SCHEME_REST.x, SCHEME_REST.y) * moods.rest()
	if over != null:
		over.stop(self)


## Standing somewhere in silence until you come out.
func lurking() -> bool:
	return trick != null and trick.has_method("waiting") and trick.call("waiting")


## She has come across something of yours, and has a closer look at it.
func find(kind: String, pos: Vector3) -> void:
	wits.note(pos, 1.0)
	hunch.trace(pos, 1.5)
	theories.clue(kitchen, kind, pos)
	moods.found(kind)
	if kind == "blood" and knows:
		_weak_now(pos)
	var look := Tricks.Check.new()
	look.at = pos
	look.line = wits.remark(kind, knows, rng)
	perform(look)


## Puts something down for you to find.
func lay(kind: String, pos: Vector3) -> void:
	laid_bait.emit(kind, pos)


func _investigate(dt: float) -> void:
	var spot := suspicion.last_known
	body.look_at_point = spot
	if suspicion.level >= Suspicion.Level.SEARCHING:
		_only_way = false
	if suspicion.level == Suspicion.Level.CALM:
		say("Must have been nothing.")
		_set_state(State.ROUTINE)
		return
	if suspicion.level == Suspicion.Level.CURIOUS:
		if _only_way and suspicion.hold <= 0.0:
			_only_way = false
			var over_there := hunch.best(self) if knows else Vector3.INF
			if over_there != Vector3.INF:
				# Nothing more to hear. She has a look at the likeliest place over there.
				_patience = maxf(_patience, rng.randf_range(10.0, 30.0))
				suspicion.know(over_there, Suspicion.SEARCH_AT + 10.0)
				suspicion.persistent = true
				return
		# Not sure enough to walk over yet: she stops and stares.
		_face(spot, dt)
		_path.clear()
		_walk(dt, 0.0)
		return
	if wits.fed_up(spot) and sees_player <= 0.0 and body.sit < 0.1:
		sweep.at = spot
		if perform(sweep):
			return
	_repath -= dt
	if _repath <= 0.0:
		_repath = 1.0
		_path = kitchen.path(body.ground, kitchen.lookout(spot, _closer))
	# Once she has lost you she goes slowly and looks closely, unless she is furious.
	_walk(dt, (6.6 if knows and clever() and _patience > 0.0 and not moods.is_now(Moods.ANGRY) else 7.5) * moods.haste() * K)
	if _path.is_empty():
		_face(spot, dt)
		if _time > 2.0 and _facing(spot):
			if knows and clever() and not _tried_back and kitchen.cover_at(spot) >= 0 and rng.randf() < 0.3 * lessons.weight("other side", past.day):
				var back: Schemes.OtherSide = trick_of("other side")
				back.at = spot
				_tried_back = true
				if Schemes.OtherSide.behind(self, spot) != Vector3.INF and perform(back):
					return
			_tried_back = false
			_set_state(State.PEEK)
			_crouch_goal = 1.0 if spot.y < 6.0 * K else 0.0
			say("Are you under there...?" if kitchen.cover_at(spot) >= 0 else "Come out, come out~" if knows else "Where is that thing?")


func _peek() -> void:
	_walk(0.0, 0.0)
	# Sweep her eyes from side to side along the floor.
	var side := _forward().cross(Vector3.UP) * sin(_time * 1.3) * 9.0 * K
	if suspicion.last_known.y >= 1.5 and suspicion.unseen < 0.6:
		side = Vector3.ZERO  # you are standing right there
	body.look_at_point = suspicion.last_known + side + Vector3(0, 0.5, 0)
	if sees_player > 0.05 and _time > 1.5:
		body.look_at_point = player.head()
		if not knows:
			_recognise()
			return
		if _can_reach():
			_start_reach()
			return
	if _time > 2.0 and sees_player <= 0.0 and wits.fed_up(suspicion.last_known):
		sweep.at = suspicion.last_known
		if perform(sweep):
			return
	if _patience > 0.0 and (_time > 7.0 or _time > 4.5 and sees_player <= 0.0 and hunch.done_with(suspicion.last_known)):
		_search_on()
		return
	if _time > 7.0:
		_lost_at = suspicion.last_known
		if sees_player <= 0.0:
			_fooled()
		suspicion.calm()
		if knows and clever() and sees_player > 0.0:
			# She can see you and can't get at you.
			var stay: Schemes.WaitOut = trick_of("wait out")
			stay.at = _lost_at
			_set_state(State.ROUTINE)
			if lessons.weight("wait out", past.day) > 0.0 and perform(stay):
				say("I've got time. Do you?")
				return
		_scheme_in = minf(_scheme_in, Plan.PULLS_BACK)  # the quiet after it is never empty
		if knows and sees_player <= 0.0 and rng.randf() < sneak_chance:
			say("Whatever. This is boring.", 4.0)
			_sneak_in = rng.randf_range(15.0, 35.0)
			_go_away()
			return
		say("Fine. You'll get hungry sooner or later~" if sees_player > 0.0 else "Hmph. I'll get you next time.")
		_set_state(State.ROUTINE)


## Nothing here, so she thinks about where else you could be.
func _search_on() -> void:
	if sees_player > 0.0:
		say("I can wait~")
		_time = 1.5
		return
	wits.checked(suspicion.last_known)
	hunch.looked(suspicion.last_known)
	_fooled()
	var next := hunch.best(self)
	if next == Vector3.INF:
		_patience = 0.0  # she has looked everywhere you could be
		return
	suspicion.last_known = next
	suspicion.persistent = true
	suspicion.value = Suspicion.SEARCH_AT + 15.0
	suspicion.level = Suspicion.Level.SEARCHING
	say(["Not here...", "I've got all evening, you know.", "I can hear you breathing~"][rng.randi() % 3])
	_set_state(State.INVESTIGATE)


## A close, clear look: that is no insect.
func _recognise() -> void:
	knows = true
	_just_recognised = true
	cut_in("...wait.", 2.5)
	_path.clear()
	_set_state(State.NOTICED)


## She has seen the player. She goes still, then only her head turns.
func _noticed(dt: float) -> void:
	_walk(dt, 0.0)
	suspicion.unseen = 0.0
	if sees_player > 0.0:
		suspicion.last_known = player.global_position
	body.look_at_point = suspicion.last_known + Vector3(0, 0.8, 0)
	if _time > NOTICE_TIME - 1.0:
		_face(suspicion.last_known, dt * 0.4)
	if _time < NOTICE_TIME:
		return
	if _just_recognised:
		_just_recognised = false
		cut_in("You're so... SMALL.", 3.0)
		_set_state(State.HUNT)
	elif not only_stares and _lets_you_go():
		_set_state(State.ROUTINE)
		if not perform(trick_of("let go")):
			_set_state(State.HUNT)
	elif rng.randf() < pretend_chance:
		_pretend_time = rng.randf_range(5.0, 9.0)
		_sidelong = rng.randf_range(2.0, _pretend_time - 1.5)
		_wait = 0.0
		say("...")
		_set_state(State.PRETEND)
	else:
		cut_in(["There you are.", "Oh. It's you again.", "Don't run. It's more fun if you don't run."][rng.randi() % 3], 3.0)
		_set_state(State.HUNT)


## Too far off to grab you, and she would rather know where you live.
func _lets_you_go() -> bool:
	if not clever() or nest_known or theories.proven() or sees_player <= 0.0 or _flat(player.global_position).length() < 18.0 * K \
			or player.global_position.y > 1.5 or player.floored > 0.0 or Kitchen.in_hole(player.global_position) or kitchen.is_covered(player.global_position):
		return false
	return rng.randf() < 0.22 * Moods.suits(moods.now(), "let go") * lessons.weight("let go", past.day)


## She hums and turns back to her chores, knowing exactly where the player is.
func _pretend(dt: float) -> void:
	suspicion.unseen = 0.0
	if sees_player > 0.0:
		suspicion.last_known = player.global_position
	var spot: Dictionary = Kitchen.SPOTS[_spot]
	_face(spot.look * K, dt)
	body.look_at_point = (spot.look + Vector3(0, 14, 0)) * K
	_walk(dt, 0.0)
	if _time > _pretend_time:
		cut_in("Did you think I didn't see you?", 3.0)
		_set_state(State.HUNT)


func _hunt(dt: float) -> void:
	var goal := suspicion.last_known
	var sure := suspicion.unseen < 0.6
	if player.floored > 0.0 and (sure or player.global_position.distance_to(goal) < 2.0):
		_fell_at = player.global_position
		_go_and_look()
		return
	# What she thinks, which is wrong if you have slipped away since.
	var covered := kitchen.is_covered(goal)
	# On something: a foot is no use there, but a hand is.
	var up := goal.y >= 1.5 and not kitchen.is_covered(goal)
	body.look_at_point = goal + Vector3(0, 0.5, 0)
	_repath -= dt
	if _repath <= 0.0:
		_repath = 0.35
		_path = kitchen.path(body.ground, _beside(goal) if up else kitchen.lookout(_cut_off(goal), _closer))
	var d := _flat(goal).length()
	if sure and not covered and goal.y < 1.5 and d < STOMP_RANGE and _swing_foot < 0:
		if knows and clever() and sees_player > 0.0 and player.health.stamina < SPENT and not moods.is_now(Moods.ANGRY) and d > 5.0 * K:
			# You can't run any more. Then a foot is a waste of you.
			_path.clear()
			cut_in(["Out of breath? Good.", "All done running?", "There we go. Come here."][rng.randi() % 3], 2.5)
			_set_state(State.PEEK)
			_by_hand = true
			_crouch_goal = 1.0
			return
		_start_stomp()
		return
	if _path.is_empty():
		_face(goal, dt)
		if not sure and not covered and goal.y < 1.5 and suspicion.unseen > 1.0:
			_look_round()
		elif (covered or goal.y >= 1.5) and _facing(goal) and _swing_foot < 0:
			if goal.y < LOW * K:
				cut_in("You can't hide from me~" if knows else "Don't you crawl under there!")
				_set_state(State.PEEK)
				_crouch_goal = 1.0
				return
			if not knows:
				_recognise()
				return
			if _can_reach():
				_start_reach()
				return
			_wait_for_you(dt)
	_walk(dt, 0.0 if d < 5.0 * K and not covered and not up else 11.0 * moods.haste() * K)


## Not where you are but where you are going, if she sees you run and it is still far.
func _cut_off(goal: Vector3) -> Vector3:
	if not knows or not clever() or sees_player <= 0.0 or hunch.speed < 2.0 or goal.y > 1.5:
		return goal
	var far := _flat(goal).length()
	if far < STOMP_RANGE + 3.0 * K:
		return goal
	var ahead := minf(far / (11.0 * K), 3.5) * hunch.speed
	var to := goal + hunch.heading * ahead
	# The hole or the sofa you are running for, if there is one in that direction.
	var least := 0.45
	for p in hunch.places:
		var way: Vector3 = (p.at - goal) * Vector3(1, 0, 1)
		if way.length() < 3.0 * K or way.length() > ahead + 14.0 * K or Kitchen._between_walls(p.at) != Kitchen._between_walls(goal):
			continue
		if way.angle_to(hunch.heading) < least:
			least = way.angle_to(hunch.heading)
			to = goal + way * 0.8
	return to if Kitchen._between_walls(to) == Kitchen._between_walls(goal) and not kitchen.is_covered(to) else goal


## You were here a moment ago. Only her head moves, and her eyes go over the floor.
func _look_round() -> void:
	var side := _forward().cross(Vector3.UP) * sin(suspicion.unseen * 2.0) * 14.0 * K
	body.look_at_point = body.ground + _forward() * 12.0 * K + side + Vector3(0, 0.5, 0)


## You are too far back, on her bed for example. She tells you so, and in the end she goes.
## Or does she?
func _wait_for_you(dt: float) -> void:
	if _out_of_reach == 0.0:
		say(["Come here. Closer.", "You have to come down sometime~", "I've got time. Do you?"][rng.randi() % 3])
	_out_of_reach += dt
	if _out_of_reach < TEASE * float(traits.patience):
		return
	wits.note(suspicion.last_known, 1.0)
	suspicion.calm()
	_set_state(State.ROUTINE)
	if traits.get("cunning", 1.0) > 0.0:
		perform(Tricks.DoubleBack.new())


## Where she stands to take something off a table or a shelf: the nearest place from where
## she can get at it, or as close as there is room for her.
func _beside(p: Vector3) -> Vector3:
	# Working it out takes a while on the headset, so not again while you stand still.
	if state == State.HUNT and _stand_for.distance_to(p) < 0.5 * K:
		return _stand_at
	var low := p.y < LOW * K
	var best := Vector3.INF
	var least := INF
	for ring in 24:
		var away := 3.5 + ring
		if low and ring < 14:
			# On her knees her face is far in front of her feet: around 10, then either side.
			away = 10.0 + ceilf(ring / 2.0) * (1.0 if ring % 2 else -1.0)
		var how := Vector3.ZERO if low else _posture(p, away * K)
		if how.z > 1.0 and best != Vector3.INF:
			break  # any further is out of reach
		var strain := (how.x * 4.0 + how.y * 0.5 + how.z * 6.0) * K
		for i in 24:
			var at := p * Vector3(1, 0, 1) + Vector3(away * K, 0, 0).rotated(Vector3.UP, TAU * i / 24.0)
			var cost := at.distance_to(body.ground) + strain
			if cost < least and kitchen.can_stand(at) and Kitchen._between_walls(at) == Kitchen._between_walls(p):
				least = cost
				best = at
		if best != Vector3.INF and (low or how.z > 1.0):
			break
	_stand_for = p
	_stand_at = p if best == Vector3.INF else best
	return _stand_at


## How she gets her shoulder near enough to `p`: bend, squat, and how much she stretches on
## top of that. A stretch above 1 is too far. `away` is how far she stands from it.
func _posture(p: Vector3, away := -1.0) -> Vector3:
	const TORSO := 7.9  # from her hips to her shoulders
	const ASIDE := 2.6
	var far := (_flat(p).length() if away < 0.0 else away) / K
	var high := p.y / K
	var arm := body.arm_length() / K * 0.95
	var more := maxf(0.1, FriendBody.ARM * 2.0 - body.arm_length() / K)
	var hips := lerpf(FriendBody.HIP, 10.8, body.sit)
	var best := Vector3(1, 0, INF)
	var least := INF
	for b in 11:
		for q in (8 if body.sit < 0.5 else 1):
			var turn := 0.05 + b * 0.1 * FriendBody.BOW
			var ahead := sin(turn) * TORSO - b * 0.16 - q * 0.35
			var over := cos(turn) * TORSO + hips - q
			var gap := Vector3(ASIDE, high - over, 0).length()
			# What is left for her arm once she stretches as far as it takes.
			var flat := sqrt(maxf(0.0, arm * arm - gap * gap)) if gap < arm else -(gap - arm) * 2.0
			var stretch := maxf(0.0, (far - ahead - flat) / more)
			if far < ahead - 1.0:
				# Past it with her shoulders, where stretching does not help.
				stretch = 0.3 if ahead - far < flat else 2.0 + ahead - far - flat
			var cost := b * 0.1 + q * 0.12 + stretch * (1.0 if stretch <= 1.0 else 20.0)
			if cost < least:
				least = cost
				best = Vector3(b * 0.1, q, stretch)
	return best


func _start_stomp() -> void:
	_set_state(State.STOMP)
	# Use the foot on the player's side.
	_stomp_foot = 1 if _flat(suspicion.last_known).dot(_forward().cross(Vector3.UP)) > 0.0 else 0
	_stomp_from = body.feet[_stomp_foot]
	_stomp_target = Footprint.landing(suspicion.last_known, body.yaw, _stomp_foot)
	_path.clear()
	_feint = clever() and knows and lessons.side() != 0 and rng.randf() < 0.45
	_aim = suspicion.last_known
	cut_in((["Squish~!", "Hold still!", "Got you!"] if knows else ["Gross, gross, gross!", "Die, bug!", "Hold STILL!"])[rng.randi() % 3], 1.5)


func _stomp(dt: float) -> void:
	const RAISE := 1.0
	const LOCK := 0.55  # after this she commits, so a late dodge works
	const SLAM := 0.22
	const REST := 0.8
	const STAYS := 9.0  # on what is left of you
	_speed = 0.0
	# Once you are out of her sight her foot goes where she last saw you.
	var want := suspicion.last_known
	body.look_at_point = want
	if _time < LOCK:
		_face(want, dt)
		want = _where_you_will_be(RAISE + SLAM - _time)
		var off := _flat(want)
		if off.length() < STOMP_RANGE + 1.5 * K and not kitchen.is_covered(want):
			_stomp_target = Footprint.landing(Vector3(want.x, 0, want.z), body.yaw, _stomp_foot)
			_aim = want
	elif _feint and _time > RAISE - 0.05:
		# It was never meant to come down there. You have jumped, and now it does.
		_feint = false
		want = _where_you_will_be(0.45)
		if _flat(want).length() < STOMP_RANGE + 2.5 * K and not kitchen.is_covered(want):
			_time = RAISE - 0.32
			_stomp_from = _stomp_target
			_stomp_from.y = 0.0
			_stomp_target = Footprint.landing(Vector3(want.x, 0, want.z), body.yaw, _stomp_foot)
			_aim = want
			_re_aim = 1.0
	var foot := body.feet[_stomp_foot]
	if _re_aim > 0.0 and _time < RAISE:
		# Sideways through the air, without coming down in between.
		_re_aim = maxf(0.0, _re_aim - dt / 0.32)
		foot = _stomp_from.lerp(_stomp_target, smoothstep(0.0, 1.0, 1.0 - _re_aim))
		foot.y = 6.5 * K * (1.0 - 0.3 * sin(_re_aim * PI))
		body.feet[_stomp_foot] = foot
		return
	_re_aim = 0.0
	if _time < RAISE:
		var t := smoothstep(0.0, 1.0, _time / RAISE)
		foot = _stomp_from.lerp(_stomp_target, t)
		foot.y = 6.5 * K * sin(t * PI / 2.0)
	elif _time < RAISE + SLAM:
		var t := (_time - RAISE) / SLAM
		foot = _stomp_target
		foot.y = 6.5 * K * (1.0 - t * t)
	elif foot.y > 0.0:
		foot = _stomp_target
		body.feet[_stomp_foot] = foot
		_land_foot(_stomp_foot, STOMP_FORCE, "stomp")
		return
	elif _time > RAISE + SLAM + (STAYS if player.health.dead else REST):
		_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)
		return
	elif underfoot != null and underfoot.foot == _stomp_foot:
		_settle_on_you(dt)
		return
	elif _time > RAISE + SLAM + 0.3 and _follow_up():
		return
	body.feet[_stomp_foot] = foot
	body.foot_yaw[_stomp_foot] = lerp_angle(body.foot_yaw[_stomp_foot], body.yaw, minf(1.0, dt * 6.0))


## Where you will be in `later` seconds if you go on like this. If you always jump to the same
## side she counts on that.
func _where_you_will_be(later: float) -> Vector3:
	var at := suspicion.last_known
	if misses > 0.0:
		return at - _forward() * misses
	if not clever() or not knows or sees_player <= 0.0:
		return at
	if hunch.speed > 1.2:
		return at + hunch.heading * minf(hunch.speed * later * 0.85, 2.6 * K)
	return at + _forward().cross(Vector3.UP) * float(lessons.side()) * 1.3 * K


## The stomp has missed. Never a second one: the same foot kicks you if you run from it, and
## its toes close on you if you are still in front of them.
func _follow_up() -> bool:
	if not clever() or not knows or sees_player <= 0.0 or player.global_position.y > 1.5 or player.is_pinned or player.floored > 0.0 \
			or not player.active or player.driving != null or kitchen.is_covered(player.global_position):
		return false
	var you := player.global_position * Vector3(1, 0, 1)
	var foot := body.feet[_stomp_foot] * Vector3(1, 0, 1)
	if _aim != Vector3.INF:
		var off := (you - _aim * Vector3(1, 0, 1)).dot(_forward().cross(Vector3.UP))
		if absf(off) > 0.5 * K:
			lessons.dodged(1 if off > 0.0 else -1)
		_aim = Vector3.INF
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, body.foot_yaw[_stomp_foot])
	var toes := foot + ahead * (Footprint.HALF.y - 0.4 * K)
	if you.distance_to(toes) < 1.7 * K and (you - foot).dot(ahead) > 0.0 and hunch.speed < 3.0:
		_set_state(State.TOES)
		_stomp_from = body.feet[_stomp_foot]
		return true
	var way := you - foot
	if way.length() > 11.0 * K or way.angle_to(ahead) > 1.0:
		return false
	_kick_way = way.normalized()
	_kick_far = _room_to_kick(foot, _kick_way, minf(way.length() + 1.5 * K, 7.5 * K))
	if _kick_far < 2.0 * K:
		return false
	_hit_you = false
	_stomp_from = body.feet[_stomp_foot]
	_set_state(State.KICK)
	return true


## How far that foot can go before there is a chair leg in its way.
func _room_to_kick(foot: Vector3, way: Vector3, far: float) -> float:
	var space := get_world_3d().direct_space_state
	var across := way.cross(Vector3.UP)
	for x: float in [-1.0, 0.0, 1.0]:
		var from := foot + across * x * Footprint.HALF.x + Vector3(0, 1.0, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * (far + Footprint.HALF.y), Layers.WORLD))
		if not hit.is_empty():
			far = minf(far, from.distance_to(hit.position) - Footprint.HALF.y - 0.5)
	return far


## Back a little, and through, close to the floor. You fly, and she looks where you land.
func _kick(dt: float) -> void:
	const BACK := 0.26
	const THROUGH := 0.2
	const LOOKS := 1.7
	_speed = 0.0
	body.look_at_point = player.head() if sees_player > 0.0 else suspicion.last_known
	var foot := _stomp_from
	if _time < BACK:
		var t := smoothstep(0.0, 1.0, _time / BACK)
		foot -= _kick_way * 1.6 * K * t
		foot.y = 0.35 * K * t
	elif _hit_you:
		# It has met you, and you fly ahead of it.
		_pushes = maxf(0.0, _pushes - 60.0 * dt)
		if _pushes <= 0.0:
			_kick_far = 0.0
			_hit_you = false
			_time = maxf(_time, BACK + THROUGH + 0.25)
			return
		foot = body.feet[_stomp_foot] + _kick_way * _pushes * dt
		foot.y = 0.12 * K
	elif _time < BACK + THROUGH + 0.25:
		var t := clampf((_time - BACK) / THROUGH, 0.0, 1.0)
		foot += _kick_way * lerpf(-1.6 * K, _kick_far, t * t)
		foot.y = lerpf(0.35, 0.12, t) * K
		if not _hit_you and t < 1.0:
			foot = _kick_hits(foot)
	elif _swing_foot < 0 and _both_down >= 0.0 and body.feet[_stomp_foot].distance_to(_foot_home(_stomp_foot)) > 1.2 * K:
		_begin_swing(_stomp_foot, _foot_home(_stomp_foot), 0.5)
		return
	else:
		_walk(dt, 0.0)
		_face(suspicion.last_known, dt)
		if _time > LOOKS and _swing_foot < 0:
			_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)
		return
	body.feet[_stomp_foot] = foot


## Where her foot is then: never further than you.
func _kick_hits(foot: Vector3) -> Vector3:
	var off := (player.global_position - foot) * Vector3(1, 0, 1)
	var along := off.dot(_kick_way)
	var aside := absf(off.dot(_kick_way.cross(Vector3.UP)))
	if along > Footprint.HALF.y + 1.4 or along < -0.5 or aside > Footprint.HALF.x + 0.5 or player.global_position.y > 2.0 \
			or not player.active or player.held or kitchen.is_covered(player.global_position):
		return foot
	_hit_you = true
	_pushes = 15.0
	foot -= _kick_way * maxf(0.0, Footprint.HALF.y + 1.4 - along)
	moods.nearly(0.2)
	sfx.play("slap", player.global_position, 4.0, 0.7)
	sfx.play("crush", player.global_position, 0.0, 1.1)
	player.health.damage(BodyHealth.Part.L_LEG + rng.randi() % 2, 20.0, "kicked across the floor")
	player.health.damage(BodyHealth.Part.THORAX, 12.0, "kicked across the floor")
	if player.health.dead:
		return foot
	player.thrown((_kick_way.rotated(Vector3.UP, rng.randf_range(-0.2, 0.2)) + Vector3(0, 0.22, 0)) * rng.randf_range(16.0, 21.0))
	cut_in(["Off you go~", "Wheee!", "Goal!"][rng.randi() % 3], 2.0)
	return foot


## Her toes come up, reach over you and press you to the floor. Then she only has to bend down.
func _toes(dt: float) -> void:
	const RISES := 0.4  # over your head, and only then over you
	const DOWN := 0.86
	const HIGH := 0.95
	_speed = 0.0
	body.look_at_point = player.head()
	var i := _stomp_foot
	if underfoot == null:
		underfoot = Underfoot.new(player, self)
	var yaw := body.foot_yaw[i]
	# Once you lie there it comes down on your body and not on your face.
	var over := player.under_foot(yaw, i) if player.trampled else Footprint.landing(player.global_position * Vector3(1, 0, 1), yaw, i)
	# No further than she can stretch that foot while she stands on the other one.
	over = _stomp_from * Vector3(1, 0, 1) + ((over - _stomp_from) * Vector3(1, 0, 1)).limit_length(4.0 * K)
	if _time < DOWN:
		var above := body.feet[i].y > player.head().y - player.global_position.y + 0.35 or player.trampled
		var foot := body.feet[i].lerp(over, minf(1.0, dt * 16.0)) if above else body.feet[i]
		foot.y = HIGH * K * (smoothstep(0.0, 0.3, _time) if _time < RISES else 1.0 - smoothstep(RISES + 0.12, DOWN, _time))
		body.feet[i] = foot
		if _time >= RISES and _time - dt < RISES and not player.prone:
			var off := (player.global_position - foot) * Vector3(1, 0, 1)
			var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
			if absf(off.dot(ahead)) < Footprint.HALF.y + 0.5 and absf(off.dot(ahead.cross(Vector3.UP))) < Footprint.HALF.x + 0.5:
				# They push you over before they come down.
				for h in player.hands:
					h.let_go()
				player.lie_back(Footprint.heel_way(yaw))
		return
	over = body.feet[i] * Vector3(1, 0, 1)
	body.feet[i] = over
	if player.take_foot(over, body.foot_yaw[i], TOE_FORCE, "her toes", i) and player.is_pinned:
		moods.nearly()
		underfoot.begin(i)
		pin = PinState.new(hostile, rng)
		pin.by_toes = true
		pin.needed = 4.2
		pin.duration = rng.randf_range(3.6, 4.8)
		_stooped = false
		_set_state(State.PINNING)
		cut_in(["Got you. Don't go anywhere.", "Under my toes you stay~", "Wriggle all you like."][rng.randi() % 3], 3.0)
		player.hinted.emit("Her toes hold you down. Her hand is coming.\nPull free while you have the strength!")
		return
	cut_in("Tch. Slippery.")
	_begin_swing(i, _foot_home(i), 0.5)
	_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)


func _can_reach() -> bool:
	# The mouse hole is too small for her hand.
	if Kitchen.in_hole(player.global_position, 0.5):
		return false
	if body.crouch > 0.5:
		return body.right_shoulder().distance_to(player.global_position) < REACH_FOR_IT * K
	return _posture(player.middle()).z <= 1.0


func _start_reach() -> void:
	_set_state(State.REACH)
	_hand = body.grip_point()
	_lunge_goal = 1.0
	cut_in("Gotcha... come here...")


func _reach(dt: float) -> void:
	body.look_at_point = player.head()
	var target := player.middle()
	if body.crouch < 0.5 and _crouch_goal < 0.5:
		var how := _posture(target)
		lean(Vector2(how.x, how.y), minf(how.z, 1.0))
		if body.sit < 0.1:
			_face(target, dt)
		body.lean_on = _table_beside(target)
	# Fast from above, slower and more careful near the floor.
	_hand = _hand.move_toward(target, dt * (5.0 + _hand.distance_to(target) * 0.6) * smoothstep(-0.1, 0.5, _time))
	var shoulder := body.right_shoulder()
	_hand = shoulder + (_hand - shoulder).limit_length(body.arm_length() + 1.5 * K)
	_hand.y = maxf(_hand.y, 0.1)
	body.grasp = _hand
	var left := _hand.distance_to(target)
	body.grasp_close = 0.6 * smoothstep(2.5 * K, 0.2 * K, left)
	if player.active and (left < 0.25 * K or left < 1.0 * K and player.gap_to(body.fingertips()) < TOUCH):
		player.active = false
		_set_state(State.GRAB)
	elif _time > (7.0 if shoulder.distance_to(target) < body.arm_length() else 4.0):
		cut_in("Tch. Slippery.")
		moods.nearly()
		_closer = 6.0 if _closer == 0.0 else 0.0
		_set_state(State.HUNT if suspicion.level == Suspicion.Level.HUNTING else State.INVESTIGATE)


## A place on the same table top for her other hand, or null if there is none.
func _table_beside(p: Vector3) -> Variant:
	var left := _forward().cross(Vector3.UP) * -1.0
	var at := body.right_shoulder() + (left * 5.4 + _forward() * 1.2) * K
	at.y = p.y
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5 * K, 0), at - Vector3(0, 1.5 * K, 0), Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return null if hit.is_empty() else hit.position + Vector3(0, 0.5 * K, 0)


func _pinning(dt: float) -> void:
	_speed = 0.0
	body.look_at_point = player.head()
	_settle_on_you(dt)
	if hostile and not knows and pin.elapsed > 2.5:
		knows = true
		cut_in("...that's not a bug. That's YOU?!", 4.0)
	var pull := player.struggle_speed()
	if pin.by_toes:
		# It takes strength, and she bends down while you try.
		if pull > 0.8:
			player.health.use_stamina(11.0 * dt)
		if player.health.stamina <= 1.0:
			pull = 0.0
		if not _stooped and pin.elapsed > 0.8:
			_stooped = true
			_hand = body.grip_point()
		if _stooped:
			var how := _posture(player.middle())
			lean(Vector2(how.x, how.y), minf(how.z, 1.0))
			_hand = _hand.lerp(player.middle() + Vector3(0, lerpf(9.0, 0.9, smoothstep(1.5, pin.duration, pin.elapsed)) * K, 0), minf(1.0, dt * 3.0))
			body.grasp = _hand
			body.grasp_close = 0.0
			# Her toes let go when her fingers are there.
			body.feet[_stomp_foot].y = 0.6 * K * smoothstep(pin.duration - 0.45, pin.duration, pin.elapsed)
	var out := pin.tick(dt, pull)
	if player.health.dead:
		return
	match out:
		PinState.Outcome.ESCAPED:
			cut_in("Eh?! It slipped out!")
			_lift_off()
			_set_state(State.STUNNED)
		PinState.Outcome.RELEASED:
			if hostile:
				cut_in("Aww... already broken?")
				suspicion.calm()
			else:
				cut_in("Did I step on something? ...Whatever.")
			_lift_off()
			_set_state(State.ROUTINE)
		PinState.Outcome.CAPTURED:
			cut_in("You're coming with me~")
			_caught()
		PinState.Outcome.KILLED:
			cut_in("Bye-bye, little bug.")
			player.health.damage(BodyHealth.Part.THORAX, 999.0, "her bare foot, slowly")


## While your eyes are closed her foot finds its place: her toes on your face, the rest of it
## along the rest of you.
func _settle_on_you(dt: float) -> void:
	if underfoot != null and underfoot.foot == _stomp_foot:
		body.feet[_stomp_foot] = body.feet[_stomp_foot].move_toward(underfoot.over_you(), Underfoot.SETTLES * dt)


func _grab(dt: float) -> void:
	_hand = _hand.move_toward(player.middle(), dt * 5.0 * K)
	body.grasp = _hand
	body.grasp_close = lerpf(0.6, 0.9, smoothstep(0.0, 0.5, _time))
	body.look_at_point = player.head()
	if _time > 0.7:
		_caught()


## From here on Trip moves her.
func _caught() -> void:
	_caught_so_far()
	captured.emit()


func _caught_so_far() -> void:
	player.active = false
	enabled = false
	captured_count += 1
	past.caught()
	moods.caught()
	lessons.worked(past.day)
	plan.upset("she caught you")


func _lift_off() -> void:
	player.free_from_pin()
	pin = null
	_grace = 2.0
	_begin_swing(_stomp_foot, _foot_home(_stomp_foot), 0.6)


# --- Coming and going ------------------------------------------------------

func _go_away() -> void:
	_set_state(State.LEAVING)
	_path = kitchen.path(body.ground, DOOR)
	_path.append(OUTSIDE)


func _go_to_bed() -> void:
	quiet_feet = false
	_set_state(State.BED)
	kitchen.bedroom.bed.go(self)


## Lying in it, or about to.
func in_bed() -> bool:
	return state == State.BED and kitchen.bedroom.bed.in_it()


func _in_bed(dt: float) -> void:
	var bed := kitchen.bedroom.bed
	if peckish and bed.asleep():
		peckish = false
		sleepy = false
		bed.after = "snack"
	bed.tick(dt)


## Half asleep on her way to the fridge.
func start_snack() -> void:
	quiet_feet = true
	_bite = 6.0
	_meal = 0.0
	_set_state(State.SNACK)
	_path = kitchen.path(body.ground, FRIDGE)


func _leave(dt: float) -> void:
	body.look_at_point = body.ground + (_forward() * 30.0 + Vector3(0, 14, 0)) * K
	_walk(dt, 7.0 * K)
	# Gone once the door has fallen shut behind her.
	if _path.is_empty() and kitchen.hall.front.angle <= 0.0 and _speed < 1.0 and _swing_foot < 0 and body.sit < 0.1:
		away = true
		visible = false
		for f in 2:
			body.feet[f] = Vector3(0, 0, 200.0 * K)  # out of the house
		_set_state(State.AWAY)


func _stay_away(dt: float) -> void:
	if _sneak_in >= 0.0:
		_sneak_in -= dt
		if _sneak_in < 0.0:
			# Back without a word or a footstep, straight to where she lost you.
			_appear(OUTSIDE, true)
			suspicion.last_known = _lost_at
			suspicion.persistent = true
			suspicion.value = Suspicion.SEARCH_AT + 15.0
			suspicion.level = Suspicion.Level.SEARCHING
			_patience = rng.randf_range(30.0, 90.0)
			_set_state(State.INVESTIGATE)
	elif _back_in >= 0.0:
		_back_in -= dt
		if _back_in < 0.0:
			_appear(OUTSIDE)
			_walk_in(AT_BOWL)
			say("I'm hooome~" if hostile and knows else "I'm back!")
			came_home.emit()
			_set_state(State.HOME)
	elif peckish:
		peckish = false
		sleepy = false
		_appear(OUTSIDE, true)
		start_snack()


## From the stairs, through the front door, to `goal`.
func _walk_in(goal: Vector3) -> void:
	_path = PackedVector3Array([DOOR])
	_path.append_array(kitchen.path(DOOR, goal))


## Straight to the table in the hallway, where she lets go of her keys without looking.
func _come_home(dt: float) -> void:
	if not _path.is_empty():
		_time = 0.0
		body.look_at_point = body.ground + (_forward() * 30.0 + Vector3(0, 12, 0)) * K
	_walk(dt, 8.0 * K)
	if not _path.is_empty():
		return
	var bowl := Hall.BOWL * K
	_face(bowl, dt)
	body.look_at_point = bowl + Vector3(0, 14, 0) * K
	var above := bowl + Vector3(0.6, 11.0, 0) * K
	var before := _time - dt
	body.reach_point = body.hand_rest().lerp(above, smoothstep(0.3, 1.5, _time) * (1.0 - smoothstep(2.4, 3.2, _time)))
	if before < 1.6 and _time >= 1.6:
		kitchen.hall.toss_keys()
	if _time > 3.4:
		body.reach_point = null
		_set_state(State.ROUTINE)


## Her foot is over you for minutes, and you have to be able to see what it does. So neither its
## smell nor its shadow closes your view.
var in_your_face := false
var sniffed := 0.0  # how much of the smell between her toes gets to you all the same


## How strongly her feet smell at `pos`, from 0 to 1. Dirt makes it worse and carries it further.
func foot_smell(pos: Vector3) -> float:
	if away:
		return 0.0
	var gap := maxf(0.0, pos.distance_to(nearest_foot(pos)) - Footprint.HALF.y)
	return Mind.fade(minf(lerpf(0.42, 0.95, sniffed) if in_your_face else 1.0, lerpf(0.3, 1.0, dirt) * body.who.smell), gap, lerpf(4.0, 14.0, dirt) * K)


func nearest_foot(pos: Vector3) -> Vector3:
	return body.feet[0] if pos.distance_to(body.feet[0]) < pos.distance_to(body.feet[1]) else body.feet[1]


## The rest of the house, where you don't see her. The dirtier she is, the likelier she washes.
func pass_night() -> void:
	dirt = 0.0 if rng.randf() < dirt * WASH_CHANCE else dirt + DIRT_PER_NIGHT
	for side: Array in soles:
		for n in side.size():
			side[n].w = 0.0 if dirt == 0.0 else side[n].w * 0.6


func _appear(pos: Vector3, quiet := false) -> void:
	if away:
		_place_at(pos, 0.0)
	away = false
	visible = true
	quiet_feet = quiet


## Half asleep in the dark, dropping half of what she takes.
func _snack(dt: float) -> void:
	if _meal <= 0.0:
		body.look_at_point = FRIDGE + Vector3(0, 6.0 * K, -8.0 * K)
		_walk(dt, 5.0 * K)
		if _path.is_empty() and _speed < 1.0:
			_meal = 0.01
			say("...mmh... cheese...", 4.0)
		return
	_walk(dt, 0.0)
	_meal += dt
	_face(Vector3(31, 0, -30) * K, dt)
	body.look_at_point = FRIDGE + Vector3(3, 20, -10) * K
	var mouth := body.eye() + _forward() * 3.4 * K - Vector3(0, 1.6 * K, 0)
	body.reach_point = (FRIDGE + Vector3(3, 18, -7) * K).lerp(mouth, 0.5 - 0.5 * cos(_meal * 1.2))
	_bite -= dt
	if _bite <= 0.0:
		_bite = rng.randf_range(2.5, 5.0)
		_mouthful(["tear_meat", "munch", "gulps", "big_bite"])
		dropped_crumb.emit(body.ground + (Vector3(rng.randf_range(-6, 6), 12, rng.randf_range(-6, 3))) * K)
	_chewing(dt)
	if _meal > SNACK_TIME:
		body.reach_point = null
		say("...bed...")
		_go_to_bed()


# --- Laundry --------------------------------------------------------------

## She walks to the basket and rummages for a moment before she takes everything.
func _laundry(dt: float) -> void:
	if not _path.is_empty():
		_time = 0.0
		body.look_at_point = body.ground + (_forward() * 30.0 + Vector3(0, 12, 0)) * K
	_walk(dt, 8.0 * K)
	if not _path.is_empty():
		return
	_face(Bathroom.BASKET * K, dt)
	body.look_at_point = (Bathroom.BASKET + Vector3(0, 8, 0)) * K
	if _time > 1.5:
		body.reach_point = (Bathroom.BASKET + Vector3(-1.5, 13.0 + 2.0 * sin(_time * 3.0), 0)) * K
	if _time > 7.0:
		say("Everything in. Sixty degrees~")
		took_laundry.emit()
		_set_state(State.ROUTINE)


## A moment in which her feet do no harm.
func forgive(seconds: float) -> void:
	_grace = maxf(_grace, seconds)


# --- Vacuuming ------------------------------------------------------------

## Up and down the open floor. The motor drowns out every other sound, yours too.
func _vacuum(dt: float) -> void:
	const LANES := [Vector3(-30, 0, -10), Vector3(-6, 0, -11), Vector3(18, 0, -9), Vector3(30, 0, -4), Vector3(8, 0, -5),
		Vector3(-12, 0, -4), Vector3(-30, 0, 2), Vector3(-10, 0, 8), Vector3(-26, 0, 13), Vector3(-10, 0, 20)]
	if _nozzle == null:
		_build_nozzle()
	_nozzle.visible = true
	sfx.set_loop(sfx.motor, true, 2.0)
	if _path.is_empty():
		if _lane >= LANES.size():
			say("All clean.")
			_set_state(State.ROUTINE)
			return
		_path = kitchen.path(body.ground, LANES[_lane] * K)
		_lane += 1
	_walk(dt, 6.0 * K)
	var mouth := nozzle_mouth()
	_nozzle.global_transform = Transform3D(Basis(Vector3.UP, body.yaw), mouth)
	sfx.carry(sfx.motor, mouth, 2.0)
	body.reach_point = body.right_shoulder() + (_forward() * 5.0 - Vector3(0, 6.5, 0)) * K
	body.look_at_point = mouth
	var low := mouth + Vector3(0, 0.9 * K, 0)
	var up: Vector3 = body.reach_point - low
	var turn := Basis(Quaternion(Vector3.UP, up.normalized())) * Basis.from_scale(Vector3(1, up.length() / (14.0 * K), 1))
	_nozzle.get_node("Tube").global_transform = Transform3D(turn, low + up / 2.0)
	for c: Variant in crumbs.duplicate():
		if is_instance_valid(c) and c.holder == null and c.global_position.distance_to(mouth) < 3.0 * K:
			c.queue_free()
			crumbs.erase(c)


func nozzle_mouth() -> Vector3:
	return body.ground + (_forward() * 9.0 + _forward().cross(Vector3.UP) * 2.0) * K


## Which way the air drags something at `pos`, in metres a second.
func suction(pos: Vector3) -> Vector3:
	if state != State.VACUUM or away or Kitchen.in_hole(pos, 0.0) or pos.y > 3.0 * K:
		return Vector3.ZERO
	var d := (nozzle_mouth() - pos) * Vector3(1, 0, 1)
	var power := clampf(1.0 - d.length() / (9.0 * K), 0.0, 1.0)
	return d.normalized() * power * power * (4.0 if kitchen.is_covered(pos) else 9.0)


func _build_nozzle() -> void:
	_nozzle = Node3D.new()
	add_child(_nozzle)
	var red := Toon.mat(Color("e04a5a"), 0.02 * K)
	var dark := Toon.mat(Color("2b2d3c"), 0.02 * K)
	var head_ := Toon.box(Vector3(5.5, 1.0, 2.2) * K, red)
	head_.position.y = 0.75 * K
	_nozzle.add_child(head_)
	var gap := Toon.box(Vector3(5.0, 0.5, 0.3) * K, dark)
	gap.position = Vector3(0, 0.35, -1.0) * K
	_nozzle.add_child(gap)
	# The tube runs to her hand, see _vacuum().
	var tube := Toon.cylinder(0.35 * K, 14.0 * K, dark)
	tube.name = "Tube"
	_nozzle.add_child(tube)


# --- Meals ----------------------------------------------------------------

## She walks to the table, sits, eats, and drops crumbs around her own feet.
func _eat(dt: float) -> void:
	if _meal < 0.0:
		body.look_at_point = Vector3(18, 15, 10) * K
		_walk(dt, 8.0 * K)
		if _path.is_empty() and _speed < 1.0 and _swing_foot < 0:
			_meal = 0.0
			_bite = 3.0
			_knife = 0.0
			_fidget = 6.0
			_glance = rng.randf_range(12.0, 20.0)
			_seat_from = [body.feet[0], body.feet[1], body.ground]
			sfx.play("thud", SEAT, 0.0, 1.4)
		return
	_meal += dt
	if _meal < 2.0:
		var t := smoothstep(0.0, 1.0, _meal / 2.0)
		body.ground = _seat_from[2].lerp(SEAT, t)
		body.yaw = rotate_toward(body.yaw, 0.0, dt * 2.6)
		body.sit = t
		for i in 2:
			# One foot after the other.
			var on := smoothstep(0.35 * i, 0.65 + 0.35 * i, _meal / 2.0)
			body.feet[i] = _seat_from[i].lerp(_seat_foot(i), on) + Vector3(0, sin(on * PI) * 1.2 * K, 0)
			body.foot_yaw[i] = lerp_angle(body.foot_yaw[i], 0.0, on)
		if _meal + dt >= 2.0:
			for i in 2:
				body.feet[i] = _seat_foot(i)
				_land_foot(i, WALK_FORCE, "footstep")
		return
	body.sit = 1.0
	body.yaw = 0.0
	if state != State.MEAL:
		return  # a foot came down on the player
	_chew(dt)
	_feet_at_rest(dt)
	if state == State.MEAL and _meal > MEAL_TIME and _foot_t < 0.0:
		body.reach_point = null
		var left := _crumbs_left()
		if left.size() > MESSY:
			say("Ugh, crumbs everywhere. Better clean that up.", 4.0)
			_sweep = 0
			_set_state(State.CLEAN)
			_path = PackedVector3Array([STAND, KNEEL])
		else:
			say("So good~")
			sfx.play("lick_fingers", body.eye(), 0.0, 0.95)
			_set_state(State.ROUTINE)
			_path = PackedVector3Array([STAND])  # leave the way she came


const FOODS := ["big_bite", "slurp", "tear_meat", "gulps", "bite_hard", "munch", "sip"]


## Something goes into her mouth, and then you hear her chew. She has no manners when she is alone.
func _mouthful(from: Array) -> void:
	var what: String = from[Sfx.dice.randi() % from.size()]
	sfx.play(what, body.eye(), 0.0, 0.8 if what == "munch" else 0.95)
	_chews = 0.0 if what in ["gulps", "sip"] else 1.4


func _chewing(dt: float) -> void:
	if _chews > 0.0:
		_chews -= dt
		if _chews <= 0.0:
			if Sfx.dice.randf() < 0.25 and not talking() and voice.utter(["tasty", "tasty", "tasty", "awful", "hot", "hiccup", "choke"][Sfx.dice.randi() % 7], -3.0):
				return
			sfx.play("chew_open" if state != State.MEAL or Sfx.dice.randf() < 0.5 else "chew_shut", body.eye(), -3.0, Sfx.vary(0.9, 1.0))


func _chew(dt: float) -> void:
	_chewing(dt)
	_knife -= dt
	if _knife <= 0.0 and _meal < MEAL_TIME - 4.0:
		_knife = Sfx.vary(5.0, 11.0)
		sfx.play("fork", Vector3(18, 16.5, 11) * K, 0.0, Sfx.vary(0.9, 1.0))
	# The hand goes from plate to mouth and back.
	var plate := Vector3(18, 16.5, 11) * K
	var mouth := body.eye() + (Vector3(0, -1.6, -3.4)) * K
	body.reach_point = plate.lerp(mouth, 0.5 - 0.5 * cos(_meal * 1.6))
	if _glance < 0.0:
		body.look_at_point = UNDER_TABLE
	else:
		body.look_at_point = plate
	_bite -= dt
	if _bite <= 0.0 and _meal < MEAL_TIME - 4.0:
		_bite = rng.randf_range(4.0, 8.0)
		_mouthful(FOODS)
		var fall := Vector3(rng.randf_range(-6.0, 6.0), 8.0, rng.randf_range(-3.5, 3.5)) * K
		dropped_crumb.emit(UNDER_TABLE + fall)


## Seated feet shuffle without a thought, and stamp when she spots a "bug".
func _feet_at_rest(dt: float) -> void:
	if hostile and player.active and player.global_position.y > 10.0 * K and suspicion.level >= Suspicion.Level.SEARCHING:
		# You are on the table with her dinner. She only has to put out her hand.
		if suspicion.level == Suspicion.Level.HUNTING and _foot_t < 0.0 and _can_reach():
			var first := not knows
			knows = true
			body.reach_point = null
			_start_reach()
			cut_in("...wait. You're so... SMALL." if first else "Ooh. Dessert~", 3.0)
			return
	elif hostile and _bug_stomps == 0:
		var you := suspicion.last_known  # as far as she knows
		_glance -= dt
		if _glance < -2.5:
			_glance = rng.randf_range(12.0, 22.0)
		var caught := _glance < -0.6 and _seen_under_table() > 0.12
		if caught:
			you = player.global_position
		if caught or suspicion.level >= Suspicion.Level.SEARCHING:
			if _seat_offset(you).length() < 10.0 * K and you.y < 1.5:
				_seat_aim = you
				cut_in("There's a BUG under the table!" if not knows else "Oh, you came for dinner~", 2.5)
				_bug_stomps = 3
				_fidget = 0.0
			elif suspicion.level >= Suspicion.Level.SEARCHING:
				_glance = minf(_glance, 0.0)
			suspicion.calm()
	if _foot_t < 0.0:
		_fidget -= dt
		if _fidget > 0.0:
			return
		_foot_hard = _bug_stomps > 0
		_foot_t = 0.0
		var target := _seat_foot(0) + Vector3(rng.randf_range(-4.0, 0.5), 0, rng.randf_range(-3.5, 2.5)) * K
		_stomp_foot = rng.randi() % 2
		if _stomp_foot == 1:
			target = _seat_foot(1) + Vector3(rng.randf_range(-0.5, 4.0), 0, rng.randf_range(-3.5, 2.5)) * K
		if _foot_hard:
			if _seen_under_table() > 0.0:
				_seat_aim = player.global_position
			_stomp_foot = 1 if _seat_aim.x > UNDER_TABLE.x else 0
			target = _seat_reach(_seat_aim)
		_stomp_from = body.feet[_stomp_foot]
		_stomp_target = target
	var raise := 0.75 if _foot_hard else 0.7
	var drop := 0.22 if _foot_hard else 0.4
	var high := (4.0 if _foot_hard else 1.5) * K
	_foot_t += dt
	if _foot_hard and _foot_t < 0.4:
		if _seen_under_table() > 0.0:
			_seat_aim = player.global_position
		_stomp_target = _seat_reach(_seat_aim)
	var foot := _stomp_target
	if _foot_t < raise:
		var t := smoothstep(0.0, 1.0, _foot_t / raise)
		foot = _stomp_from.lerp(_stomp_target, t)
		foot.y = high * sin(t * PI / 2.0)
	elif _foot_t < raise + drop:
		foot.y = high * (1.0 - pow((_foot_t - raise) / drop, 2.0))
	else:
		_foot_t = -1.0
		_fidget = 0.35 if _bug_stomps > 1 else rng.randf_range(5.0, 11.0)
		_bug_stomps = maxi(0, _bug_stomps - 1)
		body.feet[_stomp_foot] = _stomp_target
		_land_foot(_stomp_foot, STOMP_FORCE if _foot_hard else WALK_FORCE, "stomp" if _foot_hard else "footstep")
		return
	body.feet[_stomp_foot] = foot


func _seat_foot(i: int) -> Vector3:
	return UNDER_TABLE + Vector3(2.2 * K if i == 1 else -2.2 * K, 0, 0)


func _seat_offset(p: Vector3) -> Vector3:
	return Vector3(p.x - UNDER_TABLE.x, 0, p.z - UNDER_TABLE.z)


func _seat_reach(p: Vector3) -> Vector3:
	return Footprint.landing(UNDER_TABLE + _seat_offset(p).limit_length(9.0 * K), body.foot_yaw[_stomp_foot], _stomp_foot)


## She bends to look under the table, so her eyes are at its edge.
func _seen_under_table() -> float:
	var eye := Vector3(18, 9, 18.5) * K
	var ray := PhysicsRayQueryParameters3D.create(eye, player.head(), Layers.WORLD)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return 0.0
	return player.shows() * lerpf(0.15, 1.0, player.motion()) * alertness


func _crumbs_left() -> Array:
	return crumbs.filter(func(c: Variant) -> bool:
		return is_instance_valid(c) and c.holder == null and not Kitchen.in_hole(c.global_position, 0.0))


## On her knees beside the table, wiping up everything that looks like a crumb.
func _clean(dt: float) -> void:
	var spot := KNEEL
	if _sweep == 0:
		if _path.is_empty() and body.sit < 0.1 and _flat(spot).length() > 4.0 * K:
			_path = kitchen.path(body.ground, spot)
		_walk(dt, 7.0 * K)
		body.look_at_point = UNDER_TABLE
		if _path.is_empty() and body.sit < 0.1:
			_face(UNDER_TABLE, dt)
			if _facing(UNDER_TABLE) and _speed < 1.0:
				_crouch_goal = 1.0
				_sweep = 1
				_time = 0.0
		return
	if _sweep == 1:
		if _time > 2.0:
			_sweep = 2
			_time = 0.0
			_hand = body.hand_rest()
		return
	var left := _crumbs_left()
	var goal := UNDER_TABLE + Vector3(4.0 * sin(_time * 1.5), 0, 4.0) * K
	if not left.is_empty():
		goal = left[0].global_position
	goal.y = 0.9 * K
	_hand = _hand.move_toward(goal, dt * 4.5 * K)
	var shoulder := body.right_shoulder()
	var stretched := shoulder + (_hand - shoulder).limit_length(body.arm_length())
	stretched.y = maxf(stretched.y, 0.9 * K)
	body.reach_point = stretched
	body.look_at_point = stretched
	if not left.is_empty() and (_hand.distance_to(goal) < 1.0 or stretched.distance_to(_hand) > 3.0):
		for tiny: Item in get_tree().get_nodes_in_group("tiny"):
			if tiny.holder == null and tiny.global_position.distance_to(left[0].global_position) < 2.5:
				tiny.queue_free()
		left[0].queue_free()
		crumbs.erase(left[0])
		sfx.play("slap", stretched, -4.0, 0.7)
	if player.active and stretched.distance_to(player.global_position) < 6.0 * K and player.gap_to(body.hand_skin()) < TOUCH:
		player.health.damage(BodyHealth.Part.THORAX, 999.0, "wiped up with the crumbs")
	if left.is_empty() or _time > 30.0:
		say("There. Spotless.")
		_set_state(State.ROUTINE)


# --- Walking --------------------------------------------------------------

func _place_at(pos: Vector3, yaw: float) -> void:
	body.ground = pos
	body.yaw = yaw
	for i in 2:
		body.feet[i] = _foot_home(i)
		body.foot_yaw[i] = yaw
	_swing_foot = -1
	body.step.fill(-1.0)
	_speed = 0.0
	body.settle.call_deferred()


func _forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, body.yaw)


func _foot_home(i: int) -> Vector3:
	return body.ground + Vector3(1.9 * K if i == 1 else -1.9 * K, 0, 0).rotated(Vector3.UP, body.yaw)


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x - body.ground.x, 0, p.z - body.ground.z)


func _face(p: Vector3, dt: float) -> void:
	var d := _flat(p)
	if d.length() > 1.0:
		# She gathers speed as she turns, and slows down before she faces it.
		var now := Engine.get_physics_frames()
		if now > _turned + 2:
			_turn_speed = 0.0
		_turned = now
		var goal := atan2(-d.x, -d.z)
		_turn_speed = move_toward(_turn_speed, minf(2.6, 0.15 + 5.0 * absf(angle_difference(body.yaw, goal))), dt * 9.0)
		body.yaw = rotate_toward(body.yaw, goal, dt * _turn_speed)


func _facing(p: Vector3) -> bool:
	return _flat(p).length() < 1.0 or _forward().angle_to(_flat(p)) < 0.35


## Follow the path at `speed`; with no path or speed 0 she just settles.
func _walk(dt: float, speed: float) -> void:
	if body.sit > 0.1:
		_speed = 0.0  # still getting up from the chair
		return
	if body.crouch > 0.12 and body.by_knees:
		speed = 0.0  # or from her knees
		_speed = 0.0
		if _swing_foot < 0:
			return
	var want := 0.0 if _path.is_empty() else speed
	_speed = move_toward(_speed, want, dt * (9.0 if want > 0.0 else 14.0) * K)
	if not _path.is_empty() and speed > 0.0:
		_face(_path[0], dt)
		if not _facing(_path[0]):
			_speed = minf(_speed, speed * 0.35)
		# In corners a planted foot can lag, so she waits for it to catch up.
		var way := _flat(_path[0]).normalized()
		var lag := 0.0
		for n in 2:
			if n != _swing_foot:
				var f := _flat(body.feet[n])
				lag = maxf(lag, (f - way * maxf(0.0, f.dot(way))).length())
		_pace = clampf(1.0 - (lag - 6.3 * K) / (1.5 * K), 0.0, 1.0)
		var pace := _speed * _pace
		body.ground = body.ground.move_toward(_path[0], pace * dt)
		if _flat(_path[0]).length() < 1.2 * K:
			_path.remove_at(0)
	if _swing_foot >= 0:
		_swing_t += dt / _swing_len
		var i := _swing_foot
		var t := minf(_swing_t, 1.0)
		# The heel arrives first; the sole comes down after it, and that is what crushes.
		var fly := minf(t / HEEL_DOWN, 1.0)
		if _reach_on >= 0.0 and fly < 0.6 and not _path.is_empty():
			var to := _landing(i, (1.0 - fly) * _swing_len * HEEL_DOWN, _reach_on)
			_swing_to = _swing_to.lerp(Vector3(to.x, 0, to.z), minf(1.0, dt * 12.0))
		var p := _swing_from.lerp(_swing_to, smoothstep(0.0, 1.0, fly))
		# People barely clear the floor. What you see come up is the heel, see FriendBody.
		p.y = maxf(sin(fly * PI) * 0.9 * K, 0.06)
		body.step[i] = t
		body.feet[i] = p
		body.foot_yaw[i] = lerp_angle(body.foot_yaw[i], body.yaw + (TOES_OUT if i == 0 else -TOES_OUT), minf(1.0, dt * 9.0))
		if t >= 1.0:
			p.y = 0.0
			body.feet[i] = p
			_swing_foot = -1
			body.step[i] = -1.0
			_last_foot = i
			_both_down = 0.0
			_land_foot(i, WALK_FORCE, "footstep")
		return
	_both_down += dt
	var i := 1 - _last_foot
	var off := _foot_home(i).distance_to(body.feet[i])
	if (_speed <= K or _pace < 0.2) and off < 1.2 * K:
		# The other foot may be the one out of place. After a sharp corner she waits for it,
		# and would wait forever.
		i = _last_foot
		off = _foot_home(i).distance_to(body.feet[i])
	if off <= 1.2 * K:
		return
	if _path.is_empty() or _speed <= K:
		_begin_swing(i, _foot_home(i), 0.55)
		return
	# People take longer steps rather than hurried ones. This follows how length and
	# rhythm go together in someone of her height.
	var rhythm := 0.87 * pow(maxf(_speed / (8.0 * K), 0.8), -0.58)
	var length := minf(0.75 * rhythm, 0.7)
	if _both_down < rhythm - length:
		return
	var half := rhythm - length * HEEL_DOWN / 2.0
	_begin_swing(i, _landing(i, length * HEEL_DOWN, half), length)
	_reach_on = half


## Where a foot comes down that is in the air for `fly` more seconds. Her heel lands as far
## ahead of her as the foot will be behind her when it leaves, `half` seconds of walking.
func _landing(i: int, fly: float, half: float) -> Vector3:
	var ahead := _speed * (_pace * fly + half) + ANKLE_BACK * K
	var way := _flat(_path[0]).normalized()
	var to := _foot_home(i) + way * minf(ahead, _flat(_path[_path.size() - 1]).length())
	# Feet pass close to each other in a walk, closer than when she stands.
	return to - (_foot_home(i) - body.ground) * 0.4


func _begin_swing(i: int, to: Vector3, length: float) -> void:
	_swing_foot = i
	_reach_on = -1.0
	_swing_t = 0.0
	_swing_len = length
	_swing_from = body.feet[i]
	_swing_to = Vector3(to.x, 0, to.z)
	body.step.fill(-1.0)
	body.step[i] = 0.0
	body.stride = _swing_from.distance_to(_swing_to) / K


func _land_foot(i: int, force: float, kind: String) -> void:
	var pos := body.feet[i]
	pos.y = 0.0
	body.feet[i] = pos
	var heavy := kind == "stomp"
	body.jolt(i, 1.0 if heavy else 0.22)
	var hush := quiet_feet and not heavy
	dirt += DIRT_PER_STEP
	_wear_off(i)
	sfx.step(pos, heavy, hush)
	stepped.emit(pos, 1.0 if heavy else (0.08 if hush else 0.6))
	if state == State.FELL and player.floored > 0.0:
		return  # she looks where she puts her feet, she wants you whole
	if _grace > 0.0 or (accidents != null and accidents.foot_down(i)):
		return
	if not player.take_foot(pos, body.foot_yaw[i], force, "her bare foot" if heavy else "stepped on", i):
		return
	bloody(i, player.under_middle(), 0.3)
	if accidents != null and accidents.sticks(i, heavy):
		return
	_stomp_foot = i
	_path.clear()
	moods.nearly()
	if underfoot == null:
		underfoot = Underfoot.new(player, self)
	underfoot.begin(i)
	if player.is_pinned:
		pin = PinState.new(hostile, rng)
		_set_state(State.PINNING)
		cut_in(("Mine now. Wriggle for me~" if knows else "Got it! Ew, ew, ew.") if hostile else "Huh? What did I step in?", 4.0)
	else:
		cut_in(("Aww. I wasn't finished with you." if knows else "Ew. Bug guts between my toes.") if hostile else "Huh? Something crunched.", 4.0)


func _update_feet_nodes() -> void:
	for i in 2:
		var f := body.feet[i]
		var toe := Basis(Vector3.UP, body.foot_yaw[i])
		_shadows[i].transform = Transform3D(toe, Vector3(f.x, 0.03 + 0.01 * i, f.z))
		_shadows[i].visible = body.bed == 0.0
		(_shadows[i].material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - f.y / (9.0 * K), 0.15, 1.0)
		var frame := Transform3D(toe, Vector3(f.x, 0, f.z))
		if body.foot_lay[i] == null:
			# What you bump into tilts with the foot you see.
			var tilted := body.foot_frame(i)
			frame = Transform3D(tilted.basis, tilted.origin * K - Vector3(0, f.y, 0))
		_foot_bodies[i].transform = frame
		_foot_bodies[i].collision_layer = Layers.FOOT if f.y < 0.05 and not away and body.bed == 0.0 else 0
