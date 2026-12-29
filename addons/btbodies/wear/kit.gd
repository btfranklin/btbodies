extends Node3D
## Rigid pieces clip to the belt and the back of the shoulder straps.
## Model space is metres at 1.74 m reference height.
const LEATHER := Color("633b28")
const FLAP := Color("91593a")
const EDGE := Color("442b24")
const BRASS := Color("ddab5e")
const CANVAS := Color("b39464")
static var parts := {}
var pack := Node3D.new()
var holster := Node3D.new()
var fine: Array[MeshInstance3D] = []


func piece(parent: Node3D, color: Color, at: Vector3, size: Vector3, round_part := false, small := false):
	var key := [color, round_part]
	if not parts.has(key):
		var mesh: PrimitiveMesh
		if round_part:
			var barrel := CylinderMesh.new()
			barrel.radial_segments = 12
			barrel.rings = 1
			barrel.height = 1.
			mesh = barrel
		else:
			mesh = BoxMesh.new()
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .42 if color == BRASS else .85
		mesh.material = material
		parts[key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = parts[key]
	node.scale = size * .001
	node.position = at * .001
	parent.add_child(node)
	if small:
		fine.append(node)
	return node


func _init():
	add_child(pack)
	add_child(holster)
	piece(pack, EDGE, Vector3(0,0,-37), Vector3(222,238,87))
	piece(pack, CANVAS, Vector3(0,-4,-48), Vector3(213,227,94))
	piece(pack, FLAP, Vector3(0,61,-94), Vector3(217,100,14))
	piece(pack, CANVAS, Vector3(0,131,-43), Vector3(78,256,78), true).rotation.z = PI * .5
	for sign_x in [-1, 1]:
		var x: float = 74. * sign_x
		piece(pack, LEATHER, Vector3(x,0,-103), Vector3(20,222,9))
		piece(pack, LEATHER, Vector3(x,131,-43), Vector3(81,22,81), true).rotation.z = PI * .5
		piece(pack, BRASS, Vector3(x,2,-110), Vector3(27,22,8), false, true)
		piece(pack, EDGE, Vector3(x,2,-114), Vector3(14,11,3), false, true)
	# A closed tool holster, with the brass cap of its survey tube exposed.
	piece(holster, EDGE, Vector3(0,-42,24), Vector3(82,134,51))
	piece(holster, FLAP, Vector3(0,-52,34), Vector3(79,114,43))
	piece(holster, BRASS, Vector3(0,22,30), Vector3(42,38,42), true)
	piece(holster, LEATHER, Vector3(0,-14,55), Vector3(84,40,9))
	piece(holster, BRASS, Vector3(0,-15,61), Vector3(14,14,6), false, true)


func apply(back: Transform3D, hip: Transform3D, unit: float, items: Dictionary, level: int, cutaway: bool):
	pack.visible = items.pack and not cutaway
	holster.visible = items.holster and level < 3
	if pack.visible:
		pack.transform = back.scaled_local(Vector3.ONE * unit)
	if holster.visible:
		holster.transform = hip.scaled_local(Vector3.ONE * unit)
	for node in fine:
		node.visible = level == 1
