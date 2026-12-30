class_name BodyHealth
extends RefCounted
## Per-limb health. Pure simulation with no scene access, so tests can run it.

signal died(cause: String)
signal hit(part: int, amount: float)
signal part_crushed(part: int)
signal part_fractured(part: int)

enum Part { HEAD, THORAX, STOMACH, L_ARM, R_ARM, L_LEG, R_LEG }
enum Bleed { NONE, LIGHT, HEAVY }
enum Move { NORMAL, LIMP, CRAWL }

const PART_NAMES := ["head", "chest", "stomach", "left arm", "right arm", "left leg", "right leg"]
const MAX_HP := [35.0, 85.0, 70.0, 60.0, 60.0, 65.0, 65.0]
const LEGS := [Part.L_LEG, Part.R_LEG]
const ARMS := [Part.L_ARM, Part.R_ARM]

const BLOOD_MAX := 5.0
const BLOOD_LEAST := 2.0  # you never bleed dry, but down here you can hardly do anything
const LONG_FALL := 15.0  # metres a second, from about the height of a chair
const BARELY := 9.0  # what a long fall leaves of a chest that was well before
const BLEED_RATE := [0.0, 0.006, 0.025]  # litres per second
const CLOT_TIME := [0.0, 60.0, 45.0]  # heavy clots down to light, light to none
## A full-speed stomp is over at once. Anything weaker leaves a few seconds.
const INSTANT_FORCE := 300.0
const ADRENALINE_TIME := 12.0
const DIRTY_AFTER := [240.0, 60.0]  # seconds for a bare wound, standing or crawling
const INFECTED_AFTER := 3600.0  # seconds for a filthy wound to kill
const SICK_FROM := 0.15  # infection you can feel

var hp: Array[float] = []
var fractured: Array[bool] = []
var bleed: Array[int] = []
var clot: Array[float] = []
## Parts under pressure (pinned) do not bleed until the weight comes off.
var compressed: Array[bool] = []
## Open wounds get dirty, dirt breeds infection, and infection gets worse every day.
var wounded: Array[bool] = []
var covered: Array[bool] = []
var dirt: Array[float] = []
var infection: Array[float] = []
## What only shows. Bruises fade over the days; scars and stains stay for the whole run.
var bruised: Array[float] = []
var scarred: Array[float] = []
var stained: Array[float] = []
var splinted: Array[bool] = []
var tied: Array[bool] = []
## A bone that was set wrong never carries you properly again.
var crooked: Array[bool] = []
## Crushed by her on purpose: no splint helps, only her nursing, and she rarely bothers.
var ruined: Array[bool] = []
## Eaten. It never comes back.
var gone: Array[bool] = []
var endless := false  # she doesn't let you die any more
var on_the_floor := false  # crawling drags wounds through the dust
var blood := BLOOD_MAX
var stamina := 100.0
var adrenaline := 0.0
## Named multipliers on maximum stamina, so later systems can plug in.
var stamina_modifiers := {}
var dead := false
var cause := ""
var instant := false  # died without time to notice
var last_source := "bad luck"


func _init() -> void:
	for i in MAX_HP.size():
		hp.append(MAX_HP[i])
		fractured.append(false)
		bleed.append(Bleed.NONE)
		clot.append(0.0)
		compressed.append(false)
		wounded.append(false)
		covered.append(false)
		dirt.append(0.0)
		infection.append(0.0)
		bruised.append(0.0)
		scarred.append(0.0)
		stained.append(0.0)
		splinted.append(false)
		tied.append(false)
		crooked.append(false)
		ruined.append(false)
		gone.append(false)


func is_crushed(part: int) -> bool:
	return hp[part] <= 0.0


func damage(part: int, amount: float, source: String, full_speed := false) -> void:
	if endless and part in [Part.HEAD, Part.THORAX, Part.STOMACH]:
		amount = minf(amount, hp[part] - MAX_HP[part] * 0.3)
	if dead or amount <= 0.0 or gone[part]:
		return
	last_source = source
	hit.emit(part, amount)
	adrenaline = ADRENALINE_TIME
	var was_alive := hp[part] > 0.0
	hp[part] = maxf(0.0, hp[part] - amount)
	var share := amount / float(MAX_HP[part])
	bruised[part] = minf(1.0, bruised[part] + share * 1.4)
	if share > 0.3:
		scarred[part] = minf(1.0, scarred[part] + share * 0.6)
	if hp[part] <= 0.0:
		if part == Part.HEAD or part == Part.THORAX:
			instant = full_speed or part == Part.HEAD
			_die(source)
			return
		if was_alive:
			_set_bleed(part, Bleed.HEAVY)
			part_crushed.emit(part)
	elif amount > MAX_HP[part] * 0.3:
		_set_bleed(part, Bleed.LIGHT)
	if part >= Part.L_ARM and not fractured[part] and amount > MAX_HP[part] * 0.4:
		fractured[part] = true
		splinted[part] = false
		part_fractured.emit(part)


## coverage: how much of each part is under the weight, 0 to 1.
func crush(coverage: Array[float], force: float, source: String) -> void:
	for i in coverage.size():
		damage(i, coverage[i] * force, source, force >= INSTANT_FORCE)


## A long fall leaves next to nothing of you. It only kills someone who was badly hurt already.
func fall(speed: float) -> void:
	var over := speed - 9.0
	if over <= 0.0:
		return
	var had: Array[float] = hp.duplicate()
	var weak := battered()
	damage(Part.L_LEG, over * 7.5, "a long fall")
	damage(Part.R_LEG, over * 7.0, "a long fall")
	if speed <= LONG_FALL:
		return
	for part: int in [Part.L_ARM, Part.R_ARM]:
		damage(part, minf((speed - LONG_FALL) * 3.0, had[part] - 6.0), "a long fall")
	for part: int in [Part.STOMACH, Part.THORAX]:
		var hit := (speed - LONG_FALL) * 6.0
		damage(part, hit if weak else minf(hit, had[part] - BARELY), "a long fall")


## Too badly hurt to live through a long fall.
func battered() -> bool:
	var left := 0.0
	for i in hp.size():
		left += hp[i] / float(MAX_HP[i]) / hp.size()
	return hp[Part.THORAX] < MAX_HP[Part.THORAX] * 0.4 or left < 0.45


func tick(dt: float) -> void:
	if dead:
		return
	adrenaline = maxf(0.0, adrenaline - dt)
	var bleeding := false
	for i in bleed.size():
		if bleed[i] == Bleed.NONE or compressed[i]:
			continue
		bleeding = true
		blood -= BLEED_RATE[bleed[i]] * dt
		stained[i] = minf(1.0, stained[i] + BLEED_RATE[bleed[i]] * 1.5 * dt)
		clot[i] -= dt
		if clot[i] <= 0.0:
			_set_bleed(i, bleed[i] - 1, true)
	for i in wounded.size():
		if wounded[i] and not covered[i]:
			dirt[i] = minf(1.0, dirt[i] + dt / DIRTY_AFTER[int(on_the_floor)])
		if dirt[i] > 0.2 or infection[i] > SICK_FROM:
			infection[i] += maxf(dirt[i], 0.4) * dt / INFECTED_AFTER
			if infection[i] >= 1.0:
				_die("an infected " + PART_NAMES[i])
				return
	blood = maxf(BLOOD_LEAST, blood)
	if not bleeding:
		blood = minf(BLOOD_MAX, blood + 0.002 * dt)


## 0 to 1: how faint losing blood has made you.
func faint() -> float:
	return clampf((4.0 - blood) / (4.0 - BLOOD_LEAST), 0.0, 1.0)


func locomotion() -> Move:
	var l := is_crushed(Part.L_LEG)
	var r := is_crushed(Part.R_LEG)
	if l and r or gone[Part.L_LEG] or gone[Part.R_LEG]:
		return Move.CRAWL
	if l or r or crooked[Part.L_LEG] or crooked[Part.R_LEG]:
		return Move.LIMP
	if (fractured[Part.L_LEG] or fractured[Part.R_LEG]) and adrenaline <= 0.0:
		return Move.LIMP
	return Move.NORMAL


func can_grip(hand: int) -> bool:
	return not is_crushed(Part.L_ARM + hand)


func max_stamina() -> float:
	var chest := hp[Part.THORAX] / float(MAX_HP[Part.THORAX])
	var out := 100.0 * lerpf(0.25, 1.0, chest) * clampf((blood - 1.5) / 2.0, 0.2, 1.0)
	out *= lerpf(1.0, 0.35, fever())
	for m: float in stamina_modifiers.values():
		out *= m
	return out


func use_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)


func rest(dt: float) -> void:
	stamina = minf(max_stamina(), stamina + 15.0 * dt)


## 0 to 1: how ill the worst infection makes you.
func fever() -> float:
	return clampf((infection.max() - SICK_FROM) / (1.0 - SICK_FROM), 0.0, 1.0)


## 0 to 1. Adrenaline hides it for a while after each hit.
func pain() -> float:
	var p := 0.0
	for i in hp.size():
		p += 0.25 * (1.0 - hp[i] / float(MAX_HP[i]))
		if fractured[i]:
			p += 0.15
	return clampf(p, 0.0, 1.0) * (1.0 - clampf(adrenaline / 4.0, 0.0, 1.0))


## A crushed chest wheezes loudly enough for her to hear.
func wheeze() -> float:
	return clampf(1.0 - hp[Part.THORAX] / (MAX_HP[Part.THORAX] * 0.7), 0.0, 1.0)


## How much this part would gain from an item. 0 means not at all.
func need(kind: String, part: int) -> float:
	match kind:
		"tissue":
			return bleed[part] + (0.5 if wounded[part] and not covered[part] else 0.0)
		"bandage":
			# Made for it: it does what a tissue does, and it helps.
			return bleed[part] + (0.5 if wounded[part] and not covered[part] else 0.0) \
				+ (0.3 if hp[part] > 0.0 and hp[part] < MAX_HP[part] * 0.7 else 0.0)
		"thread":
			return float(bleed[part]) if part >= Part.L_ARM else 0.0
		"match":
			if part >= Part.L_ARM and not ruined[part] and (fractured[part] or is_crushed(part)):
				# Legs first: walking again matters more than gripping.
				return 2.0 if part >= Part.L_LEG else 1.0
		"water":
			return dirt[part] if wounded[part] and dirt[part] > 0.1 else 0.0
		"ointment":
			return infection[part]
	return 0.0


## Uses an item on `part`, or on the part that needs it most. Returns that part, or -1.
func treat(kind: String, part := -1) -> int:
	var best := part
	if part < 0:
		for i in hp.size():
			if need(kind, i) > (need(kind, best) if best >= 0 else 0.0):
				best = i
	if best < 0 or need(kind, best) <= 0.0:
		return -1
	match kind:
		"tissue":
			_set_bleed(best, maxi(0, bleed[best] - 1), true)
			covered[best] = true
		"bandage":
			bandage(best)
			if hp[best] > 0.0:
				hp[best] = minf(MAX_HP[best], hp[best] + 20.0)
		"thread":
			_set_bleed(best, Bleed.NONE, true)
			tied[best] = true
		"match":
			fractured[best] = false
			splinted[best] = true
			hp[best] = maxf(hp[best], 15.0)
		"water":
			dirt[best] = 0.0
		"ointment":
			infection[best] = 0.0
			dirt[best] = 0.0
	return best


## Bent until it gives.
func break_bone(part: int) -> void:
	if gone[part]:
		return
	fractured[part] = true
	splinted[part] = false
	bruised[part] = 1.0
	part_fractured.emit(part)


## Ground down until nothing in there is whole. The bone doesn't grow together by itself.
func ruin(part: int, source: String) -> void:
	damage(part, 999.0, source)
	fractured[part] = true
	splinted[part] = false
	ruined[part] = true


## Bitten off.
func lose(part: int, source: String) -> void:
	if gone[part]:
		return
	if hp[part] > 0.0:
		damage(part, 999.0, source)
	else:
		hit.emit(part, 30.0)
		adrenaline = ADRENALINE_TIME
		_set_bleed(part, Bleed.HEAVY)
		part_crushed.emit(part)
	ruined[part] = true
	gone[part] = true
	fractured[part] = false
	splinted[part] = false
	tied[part] = false
	infection[part] = 0.0


## What her nursing can do for a limb that she has ruined, and nothing else can.
func restore(part: int) -> void:
	if gone[part]:
		return
	ruined[part] = false
	hp[part] = maxf(hp[part], MAX_HP[part] * 0.3)
	fractured[part] = false
	splinted[part] = true


## How many arms and legs you still have.
func limbs() -> int:
	return range(Part.L_ARM, Part.R_LEG + 1).filter(func(i: int) -> bool: return not gone[i]).size()


## Someone else dressed the wound.
func bandage(part: int) -> void:
	_set_bleed(part, Bleed.NONE, true)
	covered[part] = wounded[part]
	dirt[part] = 0.0


## A night's sleep: wounds close, but crushed limbs stay crushed.
func sleep() -> void:
	for i in hp.size():
		_set_bleed(i, Bleed.NONE, true)
		if dirt[i] > 0.2:
			infection[i] = minf(0.95, infection[i] + 0.2 * dirt[i])
		elif infection[i] < SICK_FROM and hp[i] > 0.0:
			wounded[i] = false
			covered[i] = false
			infection[i] = 0.0
			tied[i] = false
		bruised[i] *= 0.65
		if hp[i] > 0.0:
			hp[i] = minf(MAX_HP[i], hp[i] + MAX_HP[i] * 0.35)
			if hp[i] >= MAX_HP[i]:
				splinted[i] = false
	blood = minf(BLOOD_MAX, blood + 1.0)
	stamina = max_stamina()


func to_dict() -> Dictionary:
	return {"hp": hp, "fractured": fractured, "blood": blood, "wounded": wounded, "covered": covered,
		"dirt": dirt, "infection": infection, "bruised": bruised, "scarred": scarred, "stained": stained,
		"splinted": splinted, "tied": tied, "crooked": crooked, "ruined": ruined, "gone": gone}


func from_dict(d: Dictionary) -> void:
	hp.assign(d.hp)
	fractured.assign(d.fractured)
	blood = d.blood
	wounded.assign(d.get("wounded", wounded))
	covered.assign(d.get("covered", covered))
	dirt.assign(d.get("dirt", dirt))
	infection.assign(d.get("infection", infection))
	bruised.assign(d.get("bruised", bruised))
	scarred.assign(d.get("scarred", scarred))
	stained.assign(d.get("stained", stained))
	splinted.assign(d.get("splinted", splinted))
	tied.assign(d.get("tied", tied))
	crooked.assign(d.get("crooked", crooked))
	ruined.assign(d.get("ruined", ruined))
	gone.assign(d.get("gone", gone))


func die_of(reason: String) -> void:
	instant = false
	_die(reason)


func _set_bleed(part: int, level: int, force := false) -> void:
	if level > bleed[part] or force:
		if level > bleed[part]:
			wounded[part] = true
			covered[part] = false
		bleed[part] = level
		clot[part] = CLOT_TIME[level]


func _die(source: String) -> void:
	if dead or endless:
		return
	dead = true
	cause = source
	died.emit(source)
