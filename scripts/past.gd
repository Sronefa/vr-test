class_name Past
extends RefCounted
## What has happened between you and her in this run, for what she says about it. Whoever does
## something worth remembering calls friend.past.note("lost"). Talk reads it through facts().

const COUNTED := ["caught", "escaped", "lost", "won", "visits", "broke", "obeyed", "refused"]  # and did_ with the name of an act

var counts := {}  # what: how often
var kept_since := -1  # the day she first caught you, or -1
var day := 1  # set by Game


func note(what: String, times := 1) -> void:
	counts[what] = int(counts.get(what, 0)) + times


func times(what: String) -> int:
	return counts.get(what, 0)


func caught() -> void:
	note("caught")
	if kept_since < 0:
		kept_since = day


## Whole days since she first had you.
func kept() -> int:
	return 0 if kept_since < 0 else maxi(0, day - kept_since)


## How far she goes: 0 she teases, 1 she is mean, 2 cruel, 3 there is nothing she wouldn't say.
## It grows with the days she has had you, and with how often she has come to see you.
func cruelty() -> int:
	return clampi(floori(kept() * 0.8 + times("visits") / 9.0 + maxi(0, times("caught") - 1) * 0.7), 0, 3)


## Everything a line can ask for, see Talk. What isn't there counts as 0.
func facts(f: Friend) -> Dictionary:
	var out := counts.duplicate()
	out.day = day
	out.kept = kept()
	out.knows = int(f.knows)
	var you := f.player
	var h := you.health
	out.leg = int(h.fractured[BodyHealth.Part.L_LEG]) + int(h.fractured[BodyHealth.Part.R_LEG])
	out.arm = int(h.fractured[BodyHealth.Part.L_ARM]) + int(h.fractured[BodyHealth.Part.R_ARM])
	out.broken = out.leg + out.arm
	for i in h.bleed.size():
		out.bleeding = int(out.get("bleeding", 0)) + int(h.bleed[i] > 0)
	for what: String in ["saliva", "snot", "dirt"]:
		out[what] = int(you.marks.get(what) > 0.1)
	for what: String in ["costume", "collar", "bell"]:
		out[what] = int(bool(you.marks.get(what)))
	out.hungry = int(you.needs.level.food < 30.0)
	out.thirsty = int(you.needs.level.water < 30.0)
	out.tired = int(you.needs.level.energy < 25.0)
	out.passouts = you.mind.blackouts
	out.lost_it = int(you.mind.share() < 0.3)
	out.dirty_feet = int(f.dirt > 0.45)
	out.night = int(f.wits.hour > 0.8)
	out.morning = int(f.wits.hour < 0.25)
	return out


func to_dict() -> Dictionary:
	return {counts = counts, kept_since = kept_since}


func from_dict(d: Dictionary) -> void:
	counts = d.get("counts", {})
	kept_since = d.get("kept_since", -1)
