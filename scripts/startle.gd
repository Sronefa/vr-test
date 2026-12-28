class_name Startle
extends Trick
## You are deep in your breathing, with your eyes almost closed and your ears shut, and she has
## seen you there. If she knows what you are, she may keep it to herself: she comes on tiptoe,
## kneels down beside you and lays her cheek on the floor
## right in front of you, her eye as big as you are. Nothing tells you. All you
## can do is look up now and then.

const CHANCE := 0.6
const SURE := 0.25  # seconds she has to see you before she gets the idea
const FAR := 42.0  # layout units; from further away she just comes for you
const TIPTOE := 5.0
const REACH := 10.4  # from where she kneels to her eye, in layout units
const ASIDE := [0.75, -0.75, 1.05, -1.05, 0.45, -0.45, 1.35, -1.35, 0.15, -0.15]  # radians from straight before you
const NEAR := Vector2(2.7, 1.5)  # metres between your eyes and hers, at first and then
const EYE := 2.1  # how high her lower one is with her cheek on the floor
const DROP := 0.32  # seconds
const HOLDS := 1.7
const HURTS := 22.0  # points of mind

var sits := false  # from the testing menu: you sit down first
var _saw := 0.0
var _decided := false
var _step := ""
var _time := 0.0
var _way := Vector3.FORWARD  # from your eyes to her face
var _spot := Vector3.ZERO
var _look := Vector3.ZERO  # what she faces before she goes down
var _done := false


func _init() -> void:
	id = "startle"


func deaf() -> bool:
	return true


func blind() -> bool:
	return true


static func breathing(p: Player) -> bool:
	return p.rest.kind() == Rest.Kind.CALM


func watch(her: Friend, dt: float) -> void:
	var p := her.player
	if not breathing(p):
		_decided = false
		_saw = 0.0
		return
	if _decided or not her.hostile or not her.knows or her.sees_player <= 0.03 or not p.active:
		return
	_saw += dt
	if _saw < SURE:
		return
	_decided = true
	if her.rng.randf() < CHANCE:
		dare(her)


## False if there is no room for it.
func dare(her: Friend) -> bool:
	var p := her.player
	if p.global_position.y > 1.5 or Kitchen.in_hole(p.global_position) or her._flat(p.global_position).length() > FAR * Kitchen.K:
		return false
	_way = p.rest.way if p.rest.on else p.facing()
	_way = (_way * Vector3(1, 0, 1)).normalized()
	var face := p.global_position + _way * NEAR.x
	var found := false
	for angle: float in ASIDE:
		var along := _way.rotated(Vector3.UP, angle)
		var at := face + along * REACH * Kitchen.K
		at.y = 0.0
		if [1.0, 0.75, 0.5, 1.6].all(func(s: float) -> bool: return her.kitchen.can_stand(face.lerp(at, s) * Vector3(1, 0, 1))):
			if not found or her._flat(at).length() < her._flat(_spot).length() - 6.0 * Kitchen.K:
				_spot = at
				_look = face - along * 20.0 * Kitchen.K
				found = true
	return found and her.perform(self)


func begin(her: Friend) -> void:
	_step = "sneak"
	_time = 0.0
	_done = false
	her.hush()
	her.quiet_feet = true
	her.suspicion.calm()
	her._path = her.kitchen.path(her.body.ground, _spot)
	her._path.append(_spot)


func stop(her: Friend) -> void:
	sits = false
	var b := her.body
	b.lie = 0.0
	b.gape = 0.0
	b.gap_haste = 1.0
	b.watching = null
	b.clear_of = null
	b.stare = 0.0
	b.cheek = 1.0
	b.smug = 0.0
	her._crouch_goal = 0.0


func _go(step: String) -> bool:
	_step = step
	_time = 0.0
	return false


func tick(her: Friend, dt: float) -> bool:
	_time += dt
	her.quiet_feet = true
	var p := her.player
	if p.health.dead or p.held:
		return true
	if sits:
		if p.is_on_floor() and p.rest.begin(Rest.Kind.CALM):
			_decided = true
			sits = false
		return _time > 3.0
	if not _done and (not breathing(p) or p.global_position.distance_to(_spot) > (REACH + 4.0) * Kitchen.K):
		# You got up. No more games.
		_hunt(her)
		return true
	return call("_do_" + _step, her, dt)


func _hunt(her: Friend) -> void:
	her.suspicion.last_known = her.player.global_position
	her.suspicion.unseen = 0.0
	her.suspicion.value = Suspicion.HUNT_AT
	her.suspicion.level = Suspicion.Level.HUNTING
	her._set_state(Friend.State.HUNT)


func _do_sneak(her: Friend, dt: float) -> bool:
	her.body.look_at_point = her.player.head()
	her._walk(dt, TIPTOE * Kitchen.K)
	if _time > 40.0:
		return true
	return _go("kneel") if her._path.is_empty() else false


func _do_kneel(her: Friend, dt: float) -> bool:
	var b := her.body
	her._walk(dt, 0.0)
	b.look_at_point = her.player.head()
	her._face(_look, dt)
	if not her._facing(_look) or her._swing_foot >= 0:
		return _time > 8.0
	her._crouch_goal = 1.0
	if b.crouch < 0.99:
		return _time > 14.0
	return _go("wait")


## Right there, not a sound. She waits until you breathe out.
func _do_wait(her: Friend, _dt: float) -> bool:
	her.body.look_at_point = her.player.head()
	her.body.stare = 1.0
	_aim(her)
	var calm := her.player.rest.now as Pose.Calm
	return _go("boo") if _time > 0.8 and (calm == null or calm.breath() > 0.85 or _time > 6.0) else false


## Her eye stays in front of your eyes, also when you jump up, and never comes closer than that.
func _aim(her: Friend) -> void:
	var b := her.body
	var head := her.player.head()
	b.gap_part = "eye"
	b.cheek = 1.0
	b.gap_way = -_way
	b.gap = Vector3(head.x, EYE, head.z) + _way * lerpf(NEAR.x, NEAR.y, smoothstep(0.5, HOLDS, _time) if _step == "boo" else float(_step == "rise"))
	b.watching = head
	b.clear_of = head


func _do_boo(her: Friend, dt: float) -> bool:
	var b := her.body
	var p := her.player
	_done = true
	b.gap_haste = 4.0
	_aim(her)
	b.lie = minf(1.0, b.lie + dt / DROP)
	b.gape = move_toward(b.gape, 1.0 if _time < 0.9 else 0.0, dt * 6.0)
	if b.lie > 0.75 and not her.talking() and _time < 0.6:
		her.cut_in(Talk.pick("boo"), 2.5)
		her.sfx.play("thud", b.gap, 4.0, 0.8)
		her.sfx.play("slap", b.gap, 2.0, 0.7)
		p.rest.shaken(1.0)
		p.mind.hurt(HURTS)
		for h in p.hands:
			h.buzz(1.0, 0.4)
	if _time > 1.0:
		b.smug = 1.0
	return _go("rise") if _time > HOLDS else false


func _do_rise(her: Friend, dt: float) -> bool:
	var b := her.body
	b.gap_haste = 1.5
	b.clear_of = her.player.head()
	b.gape = move_toward(b.gape, 0.0, dt * 3.0)
	b.lie = maxf(0.0, b.lie - dt / 1.1)
	if b.lie > 0.0:
		return false
	_hunt(her)
	return true
