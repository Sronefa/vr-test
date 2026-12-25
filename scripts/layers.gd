class_name Layers
extends RefCounted
## Physics layer bits.

const WORLD := 1
const CLIMB := 2
const ITEM := 4
const FOOT := 8
const PLAYER := 16
const HOUSE := 64  # the walls of the place she keeps you in
const TINY := 32  # crumbs that only hands notice

## Render layers: everything, and what the lamp in the mouse hole shines on.
const BY_LAMP := 3
const LAMP := 2
