class_name Layers
extends RefCounted
## Physics layer bits.

const WORLD := 1
const CLIMB := 2
const ITEM := 4
const FOOT := 8
const PLAYER := 16
const TINY := 32  # crumbs that only hands notice
const LEDGE := 64  # flaps at the top of a climb: they carry you, but never stop you on the way up
const HOUSE := 128  # the walls of the place she keeps you in

## Render layers: everything, and what the lamp in the mouse hole shines on.
const BY_LAMP := 3
const LAMP := 2
