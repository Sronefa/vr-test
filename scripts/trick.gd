class_name Trick
extends RefCounted
## Something she can take into her head: an ambush, a look under the sofa, a sock that moves.
##
## This is where new content plugs into her behaviour. Extend this class, put your actions in
## tick(), and add one to `friend.tricks`. From then on she draws it between her chores, and
## what she has never done is likelier. For something she reacts to at once, look out for it
## in watch() and call `her.perform(self)`.

var id := ""


## How much she feels like it: 0 is not now, 1 is normal.
func appeal(_her: Friend) -> float:
	return 0.0


## Each moment while she is up and about and not in a trick.
func watch(_her: Friend, _dt: float) -> void:
	pass


func begin(_her: Friend) -> void:
	pass


## True once it is over.
func tick(_her: Friend, _dt: float) -> bool:
	return true


## Whenever she leaves it, for whatever reason. Clean up here.
func stop(_her: Friend) -> void:
	pass


## Noises don't distract her from it.
func deaf() -> bool:
	return false


## She sits or lies down for it, and stays there until it says otherwise.
func seated() -> bool:
	return false


## Nothing does, not even the sight of you.
func blind() -> bool:
	return false
