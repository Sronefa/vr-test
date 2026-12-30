class_name Pose
extends RefCounted
## One way to take a break. Rest keeps you in it and lets you out again; a pose says how
## your body is held, what your hands can do there and what it is good for.

enum Trunk { SIT, LIE, BACK, STAND }

const PACE := 0.4  # points of mind a second

var kind := 0
var r: Rest
var p: Player
var trunk := Trunk.SIT
var low := true  # your eyes come down to the floor with you
var walks := false  # your feet look after themselves
var fixed := false  # turning your view doesn't turn you
var seat := 0.1  # hip joints above the floor, for someone 1.6 m tall
var eyes := Rest.EYES
var slow := 0.0  # seconds it takes to get up
var tip := ""
var _time := 0.0


## Starts it. A word why, if this is no place for it.
func begin() -> String:
	return ""


func end() -> void:
	pass


func tick(_dt: float, _by_key: bool) -> void:
	pass


func eye() -> float:
	return seat * r.size() + (p.own.sitting_height() if p.own != null else 0.64)


func shows() -> float:
	return 0.7


func shelter() -> float:
	return 1.0


func away() -> float:
	return 0.0


func shaken(_force: float) -> void:
	pass


func take(_h: Hand) -> bool:
	return false


func let_go(h: Hand) -> void:
	h.around = 0.0


## Ankle, how the foot is turned, and where the knee points.
func leg(_own: OwnBody, _k: int) -> Array:
	return []


## From the seat to a hand.
func at(h: Hand) -> Vector3:
	return h.global_position - p.global_position


## Something that floats around you or lies in front of you while the pose lasts.
func show(node: Node3D) -> void:
	p.add_child(node)
	node.top_level = true


func joint(bone: String, or_else: Vector3) -> Vector3:
	return p.own.rig.joint(bone) if p.own != null else p.global_position + or_else


## A thin ray from `from` to `to`, seen from your feet.
func hit(from: Vector3, to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(p.global_position + from, p.global_position + to, p.ground_layer)
	return p.get_world_3d().direct_space_state.intersect_ray(ray)


# --- Flat on your back ------------------------------------------------------

## Looking up at the giant room. Nothing rests you faster, but getting up takes a moment.
class Back extends Pose:
	const LOOK := deg_to_rad(55.0)
	var easy := false  # hands behind your head
	var _tilt := 0.0

	func _init() -> void:
		trunk = Trunk.BACK
		seat = 0.09
		eyes = Vector2(0.14, 0.5)
		slow = 1.2
		tip = "Put your hands behind your head: rest\nGetting up takes a moment"

	func begin() -> String:
		if not r.room(p.facing() * 0.75, Vector3(0.5, 0.3, 1.3)):
			return "There is no room to lie down here"
		_tilt = p.look_tilt()
		p.look_by(LOOK)
		return ""

	func end() -> void:
		p.look_by(_tilt)

	func eye() -> float:
		return 0.26 * r.size()

	func shows() -> float:
		return 0.5

	func tick(dt: float, by_key: bool) -> void:
		_time += dt
		var into := p.camera.global_transform.affine_inverse()
		var behind := p.hands.all(func(h: Hand) -> bool:
			var here := into * h.global_position
			return h.item == null and here.length() < 0.36 and here.z > -0.06)
		# Out of sight of the headset, hands can't be followed. Only clearly in front do they count as gone.
		var away := p.hands.any(func(h: Hand) -> bool:
			var here := into * h.global_position
			return here.z < -0.18 or here.length() > 0.55)
		if by_key or behind:
			if not easy:
				r.tell("back", "The ceiling is so far away.")
			easy = true
		elif away:
			easy = false
		if easy:
			p.health.rest(dt * 2.0)
			r.unwind(PACE * dt)

	func leg(own: OwnBody, k: int) -> Array:
		var s := r.size()
		var hip := own._hip(k)
		var floor_y := p.global_position.y
		var ankle: Vector3 = hip + r.way * 0.4 * s + r.side(k) * 0.06 * s
		ankle.y = floor_y + own.rig.ankle_height
		if k == 0:
			return [ankle, Basis.looking_at(r.way), Vector3.UP + r.side(k) * (0.12 + 0.05 * sin(_time * 0.9))]
		ankle = hip + r.way * r.leg_length() * 0.95 + r.side(k) * 0.08 * s
		ankle.y = floor_y + 0.07 * s
		var toes := Vector3.UP.rotated(r.side(1), -0.35 + 0.12 * sin(_time * 1.7))
		return [ankle, Basis.looking_at(toes, -r.way), Vector3.UP + r.side(k) * 0.3]


# --- Hugging your knees -----------------------------------------------------

## As small as you can be.
class Hug extends Pose:
	const NEAR := 0.24
	var holds: Array[bool] = [false, false]

	func _init() -> void:
		eyes = Vector2(0.4, 0.9)
		tip = "Squeeze both shins: make yourself small\nMove or jump: get up"

	func begin() -> String:
		return "" if r.room(p.facing() * 0.3, Vector3(0.45, 0.3, 0.4)) else "There is no room for your legs here"

	func small() -> bool:
		return holds[0] and holds[1]

	func shows() -> float:
		return 0.4 if small() else 0.6

	func shelter() -> float:
		return 0.45 if small() else 1.0

	func _foot(k: int) -> Vector3:
		return r.way * (0.3 if small() else 0.36) * r.size() + r.side(k) * 0.075 * r.size() \
			+ Vector3(0, p.own.rig.ankle_height if p.own != null else 0.08, 0)

	func take(h: Hand) -> bool:
		for k in 2:
			var ankle := _foot(k)
			var knee := joint(OwnBody.SIDES[k] + "LowerLeg", ankle + Vector3(0, 0.4, 0)) - p.global_position
			var here := at(h)
			if here.distance_to(Geometry3D.get_closest_point_to_segment(here, ankle, knee)) < NEAR:
				holds[h.index] = true
				h.around = 0.4
				h.buzz(0.4, 0.05)
				if small():
					r.tell("hug", "Small and quiet.\nIt gets to you less like this.")
				return true
		return false

	func let_go(h: Hand) -> void:
		holds[h.index] = false
		h.around = 0.0

	func tick(dt: float, by_key: bool) -> void:
		if p.flat:
			holds = [by_key, by_key]
		if small():
			r.unwind(PACE * 0.6 * dt)

	func leg(own: OwnBody, k: int) -> Array:
		return [p.global_position + _foot(k), Basis.looking_at(r.way), Vector3.UP + r.way * 0.3 + r.side(k) * 0.08]


# --- On an edge -------------------------------------------------------------

## Legs over the side, looking out over the room.
class Edge extends Pose:
	const FROM := 0.75  # metres you may stand away from the edge
	const DROP := 0.55  # room for your legs
	var _back := Vector3.ZERO  # the way back to firm ground
	var _alarm := 0.0  # seconds until you are calm again after her steps
	var _swing := 0.0

	func _init() -> void:
		seat = 0.09
		fixed = true
		tip = "Swing your legs and look around\nHer footsteps carry up here\nMove or jump: get up"

	func begin() -> String:
		var f := p.facing()
		var edge := -1.0
		var d := 0.0
		while d < FROM:
			d += 0.03
			if hit(f * d + Vector3(0, 0.4, 0), f * d - Vector3(0, DROP, 0)).is_empty():
				edge = d
				break
		if edge < 0.0:
			return "Stand at an edge and look over it"
		# A gap you could step across is no place for legs, and neither is one with a wall behind it.
		for far: float in [0.15, 0.3, 0.45]:
			if not hit(f * (edge + far) + Vector3(0, 0.4, 0), f * (edge + far) - Vector3(0, DROP, 0)).is_empty():
				return "There is no room for your legs here"
		if not hit(Vector3(0, 0.3, 0), f * (edge + 0.5) + Vector3(0, 0.3, 0)).is_empty():
			return "Something is in the way"
		var move := f * (edge - 0.1)
		_back = -move if edge > 0.35 else -f * 0.3
		p.global_position += move
		return ""

	func end() -> void:
		# Away from the edge, unless something took you off it.
		if p.active and not p.held and not p.is_pinned and p.is_on_floor() and p.floored <= 0.0:
			p.move_and_collide(_back)

	func shaken(force: float) -> void:
		if force > 0.12:
			_alarm = 2.5
			if force > 0.35:
				r.tell("edge", "The whole edge trembles.\nShe is close.")

	func tick(dt: float, _by_key: bool) -> void:
		_alarm -= dt
		_swing = move_toward(_swing, 0.12 if _alarm > 0.0 else 1.0, dt * (4.0 if _alarm > 0.0 else 0.5))
		_time += dt * lerpf(0.5, 1.0, _swing)
		if _alarm <= 0.0:
			r.unwind(PACE * dt)

	func leg(own: OwnBody, k: int) -> Array:
		var knee: Vector3 = own._hip(k) + r.way * own.rig.leg[0] * 0.97 + Vector3(0, 0.03, 0)
		var angle := (0.1 + 0.32 * sin(_time * 2.4 + k * 2.6)) * _swing
		var shin: Vector3 = (Vector3.DOWN * cos(angle) + r.way * sin(angle)).normalized()
		var toes := (r.way + shin * 0.5).normalized()
		return [knee + shin * own.rig.leg[1] * 0.98, Basis.looking_at(toes), r.way + Vector3.UP]


# --- Breathing --------------------------------------------------------------

## Cross-legged, hands on your knees. A ring of light breathes, and you with it: squeeze as
## it grows, let go as it shrinks. The headset can't hear you breathe. Nothing else gives
## back as much of your mind, and it never runs out. The deeper you are in it, the further
## away the world is. The lights around the ring are your mind.
class Calm extends Pose:
	const IN := 4.0
	const OUT := 5.0
	const NEAR := 0.42  # metres from your knees: your own knees are somewhere else than hers
	const GIVES := 6.0  # points of mind a second, once you are deep in it
	const DEEP := 6.0  # seconds of good breathing until you are
	const LOST := 5.0  # and of bad breathing until you are out of it
	const GONE := 10.0  # seconds until you hear nothing but yourself
	const BACK := 2.0  # and until the world is back when you lose it
	const WAKES := 0.7  # so hard a stomp gets through to you even then
	const PULSE := 1.3
	const ON_TOP := 110  # over the dark edges
	const TURN := 1.0  # seconds you may be late when the ring turns
	const SWING := 0.4  # how much your hands must open and close
	const FORGET := 20.0  # seconds; much longer than a breath, or slow hands would count as still
	const LIGHTS := 24
	const LIT := Color("ff5fc4")  # like the bar on your sleeve
	var harmony := 0.0  # 0 to 1
	var _ring: MeshInstance3D
	var _lights: MultiMeshInstance3D
	var _paint := StandardMaterial3D.new()
	var _follow := 0.0
	var _least := 0.0  # how open and how closed your hands were lately
	var _tightest := 0.0
	var _astray := 0.0  # seconds without getting anywhere
	var _away := 0.0
	var _beat := 0.0
	var _good := 0.0  # seconds of this breath that you were with it
	var feet: MindFeet  # what waits in there when little of your mind is left

	func _init() -> void:
		tip = "Rest your hands on your knees\nSqueeze as the ring grows, let go as it shrinks"

	func begin() -> String:
		if not r.room(p.facing() * 0.25, Vector3(0.8, 0.3, 0.5)):
			return "There is no room for your legs here"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.93
		torus.outer_radius = 1.0
		torus.rings = 48
		torus.ring_segments = 6
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.no_depth_test = true
		_paint.render_priority = ON_TOP
		_ring = Toon.mesh(torus, _paint)
		_ring.layers = FaceGoo.HIDDEN  # never blurred either
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		show(_ring)
		_light_up()
		return ""

	func _light_up() -> void:
		var bead := SphereMesh.new()
		bead.radius = 0.014
		bead.height = 0.028
		bead.radial_segments = 8
		bead.rings = 4
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # or it would be drawn before the dark edges
		glow.no_depth_test = true
		glow.render_priority = ON_TOP
		bead.material = glow
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = bead
		many.instance_count = LIGHTS
		for i in LIGHTS:
			# From the top, clockwise.
			var angle := TAU * i / LIGHTS
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sin(angle), cos(angle), 0) * 0.42))
		_lights = MultiMeshInstance3D.new()
		_lights.multimesh = many
		_lights.layers = FaceGoo.HIDDEN
		_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		show(_lights)

	func end() -> void:
		if feet != null:
			feet.queue_free()
		_ring.queue_free()
		_lights.queue_free()
		p.fx.slit = 0.0
		p.sfx.focus = 0.0

	func shows() -> float:
		return 0.7

	## Smells and worries get to you less.
	func shelter() -> float:
		return 1.0 - 0.5 * harmony

	func shaken(force: float) -> void:
		if force > lerpf(0.25, WAKES, _away) and harmony > 0.0:
			harmony = maxf(0.0, harmony - force)
			_away = minf(_away, harmony)
			r.tell("calm", "Her steps shook you.\nKeep breathing.")

	func away() -> float:
		return _away

	func _growing() -> bool:
		return fmod(_time, IN + OUT) < IN

	## How full your lungs should be now, 0 to 1.
	func breath() -> float:
		var t := fmod(_time, IN + OUT)
		return smoothstep(0.0, IN, t) if t < IN else 1.0 - smoothstep(IN, IN + OUT, t)

	func knee(k: int) -> Vector3:
		return joint(OwnBody.SIDES[k] + "LowerLeg", r.way * 0.25 + r.side(k) * 0.35 + Vector3(0, 0.12, 0))

	## Are your hands doing what the ring does? You can follow it closely, or simply close
	## them while it grows and open them while it shrinks.
	func _in_time(dt: float) -> bool:
		_least = minf(_follow, _least + dt / FORGET)
		_tightest = maxf(_follow, _tightest - dt / FORGET)
		if _tightest - _least < SWING:
			return false  # holding still is not breathing
		var t := fmod(_time, IN + OUT)
		var since := t if t < IN else t - IN
		return since < TURN or absf(_follow - breath()) < 0.35 or (_follow > 0.5) == _growing()

	func tick(dt: float, by_key: bool) -> void:
		var grew := _growing()
		_time += dt
		var want := breath()
		var squeeze := 0.0
		var rests := true
		for h in p.hands:
			var on_knee := h.global_position.distance_to(knee(h.index) + Vector3(0, 0.05, 0)) < NEAR
			rests = rests and (on_knee or p.flat)
			squeeze = maxf(squeeze, maxf(h.get_float("grip"), h.get_float("trigger")) if not p.flat else want * float(by_key))
			h.around = 0.12
			if _growing() and harmony > 0.15 and fmod(_time, 0.25) < dt:
				h.buzz(0.05 + 0.1 * want, 0.05)
		_follow = lerpf(_follow, squeeze, minf(1.0, dt * 6.0))
		var with := _in_time(dt) and rests
		harmony = clampf(harmony + (dt / DEEP if with else -dt / LOST), 0.0, 1.0)
		if harmony > 0.15 and not haunted():
			# The way out of the deepest hole is a slow one, and you aren't alone on it.
			r.clear_up(harmony * GIVES * dt * (1.0 if p.mind.share() > MindFeet.LOW else 0.5))
		_help(dt, rests)
		_good += dt * float(with)
		if _growing() and not grew:
			_breathed()
		_away = clampf(_away + (dt / GONE if harmony > 0.15 or with else -dt / BACK), 0.0, 1.0)
		_hear_yourself(dt, grew)
		_draw_in(want)
		_place(want)
		_haunt(dt)

	## Nothing gets better while they are there.
	func haunted() -> bool:
		return feet != null and feet.there()

	## Her feet, in the dark behind your eyelids.
	func _haunt(dt: float) -> void:
		if feet == null:
			if p.mind.share() >= MindFeet.LOW or Talk.her == null or Talk.her.body.rig == null:
				return
			feet = MindFeet.new(p)
			show(feet)
			feet.prepare(Talk.her.body.rig)
		if MindFeet.at_once or feet.dared and feet.there():
			harmony = 0.9
			if MindFeet.at_once and _time < 2.0:
				return  # you are still sitting down
		if feet.tick(dt, harmony, p.mind.share()):
			harmony = 0.0
			_away = 0.0
			p.mind.hurt(MindFeet.HURTS)
			p.sfx.play("squelch", p.head(), 0.0, 0.7)
			for h in p.hands:
				h.buzz(0.7, 0.3)

	## Tells you what is missing.
	func _help(dt: float, rests: bool) -> void:
		_astray = _astray + dt if harmony < 0.15 else 0.0
		if _astray > IN + OUT:
			_astray = 0.0
			p.hinted.emit("Squeeze while the ring grows\nLet go while it shrinks" if rests else "Rest both hands on your knees")

	## A whole breath is over.
	func _breathed() -> void:
		if _good > (IN + OUT) * 0.75 and harmony > 0.15 and p.mind.level < p.mind.most:
			# A little higher with every bit of your mind that is back.
			p.sfx.play("bowl", _ring.global_position, -8.0, lerpf(0.8, 1.2, p.mind.share()))
			r.tell("clearing", "Your mind is clearing.\nThe lights show how much is back.")
		if harmony > 0.15 and p.mind.level >= p.mind.most:
			r.tell("clear", "Your mind is clear.")
		_good = 0.0

	## Your breath and your heart are all that is left.
	func _hear_yourself(dt: float, grew: bool) -> void:
		if _away <= 0.0:
			return
		if _growing() != grew:
			if not p.voice.cry("medout" if grew else "medin", lerpf(-12.0, 0.0, _away)):
				p.sfx.play("exhale" if grew else "inhale", p.head(), lerpf(-14.0, 0.0, _away))
		_beat -= dt
		if _beat <= 0.0:
			_beat = PULSE
			p.sfx.play("heart", p.head(), lerpf(-24.0, -12.0, _away), 0.8)

	## The world goes silent, and you see it through almost closed eyes, which open a little
	## with every breath you take.
	func _draw_in(want: float) -> void:
		p.fx.slit = harmony * (1.0 - 0.08 * want)
		p.sfx.focus = _away

	func _place(want: float) -> void:
		var middle := p.global_position + (r.way * 1.3 + Vector3(0, 0.62, 0)) * r.size()
		_ring.global_position = middle
		_ring.global_basis = Basis(r.way.cross(Vector3.UP), PI / 2.0).scaled(Vector3.ONE * lerpf(0.12, 0.34, want) * r.size())
		_paint.albedo_color = Color(Color("9fb4ff").lerp(Color("ffe28a"), harmony), 0.75 + 0.2 * harmony)
		_lights.global_transform = Transform3D(Basis.looking_at(r.way).scaled(Vector3.ONE * r.size()), middle)
		var lit := p.mind.share() * LIGHTS
		for i in LIGHTS:
			_lights.multimesh.set_instance_color(i, Color("2a2f4a").lerp(LIT, clampf(lit - i, 0.0, 1.0)))

	func leg(own: OwnBody, k: int) -> Array:
		var s := r.size()
		var ankle := r.way * (0.24 + 0.1 * k) * s - r.side(k) * 0.12 * s + Vector3(0, 0.075, 0) * s
		var toes := (-r.side(k) + r.way * 0.35).normalized()
		return [p.global_position + ankle, Basis.looking_at(toes, r.way + Vector3.UP * 0.5), r.side(k) + Vector3.UP * 0.2]


# --- Tidying up -------------------------------------------------------------

## On your heels, combing your hair with your fingers and rubbing dried spit off your clothes.
class Tidy extends Pose:
	const WIPED := 0.3  # of the spit, at most, each time you sit down for it
	var combed := 0.0  # 0 to 1
	var wiped := 0.0
	var _beat := 0.0

	func _init() -> void:
		seat = 0.2
		eyes = Vector2(0.5, 1.05)
		tip = "Run your hands through your hair\nRub your clothes: dried spit comes off a little"

	func begin() -> String:
		return "" if r.room(p.facing() * 0.2, Vector3(0.45, 0.3, 0.5)) else "There is no room for your legs here"

	func shows() -> float:
		return 0.75

	func tick(dt: float, by_key: bool) -> void:
		_beat -= dt
		for h in p.hands:
			var speed := h.velocity.length()
			if h.item != null or not by_key and (speed < 0.12 or speed > 2.0):
				continue
			var near := p.camera.global_transform.affine_inverse() * h.global_position
			if by_key and combed < 1.0 or near.length() < 0.36 and near.y > -0.22 and (near.z > -0.12 or near.y > 0.1):
				combed = minf(1.0, combed + dt / 16.0)
				r.unwind(PACE * 1.2 * dt)
				_brush(h, "hair")
				if combed >= 1.0:
					r.tell("combed", "Not a hair out of place.")
			elif by_key or _on_clothes(h):
				var spit := p.marks.saliva
				if wiped < WIPED and spit > 0.02:
					var off := minf(dt / 30.0, WIPED - wiped)
					wiped += off
					p.marks.saliva = maxf(0.0, spit - off)
					if wiped >= WIPED:
						r.tell("wiped", "That's all that comes off dry.\nThe rest needs time or water.")
				elif p.marks.snot > 0.02 or p.marks.dirt > 0.02:
					r.tell("water", "This only comes off with water.")
				r.unwind(PACE * 0.6 * dt)
				_brush(h, "cloth")

	func _on_clothes(h: Hand) -> bool:
		var chest := joint("neck" if p.own != null and p.own.rig.bones.has("neck") else "head", Vector3(0, 0.6, 0))
		var here := h.global_position
		for k in 2:
			var hip := joint(OwnBody.SIDES[k] + "UpperLeg", r.hip(k))
			var knee := joint(OwnBody.SIDES[k] + "LowerLeg", r.way * 0.4)
			for line: Array in [[chest, hip], [hip, knee]]:
				if here.distance_to(Geometry3D.get_closest_point_to_segment(here, line[0], line[1])) < 0.24:
					return true
		return false

	func _brush(h: Hand, what: String) -> void:
		if _beat > 0.0:
			return
		_beat = 0.4
		h.buzz(0.12, 0.05)
		p.sfx.play("cloth" if what == "cloth" else "wipe", h.global_position, -26.0, 1.4)

	func leg(own: OwnBody, k: int) -> Array:
		var s := r.size()
		var hip := own._hip(k)
		var high := hip.y - p.global_position.y - 0.06 * s
		var thigh := sqrt(maxf(0.01, pow(own.rig.leg[0], 2.0) - high * high))
		var ankle: Vector3 = hip + r.way * (thigh - own.rig.leg[1] * 0.985) - r.side(k) * 0.02 * s
		ankle.y = p.global_position.y + 0.06 * s
		return [ankle, Basis.looking_at((-r.way + Vector3.DOWN * 0.2).normalized(), Vector3.DOWN), r.way + Vector3.DOWN * 0.3]


# --- Against a wall ---------------------------------------------------------

## One foot up, arms crossed, humming. It costs nothing to leave, but she has ears.
class Wall extends Pose:
	const FROM := 0.9  # metres
	const GAP := 0.27  # from the wall to your eyes
	const HUM_EVERY := 2.5
	var humming := false
	var _off := GAP
	var _hum := AudioStreamPlayer3D.new()
	var _next := 1.0
	var _which := 0

	func _init() -> void:
		trunk = Trunk.STAND
		low = false
		fixed = true
		tip = "Cross your arms: hum a tune\nIt calms you, but she might hear it"

	func begin() -> String:
		var best := {}
		var near := INF
		for i in 16:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
			var here := hit(Vector3(0, 1.15, 0), dir * FROM + Vector3(0, 1.15, 0))
			if here.is_empty() or absf(here.normal.y) > 0.1:
				continue
			var gap: float = (here.position - p.global_position).dot(-here.normal)
			var n: Vector3 = here.normal
			if gap < near and not hit(Vector3(0, 0.45, 0), -n * (gap + 0.06) + Vector3(0, 0.45, 0)).is_empty():
				near = gap
				best = here
		if best.is_empty():
			return "There is no wall to lean on"
		var out := Vector3(best.normal.x, 0, best.normal.z).normalized()
		p.move_and_collide(out * (GAP - near))
		_off = (best.position - p.global_position).dot(-out)
		p.turn_to(out)
		r.way = out
		_hum.bus = Sfx.CLOSE
		_hum.unit_size = 1.5
		_hum.volume_db = -14.0
		_hum.pitch_scale = 1.5
		_hum.stream = p.sfx.sounds.hum_b
		show(_hum)
		return ""

	func end() -> void:
		_hum.queue_free()

	func shows() -> float:
		return 0.9

	func shaken(force: float) -> void:
		if force > 0.3:
			_next = 3.0
			_quiet()

	func _quiet() -> void:
		humming = false
		_hum.stop()

	## Each hand by the other elbow.
	func crossed() -> bool:
		var right := r.side(1)
		var mid := p.head() - Vector3(0, 0.38, 0)
		return p.hands.all(func(h: Hand) -> bool: return h.item == null and h.global_position.distance_to(mid) < 0.45) \
			and (at(p.hands[0]) - at(p.hands[1])).dot(right) > 0.04

	func tick(dt: float, by_key: bool) -> void:
		_time += dt
		_next -= dt
		_hum.global_position = p.head() - Vector3(0, 0.1, 0)
		if not (by_key or crossed()):
			if humming:
				_quiet()
				_next = 0.6
			return
		if not humming and _next <= 0.0:
			humming = true
			_next = 0.0
			_hum.play()
		if humming:
			r.unwind(PACE * 1.5 * dt)
			if _next <= 0.0:
				_next = HUM_EVERY
				p.sound("hum", p.global_position, 0.16)

	func leg(own: OwnBody, k: int) -> Array:
		var s := r.size()
		var foot := r.way * (0.02 if k == 0 else 0.0) * s + r.side(k) * 0.08 * s
		if k == 0:
			return [p.global_position + foot + Vector3(0, own.rig.ankle_height, 0), Basis.looking_at(r.way + r.side(0) * 0.15), r.way]
		# Its sole flat against the wall behind you.
		var ankle := r.side(k) * 0.07 * s - r.way * (_off - own.rig.ankle_height - 0.01) + Vector3(0, 0.36 * s, 0)
		return [p.global_position + ankle, Basis.looking_at(Vector3.DOWN, r.way), r.way + r.side(k) * 0.2]
