class_name Enthralled
extends RefCounted
## After the last blackout, for those she doesn't finish off. She makes you ready and sews you
## to the insole of her everyday boot, and from then on her foot comes in every morning. Nothing
## here can be won, escaped or waited out: it goes on until the player lets go of it.
##
## The preparation is never dark and leaves nothing out. After it you are only awake while her
## foot is in the boot, and on the days she takes you out of it, see rip_outs.gd. What she has
## taken stays gone, and all of it is saved, so that it goes on where you left it.
##
## Your view belongs to you all the time. The boot, the foot and the insole move around it.

static var SAVE := "user://insole.cfg"
static var fate := ""  # "insole" or "execution", for tests and the action list. Else it is luck
const INSOLE := 0.15  # how often it is this, and not an execution
const DARK := 7.0  # seconds of nothing before you wake on her table
const NIGHT := 3.6  # and between two days
const HOLD := 1.5
const TEETH := 28
const ARM_BITES := 3
const STEP := 1.75  # seconds from one step of that foot to the next
const LANDS := 0.56  # share of it that her weight is on you
const LIFTS := 0.11  # metres her foot goes up in between, in there
const CHOKES := 3  # steps without a breath
const BENT := 0.62  # how far she bends over the counter
const MIST := Color(0.42, 0.5, 0.2)
const DIM := Color(0.06, 0.01, 0.02)
const RIPS := ["rag", "chew", "stuffing", "wash", "clippers", "polish", "tongue", "ribs"]
const ALONG := 3  # days from one of those to the next
const GROWN := 17  # from this day on she needs no thread any more
const ASIDE := Vector3(2.75, 0.0, 0)  # metres from the insole to where she puts you down beside it
const BOOT_AT := Vector3(3.9, 0, 0)  # layout units from the insole to where the boot stands on the counter
const RIM := 6.6  # layout units over the insole, clear of the top of the boot
const OVER := Vector3(0.0, 2.9, 3.1)  # from your eyes to hers, in layout units
const HIGH := Vector3(0.0, 9.5, 7.5)  # and when she needs room for the boot
const PARTS := ["teeth", "arms", "needle", "try", "day"]

const COUNTS := ["One.", "Two.", "Three.", "Four.", "Five.", "Six.", "Seven.", "Eight.", "Nine.", "Ten.", "Eleven.", "Twelve.", "Thirteen.", "Fourteen.", "Fifteen.",
	"Sixteen.", "Seventeen.", "Eighteen.", "Nineteen.", "Twenty.", "Twenty-one.", "Twenty-two.", "Twenty-three.", "Twenty-four.", "Twenty-five.", "Twenty-six.", "Twenty-seven.", "Twenty-eight. All of them."]
const HERS := {
	"open": ["Open up. You won't need these any more."],
	"broke": ["Oh. It broke. I'll have to go back in for the rest."],
	"helps": ["You're opening by yourself now. Good."],
	"arms": ["You won't need these either."],
	"bone": ["There's the bone. Hold still. I want to hear this."],
	"other": ["Now the other one."],
	"sew": ["This goes right through. Look at it."],
	"rethread": ["Halfway. I need more thread."],
	"ears": ["And your ears. So you always look up at me."],
	"bump": ["Something's sticking out. There."],
	"try": ["Oh. That's comfortable."],
	"grown": ["No thread today. You stay where I put you, don't you?", "Look. You've grown in."],
}
const THOUGHTS := ["She's here. She's here again.", "It smells like home.", "You can't remember why you ran.", "There is no better place than this.", "You hope she walks a long way today.",
	"You wait for her foot like others wait for the sun.", "It was never cold outside. Was there an outside?", "You are useful. You are so useful.", "There was a door once. You would not go through it.",
	"Somebody used to call you by a name.", "You had a friend. She had a face.", "You try to hold on to her toes. You have no hands for that.", "Your mouth is full. You swallow it. It tastes of her.", "Heavier. Please. Heavier."]
## Where her day takes her, what it sounds like, and what you hear of it.
const PLACES := {
	"café": {loop = "crowd", now = "cups", lines = ["No, I've been sleeping so well lately.", "Oh, these? I've had them for years. They only got comfortable this week.", "Can I have another one? With cinnamon.", "She said WHAT? Hahaha!", "My feet never hurt any more. I don't know why."]},
	"tram": {loop = "tram", now = "leather", lines = ["Is this seat free?", "Two more stops.", "Sorry, was that your foot?", "I'm standing. I like standing now."]},
	"shop": {loop = "crowd", now = "cups", lines = ["Do we still have milk?", "Excuse me. Where are the plasters?", "Just these socks, thank you. Actually, no. I don't wear any.", "The queue is so long. Good thing I have soft shoes."]},
	"park": {loop = "street", now = "leather", lines = ["Let's go once more around the lake.", "Ew, mud. Good thing these are my old boots.", "Look, a dog! Hello, you!", "I could walk for hours."]},
	"office": {loop = "crowd", now = "leather", lines = ["I've read it. I think so, too.", "Sorry, my foot fell asleep.", "Is it lunch yet?", "Mhm. Mhm. No, go on, I'm listening."]},
	"cinema": {loop = "tv_talk", now = "cups", lines = ["Shh. It's starting.", "I knew it was her.", "Pass me the popcorn.", "This part is so sad."]},
}
## What is gone from your head, one after the other. Her name isn't in it.
const FORGOTTEN := ["door", "outside", "friend", "name", "sun", "face", "hands", "home", "ran", "cold", "others", "people", "place", "smells", "you", "remember", "mouth", "wait", "there", "better", "day", "walks", "was", "is"]

var day := 1
var held := 0.0  # how long the player has been letting go
var breaths := 0
var missed := 0  # steps in a row without one
var teeth := 0  # that are out
var broken := [false, false]  # your arms
var sewn := false
var taken := {}  # what she has done to you for good: tongue, stuffed, ribs, cut
var bag: Array = []  # of RIPS, that are still to come before one comes back
var s: Insole
var press: SolePress
var hand: InHand
var c: Captivity
var _game: Node3D
var _p: Player
var _f: Friend
var _steps: Array = []
var _now := ""
var _t := 0.0
var _off := Vector3.ZERO  # of where you are, in the insole's own space
var _eyes := Vector3.ZERO  # and of where your head lies
var _lay := Vector3.ZERO  # where her foot rests, in there
var _n := -1
var _due := 0.0
var _limp := [Vector3.ZERO, Vector3.ZERO]  # how your useless arms swing
var _limp_speed := [Vector3.ZERO, Vector3.ZERO]
var _stand := {}  # how she bends over the table
var _place := ""
var _said := 0
var _told := {}
var _breathed := false
var _squeezing := [true, true]
var _away := 0  # hours since you were here last
var _skips := 0  # days that are missing
var _rip: RipOuts
var _holes: Array = []  # where the needle goes in, one after the other
var _loop: AudioStreamPlayer
var _maw: Maw
var _from := Transform3D.IDENTITY
var _lift := Vector3.ZERO  # from the insole to you, once she has had you off it. In metres
var asleep := false  # your arms don't listen to you
var _immortal := false
var _own_captivity := false
var _loose_for := 0  # ticks until they are made
var _only := ""  # the one part that is tried out from the action list


func _init(game: Node3D, _place_: String, part := "") -> void:
	_game = game
	_p = game.player
	_f = game.friend
	press = SolePress.new(_p, _f)
	bag = RIPS.duplicate()
	bag.shuffle()
	_only = part
	match part:
		"": _steps = ["wake", "teeth", "arms", "needle", "into it", "try", "dark"]
		"saved": _steps = ["dark"]
		"teeth": _steps = ["teeth", "arms", "needle", "into it", "try", "dark"]
		"arms": _steps = ["arms", "needle", "into it", "try", "dark"]
		"needle": _steps = ["needle", "into it", "try", "dark"]
		"try": _steps = ["into it", "try", "dark"]
		"day", "kit": _steps = ["dark"]
		_:  # one of RIPS
			day = 2
			_steps = _rip_out(part)
	if part not in ["", "teeth", "kit"]:
		teeth = TEETH
	if part not in ["", "teeth", "arms", "kit"]:
		_break_arm(0)
		_break_arm(1)


## Everything as it was before her.
func stop() -> void:
	if _loop != null:
		_loop.queue_free()
		_loop = null
	if _rip != null:
		_rip.clear()
		_rip = null
	press.clear()
	if hand != null:
		hand.let_go()
		hand = null
	if s != null:
		s.queue_free()
		s = null
	if _own_captivity and is_instance_valid(c):
		_game.captivity = null
		c.queue_free()
	c = null
	_p.health.endless = _immortal
	_p.wrapped_in = ""
	_p.spin = Basis.IDENTITY
	for h in _p.hands:
		h.trapped = null
	if _p.own != null:
		_p.own.cut = 0.0
	_f.visible = true
	_f.body.foot_lay = [null, null]
	_f.body.grasp = null
	_f.body.reach_point = null
	_f.body.probe = null
	_f.body.probe_one = false
	_f.body.chewing = false
	_f.body.gape = 0.0
	_f.body.toe_grip = [0.0, 0.0]
	_f.lean(Vector2.ZERO, 0.0, true)


## True once the player has let go.
func run(dt: float, letting_go: bool) -> bool:
	held = held + dt if letting_go else 0.0
	if s == null:
		_set_up()
	if _now == "":
		_next()
	_t += dt
	if _do(_now, dt) and not letting_go:
		_next()
	_p.fx.set_layer("letting go", 0.96 * held / HOLD)
	return held >= HOLD


func _set_up() -> void:
	s = Insole.new()
	_game.add_child(s)
	s.visible = false
	_boot_home = s.boot.transform
	var sole: Footprint.Sole = Footprint.soles[1]
	var ahead := Insole.TIPS - (sole.origin.y if sole != null else -2.4)
	_lay = Vector3(0, 0, ahead) * Kitchen.K
	var on := sole.crease if sole != null else Vector2(0, -1.7)
	_eyes = _lay + Vector3(on.x, 0, on.y) * Kitchen.K
	for h in _p.hands:
		h.drop(Vector3.ZERO)
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f.away = false
	_f.visible = true
	_f._set_state(Friend.State.IDLE)
	_p.limp = false
	_p.active = false
	_p.is_pinned = true
	# You are not allowed to die in here.
	_immortal = _p.health.endless
	_p.health.endless = true
	# Her hands and her mouth belong to what keeps you.
	c = _game.captivity
	_own_captivity = c == null
	if c == null:
		c = Captivity.new(_game)
		c.place = "hand"
		_game.captivity = c
		_game.add_child(c)
	_f.knows = true


var _boot_home := Transform3D.IDENTITY


## Her table, her tools and her boot for another scene than this one. `stop` puts them away.
static func kit(game: Node3D) -> Enthralled:
	var out := Enthralled.new(game, "", "kit")
	out.broken = [false, false]
	out.teeth = 0
	out._set_up()
	out._rip = RipOuts.new(out, game)
	for k in 2:
		var part := BodyHealth.Part.L_ARM + k
		out.broken[k] = game.player.health.ruined[part] and not game.player.health.gone[part]
	return out


func tick(dt: float) -> void:
	_t += dt
	_rip._t += dt


## On your back on the bare floor of the hall, and she stands over you.
func on_floor() -> void:
	s.visible = false
	s.put_away()
	_let_go_of_you()
	_game.kitchen.push_aside(false)
	_game.kitchen.spare_jar.away(false)
	lie(Transform3D(Basis.IDENTITY, Captivity.EXIT * Kitchen.K + Vector3(0, 0.03, 0)))
	_f.lean(Vector2.ZERO, 0.0, true)
	_f.body.grasp = null
	_f.body.grasp_above = false
	var foot := s.to_global(_lay)
	_f.stage(foot * Vector3(1, 0, 1) - Vector3(1.9, 0, 0) * Kitchen.K, foot + Vector3(0, 20, -30) * Kitchen.K, 0.0)
	_f.body.feet[0] = _f.body.ground - Vector3(2.4, 0, 0) * Kitchen.K
	_f.body.settle()


## Her foot over you there: `to` is how far it is moved from where its toes lie on your face,
## and y how high it is over you. In metres.
func foot_at(to: Vector3, roll := 0.0) -> void:
	press.fresh()
	var at := Transform3D(s.global_basis * Basis(Vector3.BACK, roll), s.to_global(_lay) + to)
	press.put(1, at)
	_f.body.foot_yaw[1] = 0.0
	press.spare_you(Vector3.UP, SolePress.DEEP, SolePress.EYES, [1])
	press.glow = Vector4(head().x, head().y - 0.1, head().z + 0.25, 1.6)
	press.send()
	_p.close_up = 1.5
	_f.body.look_at_point = head()


func _next() -> void:
	_t = 0.0
	_n = -1
	_due = 0.0
	_said = 0
	_told.clear()
	if _steps.is_empty():
		_plan_day()
	_now = _steps.pop_front()
	_begin(_now)


func _begin(what: String) -> void:
	match what:
		"wake", "dark":
			_p.fx.blackout = 1.0
			_sound_around("")
		"teeth":
			_on_table(false)
			_her("open")
		"arms":
			_her("arms")
		"needle":
			_on_table(true)
			_plan_holes(22)
		"into it":
			if not sewn and _only == "try":
				_on_table(true)
				_sew_all()
			_boot_beside()
		"try", "test":
			_in_boot(false)
		"in":
			_in_boot()
		"walk", "walk on":
			missed = 0
		"place":
			var left: Array = PLACES.keys().filter(func(p: String) -> bool: return p != _place)
			_place = left[randi() % left.size()]
			_sound_around(PLACES[_place].loop)
		"out":
			_sound_around("")
		_:
			if what in RipOuts.STEPS or what in RIPS:
				if _rip == null:
					_rip = RipOuts.new(self, _game)
				_rip.begin(what)


func _do(what: String, dt: float) -> bool:
	_squeeze_hands()
	if _loose_for > 0:
		_sew_soon()
	match what:
		"wake": return _wake(dt)
		"dark": return _dark(dt)
		"teeth": return _pull_teeth(dt)
		"arms": return _bite_arms(dt)
		"needle": return _sew(dt)
		"into it": return _carry(dt, false)
		"out of it": return _carry(dt, true)
		"try": return _first_steps(dt, "try")
		"test": return _first_steps(dt, "No. There's another one.")
		"in": return _comes_in(dt)
		"walk": return _walk(dt, 24)
		"walk on": return _walk(dt, 13)
		"place": return _sit_there(dt)
		"out": return _goes_out(dt)
	if what in RipOuts.STEPS or what in RIPS:
		return _rip.run(what, dt)
	return true


# --- Small things ---------------------------------------------------------

func _at(t: float, dt: float) -> bool:
	return _t >= t and _t - dt < t


func once(what: String) -> bool:
	if _told.has(what):
		return false
	_told[what] = true
	return true


func sound(what: String, loud := 0.0, low := 0.92, high := 1.08, at := Vector3.INF) -> void:
	_game.sfx.play(what, _p.head() if at == Vector3.INF else at, loud, Sfx.vary(low, high))


func buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


func _her(what: String) -> void:
	say((HERS[what] as Array).pick_random())


## To your face.
func say(text: String, seconds := 3.0) -> void:
	_f.cut_in(text, seconds)


## Far above you, through skin and leather.
func _above(text: String) -> void:
	_f.voice.tell(text)
	_game.hint("\"%s\"" % text, 4.5)


## What goes through your head, without the words you have lost.
func think(text: String) -> void:
	_game.hint(forget(text), 5.0)


func forget(text: String) -> String:
	var gone := clampi((day - 4) / 2, 0, FORGOTTEN.size())
	var out := text
	for word: String in FORGOTTEN.slice(0, gone):
		var find := RegEx.create_from_string("(?i)\\b%s\\b" % word)
		out = find.sub(out, "...", true)
	return _f.body.who.title.split(" ")[0] + "." if gone >= FORGOTTEN.size() else out


func cry(kind: String) -> void:
	if not _p.voice.cry(kind) and kind in ["gag", "groan"]:
		sound(kind, -2.0)


## A loop that is only there in this ending.
func _sound_around(what: String, loud := -10.0) -> void:
	if _loop == null:
		_loop = AudioStreamPlayer.new()
		_loop.bus = &"World"
		_game.add_child(_loop)
	_loop.stop()
	if what != "" and _game.sfx.sounds.has(what):
		_loop.stream = _game.sfx.sounds[what]
		_loop.volume_db = loud
		_loop.play()


func head() -> Vector3:
	return _p.head()


## In the insole's own space, `side` to your right, `down` from your eyes to your feet.
func beside(side: float, high: float, down: float) -> Vector3:
	return s.to_global(_eyes + _lift + Vector3(-side, high, down))


# --- Where you lie --------------------------------------------------------

## On your back with your head where her toes go. From here you go where the insole goes.
func lie(at: Transform3D) -> void:
	s.global_transform = at
	_lift = Vector3.ZERO
	_p.held = false
	var feet := at.basis.z
	_p.put(s.to_global(_eyes), atan2(-feet.x, -feet.z))
	_p.active = false
	_p.limp = false
	_p.is_pinned = true
	_p.lie_back(feet)
	_p.fx.blackout = 0.0
	_p._turning = false
	_p._blink = 0.0
	var aside := (_p.head() - _p.global_position) * Vector3(1, 0, 1)
	_off = s.to_local(s.to_global(_eyes) - aside)
	ride()


func ride() -> void:
	_p.global_position = s.to_global(_off + _lift)
	_p.is_pinned = true


## Your arms: sewn down, hanging from you, or still yours.
func arms(dt: float) -> void:
	for k in 2:
		var h := _p.hands[k]
		if not broken[k] and not asleep:
			h.trapped = null
			continue
		var side := 1.0 if k == 1 else -1.0
		if sewn or asleep:
			h.trapped = beside(side * 0.24, 0.05, 0.58)
			continue
		# What you do with the controller only makes it swing.
		var pull: Vector3 = h.velocity * 0.9 - _limp[k] * 26.0 - _limp_speed[k] * 2.2
		_limp_speed[k] = (_limp_speed[k] + pull * dt).limit_length(2.0)
		_limp[k] = (_limp[k] + _limp_speed[k] * dt).limit_length(0.16)
		if _p.held:
			var line: PackedVector3Array = _p.body_points()[BodyHealth.Part.L_ARM + k]
			h.trapped = line[0] + Vector3.DOWN * 0.58 + _limp[k]
		else:
			h.trapped = beside(side * 0.42, 0.04, 0.42) + _limp[k] * Vector3(1, 0, 1)


func _break_arm(k: int) -> void:
	broken[k] = true
	var part := BodyHealth.Part.L_ARM + k
	_p.health.fractured[part] = true
	_p.health.ruined[part] = true
	_p.health.hp[part] = 0.0
	_p.health.wounded[part] = true


func table() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Kitchen.DOLLHOUSE + Vector3(0, 0.055 * Kitchen.K, 0.35 * Kitchen.K) - Vector3(_eyes.x, 0, _eyes.z))


func in_hall() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Captivity.EXIT * Kitchen.K + Vector3(0, Insole.TOP * Kitchen.K, 0))


## On the kitchen counter under a lamp, and she bends over you.
func _on_table(with_insole: bool) -> void:
	_let_go_of_you()
	_game.kitchen.push_aside(true)
	_game.kitchen.spare_jar.away(true)
	s.visible = true
	s.boot.visible = false
	s.pad.visible = with_insole
	lie(table())
	s.lamp.visible = true
	s.lamp.global_position = head() + Vector3(-1.5, 4.9, 1.2) * Kitchen.K
	_p.wrapped_in = ""
	_p.fx.blackout = 0.0
	_game.sfx.muffle(0.0)
	s.boot.top_level = false
	s.boot.transform = _boot_home
	s.pad.scale.z = 1.0
	s.pad.position.z = 0.0
	bend_over(OVER)


func _let_go_of_you() -> void:
	if hand != null:
		hand.let_go()
		hand = null
	if _maw != null:
		_maw.close()
		_maw.queue_free()
		_maw = null
	_p.one_leg = -1
	_p.legs_up = 0.0


## She stands at the counter with her eyes there, in layout units from yours.
func bend_over(from: Vector3) -> void:
	_f.body.foot_lay = [null, null]
	_f.body.toes_still = [false, false]
	_f.body.grasp = null
	_know_stand(from)
	_f.stage(_stand[from][0], head(), 0.0)
	_f.lean(Vector2(BENT, _stand[from][1]), 0.0, true)
	_f.body.settle()


## How and where she stands for that, tried out once.
func _know_stand(from: Vector3) -> void:
	var want := head() + from * Kitchen.K
	if not _stand.has(from):
		var at := Vector3(want.x, 0, want.z + 4.0 * Kitchen.K)
		var squat := 1.0
		for i in 16 if _f.body.rig != null else 0:  # the simple one only moves later
			_f.stage(at, head(), 0.0)
			_f.lean(Vector2(BENT, squat), 0.0, true)
			_f.body.settle()
			var off := want - _f.body.eye()
			at += off * Vector3(1, 0, 1)
			squat = clampf(squat - off.y / Kitchen.K * 0.7, 0.0, 7.0)
		_stand[from] = [at, squat]


## She straightens up for the boot, or comes down to you again.
func _rise(t: float) -> void:
	var low: Array = _stand[OVER]
	var high: Array = _stand[HIGH]
	_f.body.ground = (low[0] as Vector3).lerp(high[0], t) * Vector3(1, 0, 1)
	for i in 2:
		_f.body.feet[i] = _f._foot_home(i)
	_f.lean(Vector2(BENT, lerpf(low[1], high[1], t)), 0.0, true)


func look_on() -> void:
	_f.body.look_at_point = head()
	_f.body.smug = 1.0


## A tool between her fingers, with its tip there and the rest of it going `up`.
func hold_tool(tool: Node3D, tip: Vector3, up: Vector3, grip: float, turn := 0.0) -> void:
	tool.visible = true
	up = up.normalized()
	var x := Vector3.RIGHT.rotated(up, turn)
	x = (x - up * x.dot(up)).normalized()
	tool.global_transform = Transform3D(Basis(x, up, x.cross(up)), tip)
	_f.body.grasp = tip + up * grip
	_f.body.grasp_close = 1.0
	_f.body.grasp_thumb = 1.0
	_f.body.grasp_above = true


func _mouth() -> Vector3:
	return head() + s.global_basis.z * 0.075 + Vector3(0, -0.085, 0)


func _squeeze_hands() -> void:
	_breathed = false
	for i in 2:
		var now: bool = _p._squeezes(i) or _p.hands[i].forced_grip
		if now and not _squeezing[i]:
			_breathed = true
		_squeezing[i] = now


# --- The preparation ------------------------------------------------------

func _wake(dt: float) -> bool:
	_p.fx.blackout = 1.0 - smoothstep(DARK, DARK + 1.2, _t)
	_game.sfx.muffle(1.0 - smoothstep(DARK - 1.0, DARK + 0.5, _t))
	# Her steps come closer.
	for i in 5:
		if _at(1.6 + i * 1.0, dt):
			sound("thud", -18.0 + 4.0 * i, 0.85, 0.95, head() + Vector3(0, 0, 1))
	if _at(DARK - 0.1, dt):
		_on_table(false)
		_p.fx.blackout = 1.0
	if _t > DARK:
		ride()
		arms(dt)
		look_on()
	return _t > DARK + 2.4


## How long she takes for each of them.
static func tooth_time(n: int) -> float:
	match n:
		0: return 12.0
		1: return 7.5
		8: return 11.5
	return 4.2 if n >= 20 and n % 2 == 0 else 2.7


func _pull_teeth(dt: float) -> bool:
	const OPENS := 4.5
	ride()
	arms(dt)
	look_on()
	_p.skin_near(0.05)
	var mouth := _mouth()
	var up := s.global_basis.z * 0.8 + Vector3(0.85, 0.75, 0)
	if _t < OPENS:
		# One fingernail over your lower teeth, as wide as your face, and down it goes.
		var t := smoothstep(0.3, 1.8, _t)
		_f.body.probe_one = true
		_f.body.probe_way = -up.normalized()
		_f.body.probe_palm = s.global_basis.z
		_f.body.probe = mouth + up.normalized() * lerpf(2.4, 0.2, t) + s.global_basis.z * 0.5 * t + Vector3(0, -0.06, 0) * smoothstep(1.8, 3.2, _t)
		if _at(1.9, dt):
			sound("strain", 0.0)
			buzz(0.6, 1.0)
		if _at(3.0, dt):
			cry("groan")
		_due = OPENS
		return false
	_f.body.probe = null
	_f.body.probe_one = false
	if _n < 0 or _t >= _due:
		if _n >= 0:
			_lay_down_tooth()
		_n += 1
		if _n >= TEETH:
			s.put_away()
			_f.body.grasp = null
			_p.fx.set_layer("mouthful", 0.0)
			return true
		teeth = _n + 1
		_from.origin = Vector3(_due, 0, 0)
		_due = (_t if _n == 0 else _due) + tooth_time(_n)
	var long := tooth_time(_n)
	var since := _t - _from.origin.x
	var u := clampf(since / long, 0.0, 1.0)
	var was := clampf((since - dt) / long, 0.0, 1.0)
	var back := _n >= 12
	var hard := 1.0 if _n < 2 else 0.7
	# In, rocking, out, up to the lamp, down beside you.
	var side := 0.022 * sin(_n * 2.4) * (1.4 if back else 0.7)
	var spot := mouth + s.global_basis.x * side - s.global_basis.z * (0.03 if back else 0.0)
	var pulled := smoothstep(0.6, 0.68, u)
	var lamp := head() + s.global_basis.z * 0.55 + Vector3(0.05, 0.16, 0)
	var put := _row_spot(_n)
	var rocks := sin((u - 0.2) * long * 3.2) * smoothstep(0.2, 0.3, u) * (1.0 - smoothstep(0.58, 0.62, u))
	var tip := spot + up.normalized() * lerpf(0.9, 0.0, smoothstep(0.0, 0.18, u))
	tip += s.global_basis.x * 0.02 * rocks + up.normalized() * 0.03 * pulled
	tip = tip.lerp(lamp, smoothstep(0.69, 0.8, u))
	tip = tip.lerp(put + Vector3(0, 0.02, 0), smoothstep(0.87, 0.98, u))
	s.squeeze(0.02 if u > 0.17 and u < 0.985 else lerpf(0.06, 0.02, smoothstep(0.1, 0.17, u)))
	hold_tool(s.tweezers, tip, up.lerp(Vector3(0.35, 1.0, 0.4), smoothstep(0.69, 0.98, u)), 3.4, 0.35 * rocks * (2.0 if back else 0.4))
	var broke := _n == 8
	if s.loose.get_child_count() == 0:
		var t := s.tooth(back, broke)
		s.loose.add_child(t)
	var tooth := s.loose.get_child(0) as Node3D
	tooth.visible = u > 0.62
	tooth.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.2), tip - Vector3(0, 0.012, 0))
	if u >= 0.17 and was < 0.17:
		sound("tooth_scrape", -1.0)
		buzz(0.5, 0.3)
	if u > 0.22 and u < 0.58 and int(since / 0.62) != int((since - dt) / 0.62):
		sound("tooth_rock", lerpf(-7.0, 0.0, (u - 0.2) * 2.5))
		buzz(0.3 + 0.5 * u, 0.25)
	var cracks := 0.62
	if u >= cracks and was < cracks:
		if _game.sfx.sounds.has("tooth"):
			sound("tooth", 2.0 * hard)
		else:
			sound("tooth_out", 2.0 * hard)
		buzz(1.0, 0.5)
		_p.fx.set_layer("pain", 0.5 * hard, Color(0.45, 0.0, 0.03))
		_p.health.stained[BodyHealth.Part.HEAD] = 1.0
		_p.health.stained[BodyHealth.Part.THORAX] = minf(1.0, _n / 10.0)
		if _n in [0, 1, 4, 9, 14, 20, 26]:
			cry("hurt" if _n < 9 else "groan")
	_p.fx.set_layer("pain", maxf(0.0, _p.fx.narrow_of("pain") - dt * 0.4), Color(0.45, 0.0, 0.03))
	_p.fx.set_layer("mouthful", 0.12 + 0.1 * sin(_t * 0.9) * minf(1.0, _n / 6.0), Color(0.35, 0.0, 0.02))
	if u >= 0.8 and was < 0.8 or _n == 0 and u >= 0.72 and was < 0.72:
		if once("count%d" % _n):
			say(HERS.broke[0] if broke else COUNTS[_n], 1.8)
	if broke and u > 0.84 and once("again"):
		# Back in for the root.
		sound("tooth_rock", 1.0)
		sound("tooth_out", 2.0)
		cry("broken")
		buzz(1.0, 0.8)
	if _n == 9 and u > 0.9 and once("helps"):
		_her("helps")
		sound("thanks_wet", -4.0)
	# It runs down your throat. She tips your head, and it runs out.
	if _n % 3 == 2 and u >= 0.86 and was < 0.86:
		sound("gargle", minf(0.0, -8.0 + _n * 0.5))
		if _n % 2 == 0:
			cry("gag")
	return false


func _row_spot(n: int) -> Vector3:
	return beside(0.36 + 0.055 * (n / 14), 0.02, -0.16 + 0.036 * (n % 14))


func _lay_down_tooth() -> void:
	sound("tooth_click", -6.0, 0.9, 1.1, _row_spot(_n))
	var t := s.loose.get_child(0) as Node3D
	s.loose.remove_child(t)
	s.row.add_child(t)
	t.visible = true
	t.global_transform = Transform3D(Basis(Vector3.UP, _n * 1.7) * Basis(Vector3.RIGHT, PI / 2.0), _row_spot(_n))


# --- Your arms ------------------------------------------------------------

func _in_her_hand() -> void:
	s.put_away()
	s.visible = false
	_p.fx.set_layer("mouthful", 0.0)
	var pose: Dictionary = _game.window_pose()
	_p.fx.clear()
	take_you(pose.at - Vector3(0, 0, -2.0 * Kitchen.K))


## Between her fingers, in front of her face.
func take_you(at: Vector3) -> void:
	_f.lean(Vector2.ZERO, 0.0, true)
	_f.body.foot_lay = [null, null]
	_f.body.probe = null
	_f.body.grasp_above = false
	_p.is_pinned = false
	_p.trampled = false
	if c == null or not is_instance_valid(c):
		c = _game.captivity
	hand = InHand.new(c, _game)
	hand.seize(at, 0.0)
	_p.held = true
	_maw = Maw.new(_f, _p.camera)
	_game.add_child(_maw)
	_maw.threads = false
	Layers.in_blur(_maw, 0.5)


## Forearm, elbow, upper arm, and then her back teeth. First the right one.
func _bite_arms(dt: float) -> bool:
	# Her hand closes around you first, and for a moment there is only skin.
	const TAKEN := 1.1
	if hand == null:
		if _told.has("bitten"):
			return true
		if s.visible:
			ride()
			arms(dt)
			look_on()
			_f.body.grasp = beside(0.0, lerpf(2.2, 0.35, smoothstep(0.0, TAKEN, _t)), 0.5)
			_f.body.grasp_above = true
			_f.body.grasp_close = smoothstep(0.5, TAKEN, _t)
		_p.fx.set_layer("taken", smoothstep(TAKEN - 0.45, TAKEN, _t), Color(0.16, 0.05, 0.06))
		if _t < TAKEN:
			return false
		_t = 0.0
		_in_her_hand()
		_p.fx.set_layer("taken", 1.0, Color(0.16, 0.05, 0.06))
	_p.fx.set_layer("taken", 1.0 - smoothstep(0.0, 0.7, _t), Color(0.16, 0.05, 0.06))
	return _bites(dt)


func _bites(dt: float) -> bool:
	const COMES := 4.5
	const EACH := 6.4
	const GRINDS := 6.5
	const ALL := COMES + ARM_BITES * EACH + GRINDS
	var which := int(_t / ALL)
	if which >= 2:
		_told["bitten"] = true
		_let_go_of_you()
		_f.body.chewing = false
		_p.fx.set_layer("grip", 0.0)
		_p.fx.set_layer("pain", 0.0)
		_game.sfx.muffle(0.0)
		return true
	var k := 1 - which
	var t := _t - which * ALL
	var was := t - dt
	hand.hold(dt)
	_maw.tick(dt)
	_f.body.smug = 1.0
	var side := 1.0 if k == 1 else -1.0
	var bite := clampi(int((t - COMES) / EACH), 0, ARM_BITES)
	var u := clampf((t - COMES - bite * EACH) / EACH, 0.0, 1.0)
	var in_ := smoothstep(1.4, COMES, t)
	var grinding := bite >= ARM_BITES
	# Each time she has more of it between her teeth.
	var deep: float = [0.0, 0.16, 0.3, 0.42][bite] + (0.13 * smoothstep(0.85, 1.0, u) if bite < 2 and not grinding else 0.0)
	var there := Vector3(-side * 0.05, 0.2, 0.25 - deep * 0.15)
	if grinding:
		there += Vector3(-side * 0.1, 0, 0)
	var level: Vector3 = head() + (_f.body.eye() - _maw.global_position).project(Vector3.UP)
	_f.body.look_at_point = level - (_maw.at(Vector3(there.x * in_, 0, 0)) - _maw.at(Vector3.ZERO))
	_f.body.grasp_thumb = 1.0 - in_  # it would be in front of you
	hand.bring(_maw.at(Vector3(0, 0.14, 1.5).lerp(there, in_)), dt, 3.0 + 4.0 * in_)
	for i in 2:
		if i != k:
			_arm_hangs(i, dt)
	_p.hands[k].trapped = _maw.at(Vector3(there.x + (-side * 0.2 if grinding else 0.0), 0.0, lerpf(0.6, -0.1 - deep * 0.3, in_)))
	var on := _maw.at(Vector3(there.x, 0, -0.08))
	if t >= 1.0 and was < 1.0:
		_f.voice.utter("breath_out")
		sound("lips", 0.0)
		if which == 1:
			_her("other")
	if t < COMES:
		_maw.gape = smoothstep(1.4, 3.0, t)
		_maw.lick(Vector3(0.1 * sin(t * 2.5), 0.02, 0.08), Vector3(sin(t * 2.5), 0.4, 0.6), 5.0)
		return false
	_maw.ripple = 1.0
	_maw.lick(Vector3(0.12 * sin(_t * 1.8), -0.06, 0.06), Vector3(0.7 * cos(_t * 1.8), 0.4, 0.5), 5.0)
	var skin := smoothstep(0.05, 0.22, u)  # through that first, and then she waits on the bone
	var snaps := 0.66
	var down := 0.55 * skin + 0.45 * smoothstep(0.5, snaps, u)
	if grinding:
		down = 0.75 + 0.25 * sin(t * 4.6)
	elif u > snaps:
		down = 1.0 - 0.35 * smoothstep(0.8, 1.0, u)
	_maw.gape = lerpf(0.6, 0.17, down)
	_maw.bite = 0.85 * down
	_p.fx.set_layer("grip", 0.34 * down, Color(0.3, 0.0, 0.03))
	_game.sfx.muffle(0.25 * down)
	if grinding:
		if int(t / 0.68) != int(was / 0.68):
			sound("grind", 2.0, 0.7, 0.9, on)
			if int(t / 0.68) % 2 == 0:
				sound("bone_grate", 0.0)
			_shake(k, 0.9, 0.4)
		if t >= ALL - 1.0 and was < ALL - 1.0:
			cry("cry")
		return false
	var w := clampf((was - COMES - bite * EACH) / EACH, 0.0, 1.0)
	if u >= 0.1 and w < 0.1:
		sound("squelch", 1.0, 0.8, 0.95, on)
		_p.health.wounded[BodyHealth.Part.L_ARM + k] = true
		_p.health.bleed[BodyHealth.Part.L_ARM + k] = BodyHealth.Bleed.LIGHT
		_p.marks.smear("saliva", minf(1.0, _p.marks.saliva + 0.2))
		cry("hurt")
		_shake(k, 0.8, 0.5)
	if u >= 0.24 and w < 0.24 and which == 0 and bite == 0:
		_her("bone")
	if u > 0.48 and u < snaps and int(t / 0.4) != int(was / 0.4):
		sound("strain", lerpf(-4.0, 4.0, (u - 0.48) * 5.0), 0.75, 0.95, on)
		_shake(k, 0.7, 0.3)
	if u >= snaps and w < snaps:
		if _game.sfx.sounds.has("arm_bite"):
			sound("arm_bite", 3.0)
		else:
			sound("bone", 5.0, 0.72, 0.85, on)
			sound("crack", 2.0, 0.6, 0.75, on)
		_shake(k, 1.0, 0.9)
		_p.fx.set_layer("pain", 0.5, Color(0.45, 0.0, 0.03))
		_break_arm(k)
		cry("broken")
	_p.fx.set_layer("pain", maxf(0.0, _p.fx.narrow_of("pain") - dt * 0.3), Color(0.45, 0.0, 0.03))
	return false


func _shake(k: int, hard: float, seconds: float) -> void:
	_p.hands[k].buzz(hard, seconds)
	_p.hands[1 - k].buzz(hard * 0.25, seconds)


func _arm_hangs(i: int, dt: float) -> void:
	if broken[i]:
		var other: Variant = _p.hands[1 - i].trapped
		arms(dt)
		_p.hands[1 - i].trapped = other
	else:
		_p.hands[i].trapped = null


# --- The needle -----------------------------------------------------------

## Where it goes in, from your right shoulder down: [the part of you, how far along it from 0
## to 1, how far out to the side, half how wide the stitch is].
func _plan_holes(count: int) -> void:
	var P := BodyHealth.Part
	var all := []
	for side: float in [1.0, -1.0]:
		for along: float in [0.03, 0.2, 0.38, 0.58, 0.78, 0.96]:
			all.append([P.L_ARM + int(side > 0.0), along, 0.0, 0.075])
	for side: float in [1.0, -1.0]:
		all.append([P.STOMACH, 0.3, side * 0.1, 0.06])
		for along: float in [0.18, 0.5, 0.85]:
			all.append([P.L_LEG + int(side > 0.0), along, 0.0, 0.085])
	if count < all.size() + 2:
		# She doesn't do all of it again, only what has come loose.
		var keep := []
		for n in count - 2:
			keep.append(all[int(n * all.size() / float(count - 2))])
		all = keep
	for side: float in [1.0, -1.0]:
		all.append([P.HEAD, 0.0, side * 0.1, 0.03])
	_holes = all


## On that part of you, in the world.
func on_body(part: int, along: float, side := 0.0) -> Vector3:
	var line: PackedVector3Array = _p.body_points()[part]
	var all := 0.0
	for n in line.size() - 1:
		all += line[n].distance_to(line[n + 1])
	var left := along * all
	var at := line[0]
	for n in line.size() - 1:
		var long := line[n].distance_to(line[n + 1])
		at = line[n].lerp(line[n + 1], clampf(left / maxf(long, 0.001), 0.0, 1.0))
		if left <= long:
			break
		left -= long
	return at - s.global_basis.x * side


func _hole(n: int) -> Vector3:
	var h: Array = _holes[n]
	return on_body(h[0], h[1], h[2]) + Vector3(0, 0.03, 0)


func _sew_shut(n: int, black := 0.0) -> void:
	var h: Array = _holes[n]
	var at := on_body(h[0], h[1], h[2])
	s.stitch(at, s.global_basis.x, h[3], maxf(0.05, s.to_local(at).y + 0.05), black)


func _stitch_time(n: int) -> float:
	if n >= _holes.size() - 2:
		return 5.5
	if _holes.size() < 20:
		return 6.0 if n == 0 else 3.2
	return 11.0 if n == 0 else (7.5 if n == 1 else 3.7)


## All of them at once, for what comes after this.
func _sew_all() -> void:
	sewn = true
	_loose_for = 14


## Your arms need a moment to get to where they are sewn down.
func _sew_soon() -> void:
	_loose_for -= 1
	if _loose_for > 0:
		return
	_plan_holes(22)
	for n in _holes.size():
		_sew_shut(n)


## In at one side of it, down into the leather, and up again at the other. `again` in the
## evening of a day on which she has had you out of there.
func _sew(dt: float, again := false) -> bool:
	ride()
	look_on()
	_p.skin_near(0.03)
	sewn = true
	arms(dt)
	const LAYS := 3.5
	if _t < LAYS:
		if _at(0.4, dt):
			_her("sew") if not again else say(["Hold still. Oh, you do. Good.", "Back where you belong.", "There's less of you every time."].pick_random())
		var t := smoothstep(0.0, LAYS, _t)
		s.needle_wet(false)
		hold_tool(s.needle, head() + s.global_basis.z * 0.55 + Vector3(0.1, lerpf(1.5, 0.15, t), 0), Vector3(0.25, 1.0, 0.25), 1.35)
		_due = LAYS
		_from.origin.x = LAYS
		s.hang_thread(s.needle.global_transform * Vector3(0, Insole.NEEDLE, 0), head() + Vector3(1.6, 1.2, 1.6), 0.4)
		return false
	var half := _holes.size() / 2
	if _n < 0 or _t >= _due:
		if _n >= 0 and _n < _holes.size():
			_tighten()
		_n += 1
		if _n >= _holes.size():
			return _press_bone(dt, again)
		_from.origin.x = _due
		_due += _stitch_time(_n) + (6.5 if _n == half and not again else 0.0)
	if _n >= _holes.size():
		return _press_bone(dt, again)
	var since: float = _t - _from.origin.x
	var h: Array = _holes[_n]
	if _n == half and not again:
		# The thread has run out. She wets the new one between her lips.
		if since < 6.5:
			if since - dt <= 0.0:
				_her("rethread")
			var t := since / 6.5
			var lips := _f.body.mouth().origin
			hold_tool(s.needle, head().lerp(lips, 0.72 * sin(PI * t)) + Vector3(0.12, 0.35, 0.5), Vector3(0.4, 1.0, 0.1), 1.35)
			if since >= 3.0 and since - dt < 3.0:
				sound("lick_lips" if _game.sfx.sounds.get("lick_lips") != null else "lick", -3.0, 1.1, 1.2, lips)
			if s.thread != null:
				s.thread.visible = false
			return false
		since -= 6.5
	var long := _stitch_time(_n)
	var u := clampf(since / long, 0.0, 1.0)
	var was := clampf((since - dt) / long, 0.0, 1.0)
	var ear: bool = h[0] == BodyHealth.Part.HEAD
	if ear and u > 0.02 and once("ears"):
		_her("ears")
	var x := s.global_basis.x
	var out_side := -1.0 if h[0] in [BodyHealth.Part.R_ARM, BodyHealth.Part.R_LEG] or h[2] > 0.0 else 1.0
	var a: Vector3 = _hole(_n) + x * out_side * h[3] * 0.7
	var b: Vector3 = _hole(_n) - x * out_side * h[3] * 0.7
	if ear:
		a = _hole(_n) + x * out_side * 0.035
		b = a
	var lean := Vector3(out_side * 0.35, 1.0, 0.3)
	# The skin goes in under it, further than you would think, until it gives.
	var dent := 0.055 * smoothstep(0.16, 0.34, u) * (1.0 - smoothstep(0.34, 0.37, u))
	var tip: Vector3 = a + lean.normalized() * lerpf(0.5, 0.0, smoothstep(0.0, 0.16, u)) - lean.normalized() * dent
	var up := lean
	if u > 0.34:
		tip = a - lean.normalized() * lerpf(0.055, 0.42, smoothstep(0.34, 0.5, u))
	s.needle_wet(u > 0.52)
	if u > 0.52:
		# Red, and out on the other side. The thread comes after it, all of it.
		up = Vector3(out_side * 0.5, 1.0, 0.45)
		tip = b + up.normalized() * lerpf(-0.9, 1.1, smoothstep(0.52, 0.86, u)) + s.global_basis.z * 0.25 * smoothstep(0.6, 0.86, u)
	hold_tool(s.needle, tip, up, 1.35)
	var eye_of_it := s.needle.global_transform * Vector3(0, Insole.NEEDLE - 0.03, 0)
	if u < 0.52:
		s.hang_thread(eye_of_it, head() + Vector3(1.5, 1.0, 1.5), 0.35)
	else:
		s.hang_thread(b, tip, 0.25 * (1.0 - smoothstep(0.7, 0.9, u)))
	if _p.own != null:
		var w := lean.normalized()
		_p.own.rig._look.give({sag_at = Vector4(a.x, a.y, a.z, dent), sag_way = Vector4(w.x, w.y, w.z, 0.085)} if dent > 0.001 else {})
	if u >= 0.17 and was < 0.17:
		sound("strain", -8.0, 1.2, 1.4, a)
	if u >= 0.345 and was < 0.345:
		sound("needle_pop", 0.0, 0.9, 1.1, a)
		buzz(1.0, 0.2)
		_p.health.wounded[h[0]] = true
		_p.health.stained[h[0]] = minf(1.0, _p.health.stained[h[0]] + 0.25)
		_p.fx.set_layer("pain", 0.38, Color(0.45, 0.0, 0.03))
		if _n in [0, 1, 5, 9, 14, 18, 20]:
			cry("hurt" if _n % 2 == 0 else "ouch")
		if again and day > 12:
			sound("crack", -2.0, 0.9, 1.0, a)  # by now it has to go through bone
	if u >= 0.46 and was < 0.46:
		sound("needle_punch", 0.0, 0.9, 1.1, a)
	if u >= 0.56 and was < 0.56:
		sound("thread_drag", 0.0, 0.92, 1.08, b)
		buzz(0.35, 1.2)
	_p.fx.set_layer("pain", maxf(0.0, _p.fx.narrow_of("pain") - dt * 0.3), Color(0.45, 0.0, 0.03))
	return false


func _tighten() -> void:
	_sew_shut(_n, clampf(day / 12.0, 0.0, 1.0))
	sound("leather", -6.0, 0.95, 1.1)
	buzz(0.7, 0.2)


## Her thumb goes over you, for anything that sticks out. Something does.
func _press_bone(dt: float, again: bool) -> bool:
	var t := _t - _due
	if again or t > 6.5:
		_f.body.probe = null
		_f.body.probe_one = false
		_f.body.grasp_above = false
		_f.body.grasp = null
		s.put_away()
		s.lamp.visible = true
		if _p.own != null:
			_p.own.rig._look.give({})
		_p.fx.set_layer("pain", 0.0)
		return true
	s.needle.visible = false
	if s.thread != null:
		s.thread.visible = false
	_f.body.grasp = null
	_f.body.probe_one = true
	_f.body.probe_pads = true
	_f.body.probe_way = Vector3(0.1, -0.55, -0.8)
	_f.body.probe_palm = Vector3(0, -0.8, 0.55)
	var path := beside(-0.2 + 0.4 * smoothstep(0.0, 3.0, t), 0.2, lerpf(1.4, 0.95, smoothstep(0.0, 3.2, t)))
	path.y -= 0.1 * smoothstep(3.6, 4.2, t) * (1.0 - smoothstep(4.8, 5.5, t))
	path.y += 1.8 * (1.0 - smoothstep(0.0, 0.8, t)) + 1.8 * smoothstep(5.2, 6.2, t)
	_f.body.probe = path
	if _passes(t, 3.3, dt):
		_her("bump")
	if _passes(t, 4.1, dt):
		sound("bone", 4.0, 0.7, 0.8)
		buzz(1.0, 0.7)
		cry("broken")
	return false


func _passes(t: float, at: float, dt: float) -> bool:
	return t >= at and t - dt < at


# --- Her foot -------------------------------------------------------------

func _in_boot(dark := true) -> void:
	s.visible = true
	s.boot.visible = true
	s.pad.visible = true
	s.put_away()
	_game.kitchen.push_aside(false)
	_game.kitchen.spare_jar.away(false)
	s.boot.top_level = false
	s.boot.transform = _boot_home
	s.pad.scale.z = 1.0
	s.pad.position.z = 0.0
	lie(in_hall())
	_p.fx.blackout = float(dark)
	_p.wrapped_in = "boot"
	_f.lean(Vector2.ZERO, 0.0, true)
	_f.body.grasp = null
	_f.body.grasp_above = false
	_f.body.reach_point = null
	var foot := s.to_global(_lay)
	_f.stage(foot * Vector3(1, 0, 1) - Vector3(1.9, 0, 0) * Kitchen.K, foot + Vector3(0, 20, -30) * Kitchen.K, 0.0)
	_f.body.feet[0] = _f.body.ground - Vector3(2.4, 0, 0) * Kitchen.K
	_put_foot(0.0)
	_f.body.settle()
	s.grow(clampf((day - 2) / 24.0, 0.0, 1.0), _eyes)
	if _p.own != null:
		for part in [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM]:
			_p.health.infection[part] = clampf((day - 1) / 9.0, 0.0, 1.0)
		_p.health.infection[BodyHealth.Part.THORAX] = clampf((day - 14) / 14.0, 0.0, 0.8)
		for part in BodyHealth.Part.size():
			_p.health.stained[part] = maxf(_p.health.stained[part], clampf(day / 8.0, 0.2, 1.0))


## From above the boot at 0, down through its shaft and forward over you, to where it stays at
## 1. Her toes come first, and hang down for as long as there is no room to straighten.
func foot_way(u: float) -> Transform3D:
	var k := Kitchen.K
	var front := _toe_tip()
	var t := smoothstep(0.0, 1.0, u)
	var low := lerpf(-1.05, 0.0, smoothstep(0.4, 1.0, u))
	var a := Vector3(0, 6.2, 1.55)
	var b := Vector3(0, 0.9, 1.5)
	var c_ := Vector3(0, 0.1, 0.7)
	var d := Vector3(0, 0.0, _lay.z / k + front.z)
	var q := 1.0 - t
	var tip := a * q * q * q + b * 3.0 * q * q * t + c_ * 3.0 * q * t * t + d * t * t * t
	var lay := s.global_basis * Basis(Vector3.RIGHT, low)
	return Transform3D(lay, s.to_global(tip * k) - lay * (front * k))


## Under the tips of her toes, in layout units from the middle of her foot.
func _toe_tip() -> Vector3:
	var sole: Footprint.Sole = Footprint.soles[1]
	return Vector3(0, 0, sole.origin.y + 0.35) if sole != null else Vector3(0, 0, -2.1)


## Her foot somewhere on that way, `off` metres above you, and what it does to you there.
func _put_foot(u: float, off := 0.0, roll := 0.0) -> void:
	press.fresh()
	var at := foot_way(u)
	at.origin.y += off
	if roll != 0.0:
		at.basis = at.basis * Basis(Vector3.BACK, roll)
	press.put(1, at)
	_f.body.foot_yaw[1] = 0.0
	if u > 0.05:
		press.spare_you(Vector3.UP, SolePress.DEEP, SolePress.EYES, [1])
		press.glow = Vector4(head().x, head().y - 0.1, head().z + 0.25, 1.6)
	press.send()
	_p.close_up = 1.5
	var on := smoothstep(0.55, 1.0, u)
	_p.fx.set_layer("shadow", 0.12 * on, DIM)
	_game.sfx.muffle(0.35 + 0.5 * on)


## A thin mist at the edges. The middle of your view stays clear all the time.
func _mist(more := 0.0) -> void:
	_p.fx.set_layer("smell", 0.24 + 0.05 * sin(_t * 0.7) + more, MIST)


func _comes_in(dt: float) -> bool:
	const TAKES := 7.0
	ride()
	arms(dt)
	_p.fx.blackout = 1.0 - smoothstep(0.1, 1.3, _t)
	_mist()
	_f.body.look_at_point = _f.body.ground + Vector3(0, 20, -30) * Kitchen.K
	var u := clampf((_t - 0.8) / TAKES, 0.0, 1.0)
	_put_foot(u)
	if u >= 1.0:
		_f.body.toe_grip[1] = 0.5 + 0.5 * sin((_t - TAKES) * 4.0)
	if _at(0.3, dt):
		sound("laces", -4.0, 0.95, 1.05, s.to_global(Vector3(0, 3.0, 1.0) * Kitchen.K))
	if _at(2.4, dt) or _at(4.2, dt):
		sound("leather", -2.0)
	if _at(4.9, dt):
		sound("skin_drag", 0.0)
	if _at(5.7, dt) or _at(6.5, dt):
		sound("stitch_tear", -1.0)
		buzz(0.6, 0.3)
	if _at(7.9, dt):
		sound("foam", 1.0)
		cry("relieved")
		_f.voice.utter("sigh")
	if _at(8.3, dt) and _only != "" and day == 1 or _at(8.3, dt) and _steps.size() > 2:
		_morning()
	if _at(8.8, dt) and not _tongue():
		sound("thanks_wet", -8.0, 0.95, 1.05)
	return _t > TAKES + 3.6


# --- In and out of the boot -----------------------------------------------

## The boot stands on the counter beside you.
func _boot_beside() -> void:
	_lift = Vector3.ZERO
	s.global_transform = table()
	ride()
	s.visible = true
	s.pad.visible = true
	s.boot.visible = true
	s.boot.top_level = true
	s.boot.global_transform = _in_boot_there() * _boot_home
	s.put_away()
	s.lamp.visible = true
	s.lamp.global_position = head() + Vector3(-3.0, 9.5, 1.0) * Kitchen.K
	_f.body.grasp = null
	_know_stand(OVER)
	_know_stand(HIGH)
	_f.stage(_stand[OVER][0], head(), 0.0)
	_rise(0.0)
	_f.body.settle()


func _in_boot_there() -> Transform3D:
	var at := table()
	at.origin += BOOT_AT * Kitchen.K
	at.origin.y = Kitchen.DOLLHOUSE.y + Insole.TOP * Kitchen.K
	return at


## The insole with you on it: up, over the boot, down through its shaft and forward to where
## the toes go. It only moves, it never turns. `out` is the same way back.
func _carry(dt: float, out: bool) -> bool:
	const TAKES := 10.0
	const LEAVES := 4.0  # her foot has to go first
	var t := _t
	if out:
		if t < LEAVES:
			ride()
			arms(dt)
			_mist()
			_put_foot(1.0 - smoothstep(0.0, LEAVES, t))
			if _at(0.3, dt):
				sound("suck_off", 1.0)
			return false
		t -= LEAVES
		if t - dt <= 0.0:
			press.clear()
			_f.body.foot_lay = [null, null]
			_p.wrapped_in = ""
			_game.kitchen.push_aside(true)
			_game.kitchen.spare_jar.away(true)
			_boot_beside()
	var u := clampf(t / TAKES, 0.0, 1.0)
	if out:
		u = 1.0 - u
	var k := Kitchen.K
	var there := _in_boot_there().origin
	var here := table().origin
	var shaft := there + Vector3(-_eyes.x, 0, 1.5 * k - _eyes.z)
	var at := here
	var across := smoothstep(0.2, 0.52, u)
	at.x = lerpf(here.x, shaft.x, across)
	at.z = lerpf(here.z, shaft.z, across)
	at.y = lerpf(here.y, there.y + RIM * k, smoothstep(0.0, 0.34, u))
	at.y = lerpf(at.y, there.y + 0.7 * k, smoothstep(0.5, 0.8, u))
	at = at.lerp(there, smoothstep(0.76, 1.0, u))
	s.global_transform = Transform3D(table().basis, at)
	# It is longer than the shaft is wide. She folds it up around you.
	var fold := smoothstep(0.3, 0.5, u) * (1.0 - smoothstep(0.82, 1.0, u))
	s.pad.scale.z = 1.0 - 0.68 * fold
	s.pad.position.z = _eyes.z * (1.0 - s.pad.scale.z) + 0.55 * fold
	ride()
	arms(dt)
	look_on()
	_rise(smoothstep(0.0, 0.3, u))
	_p.skin_near(0.05)
	_game.sfx.muffle(0.4 * smoothstep(0.6, 0.9, u))
	_p.fx.set_layer("shadow", 0.12 * smoothstep(0.6, 1.0, u), DIM)
	_p.fx.set_layer("smell", (0.24 if u > 0.55 else 0.0) * smoothstep(0.55, 0.8, u), MIST)
	# Her fingers let go at the top of it, and push you the rest of the way.
	if u < 0.62:
		var grip := s.to_global(_eyes + Vector3(0, 0.02, 1.95 * s.pad.scale.z + 0.1))
		grip.y = maxf(grip.y, there.y + RIM * k * 0.9 if u > 0.45 else -INF)
		grip.z += 0.9 * smoothstep(0.44, 0.52, u)  # or you would fall past her fingertips
		_f.body.grasp = grip
		_f.body.grasp_close = 1.0
		_f.body.grasp_above = true
	else:
		_f.body.grasp = null
	var was := clampf((t - dt) / TAKES, 0.0, 1.0)
	var now := clampf(t / TAKES, 0.0, 1.0)
	for n: float in [0.06, 0.34, 0.6, 0.8]:
		if now >= n and was < n:
			sound("leather", -2.0)
			if broken[0] and not out:
				sound("bone_grate", -6.0)
	if not out and now >= 0.94 and was < 0.94:
		sound("foam", 0.0)
	return t > TAKES + 0.3


## Her foot comes in, and she takes two steps.
func _first_steps(dt: float, line: String) -> bool:
	const TAKES := 7.5
	const ENDS := TAKES + 1.0 + STEP * 2.0
	ride()
	arms(dt)
	_mist()
	_f.body.look_at_point = _f.body.ground + Vector3(0, 20, -30) * Kitchen.K
	var u := clampf(_t / TAKES, 0.0, 1.0)
	var walks := clampf((_t - TAKES - 1.0) / STEP, 0.0, 2.0)
	var up := sin(PI * clampf((fmod(walks, 1.0) - LANDS) / (1.0 - LANDS), 0.0, 1.0)) if walks < 2.0 else 0.0
	_put_foot(u, LIFTS * up)
	# They find your face, wriggle, and settle.
	_f.body.toe_grip[1] = (0.5 + 0.5 * sin(_t * 4.0)) * smoothstep(0.85, 1.0, u) * (1.0 - smoothstep(ENDS - 1.0, ENDS, _t))
	if _at(1.5, dt) or _at(3.6, dt):
		sound("leather", -2.0)
	if _at(4.6, dt):
		sound("skin_drag", 0.0)
	if _at(TAKES, dt):
		sound("foam", 1.0)
		cry("gag")
	for n in 2:
		if _at(TAKES + 1.0 + n * STEP, dt):
			_game.sfx.tread(s.to_global(Vector3.ZERO), 0.0, 0.7)
			sound("foam", 1.0)
			if broken[0]:
				sound("bone_grate", -4.0)
			buzz(0.9, 0.3)
	if _at(ENDS + 0.6, dt):
		if line == "try":
			_above(HERS["try"][0])
		else:
			_above(line)
	if _at(ENDS + 3.6, dt) and line == "try":
		sound("thanks_wet", 0.0, 0.95, 1.05)
		think("You say thank you. There is nothing left to say it with.")
	return _t > ENDS + (7.0 if line == "try" else 3.0)


func _tongue() -> bool:
	return taken.has("tongue")


## What you notice first. Most days it is only that she is there.
func _morning() -> void:
	if _away > 0:
		_above("You were gone for %s. I walked the whole time." % hours(_away))
		_away = 0
		return
	for m: Array in [[17, "Somebody new is in the other boot. She screams. You try to tell her how nice it is in here."], [20, "It is quiet in the other boot."], [22, "Two days are missing. She wore other shoes. Your face is wet."]]:
		if day >= m[0] and not taken.has("day%d" % m[0]):
			taken["day%d" % m[0]] = true
			if m[0] == 17:
				sound("scream_far", -6.0, 0.95, 1.05, s.to_global(Vector3(-5.0, 1.0, 0) * Kitchen.K))
			think(m[1])
			return
	if taken.has("cupboard now"):
		taken.erase("cupboard now")
		think("She has new boots now. You were in the cupboard. She only wants old ones for the mud. You laugh.")
		return
	if day > 1 and day % 2 == 0:
		think(["There is something in your mouth. She has scraped it off the insole. You swallow.", "There are new stitches in you. You didn't feel them.", "The mould has come a bit further up your arms."][(day / 2) % 3])
	else:
		think("DAY %d. %s" % [day, THOUGHTS[(day * 5) % THOUGHTS.size()]])


static func hours(n: int) -> String:
	if n >= 48:
		return "%d days" % (n / 24)
	var words := ["", "one hour", "two hours", "three hours", "four hours", "five hours", "six hours", "seven hours", "eight hours", "nine hours", "ten hours", "eleven hours", "twelve hours"]
	return words[n] if n < words.size() else "%d hours" % n


## One step after the other. There is only air while her foot is up.
func _walk(dt: float, steps: int) -> bool:
	ride()
	arms(dt)
	_mist()
	var n := int(_t / STEP)
	var part := _t / STEP - n
	var was := (_t - dt) / STEP - n
	var up := sin(PI * clampf((part - LANDS) / (1.0 - LANDS), 0.0, 1.0))
	_f.body.toe_grip[1] = 0.25 + 0.5 * (1.0 - up)
	_put_foot(1.0, LIFTS * up, 0.02 * sin(_t * 1.3))
	_f.body.look_at_point = _f.body.ground + Vector3(0, 20, -30) * Kitchen.K
	if was < 0.0 or n == 0 and _t - dt <= 0.0:
		_game.sfx.tread(s.to_global(Vector3.ZERO), 0.0, 0.7)
		sound("foam", lerpf(-2.0, 2.0, Sfx.dice.randf()))
		buzz(0.8, 0.22)
		if n % 2 == 0 and broken[0]:
			sound("bone_grate", -5.0)
		if taken.has("stuffed"):
			sound("fluff", -8.0)
		if n % 5 == 3:
			sound("leather", -6.0)
		if day >= 17 and day < 20:
			if n % 4 == 1:
				sound("scream_far", -12.0, 0.95, 1.05, s.to_global(Vector3(-5.0, 1.0, 0) * Kitchen.K))
	if day >= 17 and _passes(part * STEP, STEP * 0.5, dt):
		_game.sfx.tread(s.to_global(Vector3(-4.0, 0, 0) * Kitchen.K), -6.0, 0.75)
	_breathe(part, was, n)
	if n == steps / 2 and once("thought"):
		think(THOUGHTS[(day * 3 + steps) % THOUGHTS.size()])
	if n == steps - 2 and once("gag"):
		cry("gag")
	return n >= steps


## Squeeze while it is in the air. You can't pass out from missing it, only wish you could.
func _breathe(part: float, was: float, n: int) -> void:
	if n == 0 and once("how"):
		_game.hint("Breathe when her foot is in the air: squeeze a grip.\nHold %s to let go of all this." % ("R" if _p.flat else "A"), 6.0)
	if _breathed and part > LANDS and once("breath%d" % n):
		breaths += 1
		missed = 0
		sound("inhale", -4.0, 1.3, 1.45)
	if was < 0.0 and n > 1 and not _told.has("breath%d" % (n - 1)):
		missed += 1
		if missed == CHOKES:
			cry("gag")
			sound("gargle", -4.0)
	var chokes := clampf((missed - CHOKES + 1) / 4.0, 0.0, 1.0)
	_p.fx.set_layer("air", 0.5 * chokes, Color(0.28, 0.02, 0.1))
	if chokes > 0.0 and part > LANDS and was <= LANDS:
		buzz(0.5 * chokes, 0.3)


## She sits somewhere, and her toes are bored.
func _sit_there(dt: float) -> bool:
	const TAKES := 46.0
	ride()
	arms(dt)
	_mist()
	_p.fx.set_layer("air", 0.0)
	var knead := 0.5 + 0.5 * sin(_t * 1.5) * sin(_t * 0.43)
	_f.body.toe_grip[1] = knead
	_put_foot(1.0, 0.02 * (1.0 - knead), 0.07 * sin(_t * 0.6))
	var here: Dictionary = PLACES[_place]
	if int(_t / 2.4) != int((_t - dt) / 2.4):
		sound("foam" if randf() < 0.5 else "skin_drag", -9.0)
		buzz(0.3 * knead, 0.4)
	if int((_t + 1.0) / 3.7) != int((_t + 1.0 - dt) / 3.7):
		sound(here.now, -14.0, 0.9, 1.1, s.to_global(Vector3(3, 14, -6) * Kitchen.K))
	var line := int((_t - 4.0) / 10.0)
	if _t > 4.0 and line < 4 and once("line%d" % line):
		if line == 2:
			think(THOUGHTS[(day * 7 + 1) % THOUGHTS.size()])
		else:
			_above(here.lines[(day + line) % here.lines.size()])
	if _at(31.0, dt):
		cry("gag")
		cry("groan")
	if _t > TAKES:
		_sound_around("")
		return true
	return false


## Out it slides. Your skin goes along a little way, and then there is nothing.
func _goes_out(dt: float) -> bool:
	const TAKES := 5.5
	ride()
	arms(dt)
	_p.fx.set_layer("air", 0.0)
	var u := 1.0 - clampf(_t / TAKES, 0.0, 1.0)
	_mist(-0.1 * (1.0 - u))
	_put_foot(u)
	if _at(0.3, dt):
		sound("suck_off", 1.0)
		buzz(0.6, 0.8)
	if _at(1.5, dt):
		sound("stitch_tear", -4.0)
		cry("cry")
	if _at(2.2, dt):
		think(["No. Don't go.", "Come back. Come back.", "It is getting cold.", "When is tomorrow?"][day % 4])
	_p.fx.blackout = smoothstep(TAKES - 2.0, TAKES, _t)
	return _t > TAKES + 0.3


# --- From one day to the next ---------------------------------------------

func _dark(dt: float) -> bool:
	_p.fx.blackout = 1.0
	_game.sfx.muffle(1.0)
	ride()
	arms(dt)
	if _t - dt <= 0.0:
		_dawn()
	return _t > NIGHT


## While you are gone: a day or two more, and a few new stitches.
func _dawn() -> void:
	if not sewn:
		s.visible = true
		lie(in_hall())
		_sew_all()
		_p.fx.blackout = 1.0
	s.boot.top_level = false
	s.boot.transform = _boot_home
	s.pad.scale.z = 1.0
	s.pad.position.z = 0.0
	for layer: String in ["pain", "grip", "air", "shadow", "taken", "mouthful"]:
		_p.fx.set_layer(layer, 0.0)
	if _only in ["day", "saved"] + RIPS:
		_only = "on"
		return
	_only = "on"
	day += 1 if day < 6 else 1 + randi() % 2
	if day >= 22 and not taken.has("without"):
		taken["without"] = true
		day += 2
	if day >= 27 and not taken.has("cupboard"):
		taken["cupboard"] = true
		taken["cupboard now"] = true
		day += 23
	if day >= 55:
		s.flat_face(_eyes)
	_game.day = day
	_save()


func _plan_day() -> void:
	if day % ALONG == 2 and not taken.has("last%d" % day):
		taken["last%d" % day] = true
		if bag.is_empty():
			bag = RIPS.filter(func(r: String) -> bool: return r != "tongue" or not _tongue())
			bag.shuffle()
		_steps = ["in", "walk on", "out of it"] + _rip_out(bag.pop_back())
	else:
		_steps = ["in", "walk", "place", "walk on", "out", "dark"]


func _rip_out(which: String) -> Array:
	var out := ["peel", which]
	if which == "ribs":
		# She tries it on, and there is another one.
		out += ["lay back", "into it", "test", "out of it", "peel", "ribs"]
	return out + ["lay back", "sew again" if day < GROWN else "press in", "dark"]


func to_dict() -> Dictionary:
	return {"day": day, "taken": taken, "bag": bag, "left": int(Time.get_unix_time_from_system()), "her": _f.body.who.id}


func _save() -> void:
	if _game.testing:
		return
	var f := ConfigFile.new()
	f.set_value("insole", "state", to_dict())
	f.save(SAVE)


static func saved() -> bool:
	return FileAccess.file_exists(SAVE)


static func erase() -> void:
	if saved():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## The boot has gone on walking without you.
func go_on() -> void:
	var f := ConfigFile.new()
	if f.load(SAVE) != OK:
		return
	var d: Dictionary = f.get_value("insole", "state", {})
	day = d.get("day", 1)
	taken = d.get("taken", {})
	bag = d.get("bag", bag)
	_away = clampi(int((Time.get_unix_time_from_system() - float(d.get("left", 0))) / 3600.0), 0, 24 * 365)
	_p.voice.mute = _tongue()
	_game.day = day
