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
## What a blurred picture of the room is made of, see FaceGoo. No other camera sees this bit.
const BLURRED := 1 << 20
## Only on pictures that you take: your own face, which you never see yourself. See Snapper.
const PICTURE := 1 << 21


## Whatever is large below `node` shows in blurred pictures, and nothing else of it.
static func in_blur(node: Node, larger := 3.0) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.layers == FaceGoo.HIDDEN:
			continue
		var size := (m.global_transform * m.get_aabb()).size
		if maxf(size.x, maxf(size.y, size.z)) > larger:
			m.layers |= BLURRED
