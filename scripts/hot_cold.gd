class_name HotCold
extends RefCounted
## She ties something over your eyes and lets you crawl after her voice: cold, warm, hot. What
## is so warm is her mouth. You only find out when the blindfold comes off, in there, and then
## she eats you, see Eating. Tasting runs this.

const TIES := 6.5  # seconds until you see nothing
const WAYS := [0.0, 0.75, -0.7, 0.35]  # radians from her to where it is warm, for each part of the way
const WARM := 0.5  # radians you may be off
const CRAWLS := 11.0  # seconds of crawling until you are there
const PATIENCE := 75.0  # seconds, and then her tongue fetches you
const LOOKS := 4.5  # seconds you get to look around in there
const DARK := 0.985
const STARTS := 2.2  # metres in front of her lips
const ENDS := -0.5  # and behind them

var far := 0.0  # 0 to 1
var _t: Tasting
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _off := INF  # seconds since the blindfold came off
var _says := 3.0
var _pat := 0.0
var _fetched := false


func _init(tasting: Tasting) -> void:
	_t = tasting
	_c = tasting._c
	_p = tasting._p
	_f = tasting._f
	_game = tasting._game


## Radians you would have to turn to face where it is warm.
func off() -> float:
	var way := (_f._forward() * -1.0).rotated(Vector3.UP, WAYS[mini(int(far * WAYS.size()), WAYS.size() - 1)])
	return _p.facing().signed_angle_to(way, Vector3.UP)


## True once it is her turn.
func run(dt: float) -> bool:
	var t := _c.time
	var maw := _t.maw
	var tied := smoothstep(TIES - 0.9, TIES, t)
	if t >= TIES - 2.0 and t - dt < TIES - 2.0:
		_game.sfx.play("cloth", _p.head(), 2.0, 0.8)
		_game.sfx.play("yarn", _p.head(), 0.0, 0.8)
		_t._buzz(0.7, 0.4)
	if t >= TIES and t - dt < TIES:
		_f.say(Talk.pick("hotcold go"), 4.0)
		_game.hint("Crawl with your hands, or push the stick.\nTurn your head until she says warm.", 7.0)
	if _off < INF:
		_off += dt
	elif t > TIES + 1.0:
		_crawl(dt, t)
	_p.fx.gloom = DARK * tied * (1.0 if _off == INF else 1.0 - smoothstep(0.0, 1.2, _off))
	# Closer and closer, with your head first and down on your front.
	var near := smoothstep(0.0, 1.0, far)
	_p.dive = smoothstep(0.35, 0.75, far)
	maw.gape = smoothstep(0.2, 0.5, far) * (0.95 - 0.15 * sin(t * 1.9) * near)
	maw.threads = false
	maw.ripple = near
	# Out to meet you, but not before you are blindfolded, or you would know.
	maw.lick(Vector3(0.03 * sin(t), -0.24, lerpf(-0.3, 0.1, smoothstep(0.1, 0.4, far)) - 0.45 * near), Vector3(0, 0.2, 1), 3.0)
	_t._eyes_to(Vector3(0, lerpf(0.12, 0.02, near), lerpf(STARTS, ENDS, near)), dt, lerpf(1.5, 5.0, smoothstep(0.0, 2.0, t)))
	_game.sfx.muffle(0.5 * smoothstep(0.75, 1.0, far))
	_p.fx.set_layer("mouth", 0.16 * smoothstep(0.75, 1.0, far), Eating.RED)
	# Her breath, from straight ahead and warmer every time.
	if t > TIES and int(t / 2.6) != int((t - dt) / 2.6):
		_f.voice.utter("breath_out")
	if far < 1.0:
		return false
	if _off == INF:
		_off = 0.0
		_game.sfx.play("cloth", _p.head(), 2.0, 1.1)
		_game.sfx.play("squelch", _p.head(), 2.0, 0.8)
		_p.marks.smear("saliva")
		_t._buzz(1.0, 0.5)
		_p.mind.hurt(10.0)
		_f.cut_in(Talk.pick("hotcold found"), 4.0)
	return _off > LOOKS


func _crawl(dt: float, t: float) -> void:
	var was := far
	var warm := absf(off()) < WARM
	var pace := clampf((_p.hand_speed() - 0.25) / 0.6, 0.0, 1.0)
	pace = maxf(pace, clampf(_p._stick().y, 0.0, 1.0))
	if t > TIES + PATIENCE:
		# You wouldn't come, so it comes for you.
		if not _fetched:
			_fetched = true
			_f.cut_in(Talk.pick("hotcold fetch"), 4.0)
			_game.sfx.play("lick", _p.head(), 2.0, 0.7)
			_t._buzz(1.0, 1.2)
		pace = 1.6
		warm = true
	if warm:
		far = minf(1.0, far + pace * dt / CRAWLS)
	_says -= dt
	if _says <= 0.0 and not _fetched and not _f.talking():
		_says = 2.6
		_f.say(Talk.pick("hotcold cold" if not warm else "hotcold warm" if far < 0.55 else "hotcold hot"), 2.2)
	# What is under your hands: her lip, and then something soft and wet that moves.
	_pat += dt * pace
	if _pat > 0.55:
		_pat = 0.0
		_game.sfx.play("cloth" if far < 0.35 else "lips" if far < 0.6 else "squelch", _p.head() + Vector3(0, -0.3, 0), -5.0, Sfx.vary(0.85, 1.1))
		_t._buzz(0.35, 0.08)
	if was < 0.5 and far >= 0.5:
		_game.hint("The floor is soft here. And wet.", 4.0)
