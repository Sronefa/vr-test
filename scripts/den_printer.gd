class_name DenPrinter
extends Workshop
## The whole printer, in the mouse hole. It prints like the one in the dollhouse, on the
## current of your battery. Without any it waits, and nothing is lost.

var den: Den
var _item: Item


func _init() -> void:
	whir = "whirr"


## Nobody takes this one apart, so each part can be a single mesh.
func fuse_parts() -> void:
	for p: String in PARTS:
		if p != "frame":
			for hidden in _screws[p].get_children():
				hidden.free()
		Toon.paint(_nodes[p], [_heap])


func reset() -> void:
	super()
	for p: String in PARTS:
		parts[p] = FIXED
	_drawer.visible = false
	lid.visible = false
	show_parts()
	stand(null)


## Takes the place of the thing you dragged in, or gives it back.
func stand(item: Item) -> void:
	var ready_ := item != null and item.freeze
	if is_instance_valid(_item) and (_item != item or not ready_):
		_item._visual.visible = true
	_item = item if ready_ else null
	visible = ready_
	if not ready_:
		return
	_item._visual.visible = false
	global_transform = item.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -DenGear.PRINTER.y / 2.0, 0)) * Transform3D(Basis.IDENTITY, -SPOT)
	_lamp_paint.albedo_color = Color("5cff8a") if den.runs("den_printer") else (Color("ff3a4a") if den.powered() else Color("4a4458"))


func works() -> bool:
	return visible and den != null and den.runs("den_printer")


func printing() -> bool:
	return works() and not job.is_empty() and not job.stuck


func at_funnel(p: Vector3) -> bool:
	return visible and p.distance_to(to_global(SPOT + HOPPER)) < 0.36


func work(dt: float) -> void:
	if works():
		_print(null, den.game, dt)
	else:
		_quiet()


## What it was at when you last saved.
func go_on(was: Dictionary) -> void:
	if was.is_empty():
		return
	order(was.kind, was.whole, 0, 0)
	orders.clear()
	job.merge(was, true)
	_grow()


func _disturb(_c: Captivity, _seconds: float) -> void:
	pass  # the mouse hole tells her by itself


func wall_in(_c: Captivity) -> void:
	pass
