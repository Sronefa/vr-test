class_name DollhouseFar
extends MeshInstance3D
## The dollhouse from across the room: everything you can see from outside in a single mesh,
## and large furniture behind the windows as plain boxes. The real one has over two hundred
## parts, far too many to draw all the time only because it stands on the counter.

const LARGE := 0.8  # metres; smaller things indoors are left out
const SIMPLE := 40  # corners a mesh may have and still go in as it is

var _tool := SurfaceTool.new()


## Call this before the parts of the house are fused, then done().
func take(root: Node3D, leave_out: Array[Node]) -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var paint := m.material_override as ShaderMaterial
		if paint == null or paint.shader != Toon.SHADER or m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		if leave_out.any(func(n: Node) -> bool: return n == m or n.is_ancestor_of(m)):
			continue
		var at := Transform3D.IDENTITY
		var n: Node = m
		while n != root:
			at = (n as Node3D).transform * at
			n = n.get_parent()
		var box := at * m.mesh.get_aabb()
		if _indoors(box) and maxf(box.size.x, maxf(box.size.y, box.size.z)) < LARGE:
			continue
		_add(m.mesh, at, paint.get_shader_parameter("color"))


func done() -> void:
	mesh = _tool.commit()
	var paint := ShaderMaterial.new()
	paint.shader = Toon.SHADER_DOLL
	paint.set_shader_parameter("painted", true)
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _indoors(box: AABB) -> bool:
	if box.position.y > Dollhouse.ATTIC - 0.1:
		return box.end.z < 2.2 and box.position.z > -2.2 and absf(box.get_center().x) < 3.1
	for r: Rect2 in Dollhouse.ROOMS.values():
		if r.encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
			return true
	return false


func _add(what: Mesh, at: Transform3D, color: Color) -> void:
	var arrays := what.surface_get_arrays(0)
	if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > SIMPLE:
		var around := what.get_aabb()
		at = at.translated_local(around.get_center())
		var plain := BoxMesh.new()
		plain.size = around.size
		arrays = plain.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := at.basis.inverse().transposed()
	_tool.set_color(color)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		_tool.set_normal((turn * ways[i]).normalized())
		_tool.add_vertex(at * points[i])
