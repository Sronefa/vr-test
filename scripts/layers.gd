class_name Layers
extends RefCounted
## Physics layer bits.

const WORLD := 1
const CLIMB := 2
const ITEM := 4
const FOOT := 8
const PLAYER := 16

## Render layers: your own face, which only mirrors show, and what only you see.
const FACE := 1 << 10
const SEEN_BY_YOU := 1 << 11
