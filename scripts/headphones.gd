class_name Headphones
## Her headphones, on the sideboard. Each cup has room for one of you: in there you hear
## almost nothing, which is good for your mind, and bad when she comes.

const AT := Vector3(47.0, 12.0, 74.7)  # layout units: the open end, at the edge you climb
const SIZE := 0.8
const CUP := Vector3(1.1, 0.78, -1.7)  # where you sit, in the space of the model; the other one is its mirror image
const ROOM := Vector3(0.36, 1.6, 0.75)  # half of it, from the seat up
const CALM := 1.8  # times as much good as anywhere else


static func place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * SIZE), AT)


static func build(k: Kitchen) -> void:
	var look := Toon.thing("headphones")
	look.transform = Transform3D(place().basis, Vector3.ZERO)
	k.deco(look, AT)
	k.shell(look)
	for side: float in [-1.0, 1.0]:
		# A flat place on the padding, and the padding below it is soft enough to climb.
		var seat := place() * (CUP * Vector3(side, 1, 1))
		k.big(seat - Vector3(0, 0.3, 0), Vector3(0.9, 0.3, 0.44), null)
		var lip := place() * Vector3(0.84 * side, 0, CUP.z)
		var inward := (seat - lip) * Vector3(1, 0, 1)
		k.climb(lip * Kitchen.K, Vector3(0.8, 0.62, 0.2) * Kitchen.K, null, seat.y * Kitchen.K, inward * 1.6)


## Is `p` in one of the cups?
static func inside(p: Vector3) -> bool:
	var at := place().affine_inverse() * (p / Kitchen.K)
	return absf(absf(at.x) - CUP.x) < ROOM.x and at.y > CUP.y - 0.1 and at.y < CUP.y + ROOM.y and absf(at.z - CUP.z) < ROOM.z
