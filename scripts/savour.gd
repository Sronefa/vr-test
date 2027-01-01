class_name Savour
extends Teasing
## The worse version of the rag. She cleans her feet with your tongue, one spot after another,
## and each of them is something else. You see it coming every time. Afterwards everything
## you eat tastes of it, for good. What stays is in senses.gd.

const WHAT := "savour"
const SAYINGS := ["A rag? No. Today I'm using your tongue.", "Open wide. No, wider. I'll help."]
const THERE := 3.2  # seconds until you are in front of it
const SEES := 2.6  # that she holds you in front of the next spot
const GOES := 0.7
const DRAGS := 7.2  # along it
const AFTER := 1.5
const EACH := SEES + GOES + DRAGS + AFTER
const CHECKS := 4.4  # seconds she holds you up to compare
const SPOTS := ["dust", "hair", "wet", "crumbs", "wet", "grease", "hair", "wet"]
const MISSED := [2, 5]  # the spots you get a second time
const AWAY := 0.3  # layout units from her skin while you look at it
const LONG := 0.8  # layout units of one stripe
const ON_HEEL := 0.55  # her leggings have a band around the arch, so there they are shorter
const SICK := 1.0
const MOUTH := 0.085  # metres from your eyes down to your tongue
const SOUR := 7.0  # seconds of being wiped through what you threw up
const CAUSE := "what was stuck to her sole"
const MANY := {"dust": 80, "hair": 44, "wet": 44, "crumbs": 80, "grease": 40}
const KINDS := {
	"dust": [Color("c9c0b8"), Color("978d86")],
	"hair": [Color("b9aea6"), Color("f4ead2")],
	"wet": [Color("8a7862"), Color("5a4c38")],
	"crumbs": [Color("ecc27a"), Color("b07a3a")],
	"grease": [Color("3a3a34"), Color("57503c")],
}

var n := 0  # the spot you are at, in the order of `_plan`
var foot := 0  # 0 her right one, 1 the other
var sick := 0.0  # 1 and it all comes up again
var threw_up := 0
var squeezed := 0.0
var _plan: Array[Dictionary] = []  # kind, from, to (layout units on her sole), again, push
var _in := 0.0  # seconds at this spot
var _check := -1.0
var _sour := -1.0
var _stuck: Array[Node3D] = []
var _tongue: MeshInstance3D
var _skin: StandardMaterial3D
var _grime := 0.0  # on your tongue
var _gone := -1.0


func acts() -> Array:
	return [WHAT]


func lines(_what: String) -> Array:
	return SAYINGS


func possible(_what: String) -> bool:
	return _f.body.rig != null and _f.dirt > 0.3 and not _p.senses.taste and _p.senses.mask <= 0.0 and _p.senses.lips <= 0.0


func prepare(_what: String) -> void:
	_f.dirt = maxf(_f.dirt, 0.8)
	_p.senses.taste = false
	_p.senses.lips = 0.0
	_p.senses.mask = 0.0


func start(_what: String) -> void:
	super("rag")
	harsh = false
	foot = 0
	sick = 0.0
	threw_up = 0
	squeezed = 0.0
	_grime = 0.0
	_gone = -1.0
	_begin_foot()
	if _tongue == null:
		_make_tongue()


func clear() -> void:
	super()
	for s in _stuck:
		s.queue_free()
	_stuck.clear()
	if _tongue != null:
		_tongue.queue_free()
		_tongue = null
	_p.fx.set_layer("cheeks", 0.0)
	_p.fx.set_layer("sour", 0.0)


## Citlali's, pulled out between two fingertips.
func _make_tongue() -> void:
	_skin = StandardMaterial3D.new()
	_skin.albedo_color = Color("e0737f")
	_skin.roughness = 0.35
	_tongue = Toon.ball(0.017, _skin)
	_tongue.scale = Vector3(1.0, 0.35, 2.3)
	_tongue.position = Vector3(0, -0.071, -0.064)
	_tongue.rotation.x = -0.22
	_tongue.layers = FaceGoo.HIDDEN
	_p.camera.add_child(_tongue)


## Which stripes of her sole you get, from the edge of her heel to the gaps between her toes.
func _begin_foot() -> void:
	n = 0
	_in = 0.0
	_check = -1.0
	_sour = -1.0
	_plan.clear()
	var sole: Footprint.Sole = Footprint.soles[rag]
	var gaps: Array = sole.gaps(SKIN / Kitchen.K) if sole != null else [Vector2(-0.2, -1.7), Vector2(0.1, -1.75), Vector2(0.4, -1.65)]
	var heel := sole.origin.y + sole.length * Footprint.Sole.CELL - 0.5 if sole != null else 1.6
	var row := func(share: float, z: float) -> Vector2:
		var edge := sole.across(z) if sole != null else Vector2(-0.9, 0.9)
		return Vector2(lerpf(edge.x, edge.y, 0.5 + 0.5 * share), z)
	var along := [row.call(0.1, heel), row.call(-0.35, -0.5), Vector2.ZERO, row.call(0.3, -0.45), Vector2.ZERO, row.call(-0.4, heel), row.call(-0.02, -0.5), Vector2.ZERO]
	var wet := 0
	for i in SPOTS.size():
		var from: Vector2 = along[i]
		var to := from + Vector2(0.1, -ON_HEEL if from.y > 0.0 else -LONG)
		var push := false
		if SPOTS[i] == "wet":
			var gap: Vector2 = gaps[(wet + foot) % gaps.size()]
			wet += 1
			from = gap + Vector2(0, 0.55)
			to = gap
			push = true
		_plan.append({kind = SPOTS[i], from = from, to = to, again = false, push = push})
		if i in MISSED:
			_plan.append({kind = SPOTS[i], from = from, to = to, again = true, push = push})
	for s in _stuck:
		s.queue_free()
	_stuck.clear()
	for i in _plan.size():
		_stuck.append(_dirt(_plan[i]))


## What lies on that stripe, as it sticks to her skin. You will know each crumb of it.
func _dirt(spot: Dictionary) -> Node3D:
	var all := Node3D.new()
	_c.add_child(all)
	all.visible = false
	if spot.again:
		return all
	var look: Array = KINDS[spot.kind]
	var mats: Array[StandardMaterial3D] = []
	for c: Color in look:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		if spot.kind in ["wet", "grease"]:
			m.roughness = 0.1
			m.emission_enabled = true
			m.emission = c * 0.5
		else:
			m.emission_enabled = true
			m.emission = c * 0.3
		mats.append(m)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7 + n + _stuck.size() * 13 + foot * 101
	for i: int in MANY[spot.kind]:
		var bit: MeshInstance3D
		var thin: bool = spot.kind == "hair" and i % 3 != 0 or spot.kind == "dust" and i % 4 == 0
		if thin:
			bit = Toon.cylinder(0.004, dice.randf_range(0.16, 0.42), mats[1 if spot.kind == "hair" else 0], 0.002)
			bit.rotation = Vector3(PI / 2.0 + dice.randf_range(-0.1, 0.1), dice.randf() * TAU, 0)
		else:
			bit = Toon.ball(dice.randf_range(0.007, 0.024), mats[i % 2])
			bit.scale = Vector3(dice.randf_range(0.8, 1.5), {"wet": 0.35, "grease": 0.25}.get(spot.kind, 0.7), dice.randf_range(0.8, 1.4))
			bit.rotation.y = dice.randf() * TAU
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.set_meta("share", (i + dice.randf()) / float(MANY[spot.kind]))
		bit.set_meta("off", Vector2(dice.randfn(0.0, 0.045), dice.randfn(0.0, 0.02)))
		all.add_child(bit)
	return all


## Follows her foot, and what your tongue has gone over is gone.
func _lay_dirt(i: int, licked: float) -> void:
	var spot := _plan[i]
	var all := _stuck[i]
	all.visible = true
	var lay: Basis = _f.body.foot_lay[rag]
	all.global_basis = lay.orthonormalized()
	# Where your mouth is while your eyes go along the stripe.
	var down := lay.inverse() * (_p.camera.global_basis.orthonormalized() * Vector3(0, -MOUTH, 0)) / Kitchen.K
	for bit: Node3D in all.get_children():
		var share: float = bit.get_meta("share")
		var off: Vector2 = bit.get_meta("off")
		var on: Vector2 = spot.from.lerp(spot.to, share) + Vector2(down.x, down.z) + off
		var sole: Footprint.Sole = Footprint.soles[rag]
		var low := sole.under(on.x, on.y) if sole != null else 0.0
		bit.visible = share > licked and low < INF
		if bit.visible:
			bit.global_position = _on_sole(on.x, low - 0.002, on.y)


func run(_what: String, dt: float) -> void:
	var hand := _c.visit
	if hand == null:
		return
	if _other >= 0.0 and _other < SWAP:
		for s in _stuck:
			s.visible = false
		_swap_feet(hand, dt)
		if _other >= SWAP:
			foot = 1
			_begin_foot()
			_was = hand.head_now()
		return
	var t := _c.time - _lap
	if t - dt <= 0.0:
		_was = hand.head_now()
		_deep = -AWAY
	_sit_over(dt, true, smoothstep(0.0, THERE, t))
	hand.aside = turn_for(rag) * (smoothstep(0.0, THERE * 0.9, t) if foot == 0 else 1.0)
	# She has your cheeks between two fingertips. The more you push, the harder she holds them.
	var pushes := clampf((_p.hand_speed() - 0.6) / 1.6, 0.0, 1.0)
	squeezed = move_toward(squeezed, pushes, dt * (1.6 if pushes > squeezed else 0.35))
	_p.fx.set_layer("cheeks", 0.16 + 0.3 * squeezed, Color(0.16, 0.02, 0.03))
	if squeezed > 0.5 and int(_c.time / 0.8) != int((_c.time - dt) / 0.8):
		_game.sfx.play("strain", _p.head(), -2.0, 0.9)
		_p.health.damage(BodyHealth.Part.HEAD, minf(1.6 * squeezed, _p.health.hp[BodyHealth.Part.HEAD] - 6.0), "her fingertips, in your cheeks")
		_shake(0.9, 0.3)
		if _f.quiet(2.0):
			_f.say(Talk.pick("savour pushes"), 3.0)
	_f.body.grasp_thumb = 1.0 - smoothstep(0.55, 0.95, smoothstep(0.0, THERE, t))
	if t < THERE:
		var going := smoothstep(0.0, THERE, t)
		hand.put_head(_was.lerp(_over(_plan[0], 0.0, -AWAY), going) + Vector3(0, sin(going * PI) * 0.8 * Kitchen.K, 0))
		_lay_dirt(0, 0.0)
		return
	if _gone >= 0.0:
		_go_out(hand, dt)
	elif _sour >= 0.0:
		_wipe_it_up(hand, dt)
	elif _check >= 0.0:
		_compare(hand, dt)
	else:
		_taste(hand, dt)
	_tongue.position.z = -0.064 - 0.006 * sin(_c.time * 2.1)
	_skin.albedo_color = Color("e0737f").lerp(Color("59483c"), _grime * 0.85)


func _shake(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


## Where your eyes are, that far along a stripe, and that deep in it.
func _over(spot: Dictionary, share: float, deep: float) -> Vector3:
	var at: Vector2 = spot.from.lerp(spot.to, share)
	return _on_sole(at.x, _under(at.x, at.y) + deep, at.y)


func _taste(hand: InHand, dt: float) -> void:
	_in += dt
	var spot := _plan[n]
	var t := _in
	var comes := smoothstep(SEES, SEES + GOES, t)
	var leaves := smoothstep(SEES + GOES + DRAGS, EACH, t)
	var share := clampf((t - SEES - GOES) / DRAGS, 0.0, 1.0)
	# In short pulls, with her whole arm.
	share = clampf(share + 0.035 * sin(share * TAU * 4.0), 0.0, 1.0)
	var on := comes * (1.0 - leaves)
	var want := -AWAY * (1.0 - on)
	_deep = lerpf(_deep, want, minf(1.0, dt * 14.0))
	# Over to the next one in one calm swing.
	hand.bring(_over(spot, share, _deep) + _jerk() * on, dt, lerpf(4.0, 11.0, smoothstep(0.6, SEES, t)))
	_lay_dirt(n, share if on > 0.5 or leaves > 0.0 else 0.0)
	_f.body.toe_grip[rag] = (0.45 + 0.4 * sin(_c.time * 3.0)) * on * float(spot.push) + 0.12 * sin(_c.time * 2.0)
	_p.fx.set_layer("shadow", 0.22 * on)
	_game.sfx.muffle(0.35 * on)
	if t - dt <= 0.0 and not spot.again and (n < 2 or _f.quiet(0.5)):
		_f.say(Talk.pick("savour " + spot.kind), 3.5)
	if t >= SEES + GOES and t - dt < SEES + GOES:
		_game.sfx.play("lick", _p.head(), 2.0, 0.7)
		_game.sfx.play("squelch" if spot.push else "foot_rag", _p.head(), 0.0, 0.9)
		_shake(0.8, 0.4)
	if on > 0.8:
		_grime = minf(1.0, _grime + dt * 0.05)
		_p.mind.hurt(1.5 * dt)
		if int(t / 0.85) != int((t - dt) / 0.85):
			_game.sfx.play(["lick", "foot_rag", "lick", "squelch"].pick_random(), _p.head(), -1.0, Sfx.vary(0.65, 0.95))
			_shake(0.4, 0.2)
			_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.05))
			_c.washed.append(_mouth())
			if _c.washed.size() > 12:
				_c.washed.pop_front()
			if _f.body.rig != null:
				_f.body.rig.wash(_c.washed)
	if t >= SEES + GOES + DRAGS * 0.8 and t - dt < SEES + GOES + DRAGS * 0.8:
		_retch(spot.kind)
	if t < EACH:
		return
	_stuck[n].visible = false
	_in = 0.0
	if sick >= SICK:
		sick = 0.35
		threw_up += 1
		_sour = 0.0
		return
	if n + 1 < _plan.size() and _plan[n + 1].again:
		_check = 0.0
		return
	_go_on()


## Your mouth, and how wide the clean stripe is that it leaves.
func _mouth() -> Vector4:
	var at := _p.head() + _p.camera.global_basis.orthonormalized() * Vector3(0, -MOUTH, -0.1)
	return Vector4(at.x, at.y, at.z, 0.42)


func _jerk() -> Vector3:
	return Vector3(0, 0.006 * sin(_c.time * 23.0), 0.005 * sin(_c.time * 17.0)) * (0.4 + squeezed)


## Each of them comes back up in its own way.
func _retch(kind: String) -> void:
	_p.needs.level.water = maxf(_p.needs.level.water, 12.0)  # she wants you to last until the end
	_p.needs.level.food = maxf(_p.needs.level.food, 8.0)
	sick += {"dust": 0.16, "hair": 0.3, "wet": 0.4, "crumbs": 0.2, "grease": 0.34}[kind]
	_p.mind.hurt(3.0)
	_p.needs.level.water = maxf(0.0, _p.needs.level.water - 1.5)
	match kind:
		"dust":
			_p.voice.cry("cough")
			_game.sfx.play("gag", _p.head(), -8.0, 1.25)
		"hair":
			if not _p.voice.cry("gag"):
				_game.sfx.play("gag", _p.head(), -2.0, 1.1)
		"wet":
			if not _p.voice.cry("gag"):
				_game.sfx.play("gag", _p.head(), 0.0, 0.85)
			_game.sfx.play("gulp", _p.head(), -3.0, 1.2)
		"crumbs":
			_game.sfx.play("chew", _p.head(), 0.0, 1.3)
			_p.voice.cry("groan")
		_:
			_p.voice.cry("groan")
			_game.sfx.play("gag", _p.head(), -4.0, 0.95)
	_p.fx.set_layer("sour", 0.0)
	_shake(0.7, 0.4)


func _go_on() -> void:
	n += 1
	_in = 0.0
	if n < _plan.size():
		return
	n = _plan.size() - 1
	if foot == 0:
		_other = 0.0
		_was = _c.visit.head_now()
		_f.dirt *= 0.75
		_grime *= 0.6
		_f.say(Talk.pick("savour other"), 4.0)
	else:
		_gone = 0.0
		_f.dirt *= 0.75
		_f.say(Talk.pick("savour over"), 5.0)


## Up in front of it, the clean stripe next to the rest. And then the same spot again.
func _compare(hand: InHand, dt: float) -> void:
	_check += dt
	var up := smoothstep(0.0, 0.9, _check) * (1.0 - smoothstep(CHECKS - 0.8, CHECKS, _check))
	var spot := _plan[n]
	_deep = lerpf(_deep, -AWAY, minf(1.0, dt * 6.0))
	hand.bring(_over(spot, 0.6, _deep).lerp(_show_spot(), 0.72 * up), dt, 6.0)
	_p.fx.set_layer("shadow", 0.0)
	_game.sfx.muffle(0.0)
	_f.body.toe_grip[rag] = up * (0.5 + 0.5 * sin(_c.time * 2.4))
	if _check - dt < 0.7 and _check >= 0.7:
		_f.say(Talk.pick("savour missed"), 3.5)
	if _check >= CHECKS:
		_check = -1.0
		_go_on()


## It all comes up, on her toes. She has something to wipe that with.
func _wipe_it_up(hand: InHand, dt: float) -> void:
	var before := _sour
	_sour += dt
	var spot := _plan[n]
	var t := _sour
	if before == 0.0:
		if not _p.voice.cry("gag", 3.0):
			_game.sfx.play("gag", _p.head(), 3.0, 0.8)
		_game.sfx.play("splat", _p.head(), 2.0, 0.75)
		_p.goo.splat("saliva", 0.3)
		_p.needs.level.food = maxf(0.0, _p.needs.level.food - 18.0)
		_p.needs.level.water = maxf(0.0, _p.needs.level.water - 12.0)
		_shake(1.0, 0.8)
		_f.past.note("threw_up")
	if t >= 1.0 and before < 1.0:
		_f.cut_in(Talk.pick("savour sour"), 4.0)
	_p.fx.set_layer("sour", 0.3 * smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(SOUR - 1.0, SOUR, t)), Color(0.3, 0.3, 0.06))
	var on := smoothstep(1.6, 2.4, t) * (1.0 - smoothstep(SOUR - 0.7, SOUR, t))
	_deep = lerpf(_deep, -AWAY * (1.0 - on), minf(1.0, dt * 12.0))
	hand.bring(_over(spot, 0.5 + 0.5 * sin(t * 3.4), _deep) + _jerk() * on, dt, 11.0)
	if on > 0.7 and int(t / 0.6) != int(before / 0.6):
		_game.sfx.play(["squelch", "lick"].pick_random(), _p.head(), 1.0, Sfx.vary(0.6, 0.8))
		_p.goo.splat("saliva", 0.08)
		_p.mind.hurt(2.5)
		_shake(0.7, 0.3)
	if t >= SOUR:
		_sour = -1.0
		_p.goo.clean()  # most of it is back on her foot, and the rest in your hair
		_p.fx.set_layer("sour", 0.0)
		if n + 1 < _plan.size() and _plan[n + 1].again:
			_check = 0.0
		else:
			_go_on()


## She keeps you there, and you stop noticing.
func _go_out(hand: InHand, dt: float) -> void:
	var before := _gone
	_gone += dt
	var gone := smoothstep(0.0, SINKS, _gone)
	_deep = lerpf(_deep, 0.0, minf(1.0, dt * 5.0))
	hand.bring(_over(_plan[-1], 0.5 + 0.4 * sin(_gone * 1.3) * (1.0 - gone), _deep), dt, 6.0)
	_p.fx.set_layer("smell", gone * 0.7, Color(0.3, 0.26, 0.08))
	_game.sfx.muffle(gone * 0.85)
	if before == 0.0:
		_p.senses.taste = true
		_f.past.note("tasted_her")
	if int(_gone / 1.4) != int(before / 1.4):
		_game.sfx.play("lick", _p.head(), lerpf(-3.0, -12.0, gone), 0.6)
	if _gone >= SINKS:
		_game.faint("")
