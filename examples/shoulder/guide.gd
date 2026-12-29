extends "res://addons/btbodies/anatomy.gd"
## Simplified shoulder landmarks. The shaft is the workshop's humerus.
const Shoulder := preload("res://addons/btbodies/human/shoulder.gd")
const COLLAR := "ffbd75"
const BLADE := "62dbc9"
const RIB := "58728c"
var plate := MeshInstance3D.new()


func _ready():
	prepare()
	# A rigid plate inside the three moving scapular landmarks.
	var surface := ImmediateMesh.new()
	var fill := StandardMaterial3D.new()
	fill.albedo_color = Color("267e80")
	fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, fill)
	for v in [Shoulder.BLADE_TIP, Shoulder.NECK, Shoulder.BLADE_ROOT, Shoulder.AC]:
		surface.surface_add_vertex(v * .001)
	surface.surface_end()
	plate.mesh = surface
	add_child(plate)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_energy = 1.15
	get_parent().add_child(light)


func draw_rig(patch: Shoulder, bones: Dictionary):
	cursor = 0
	var sternum := patch.sternum * .001
	var clavicle: Transform3D = bones.clavicle
	var scapula: Transform3D = bones.scapula
	var arm: Transform3D = bones.arm
	var pivot := (clavicle * Shoulder.AC) * .001
	plate.transform = Transform3D(scapula.basis, scapula.origin * .001)
	var root := (scapula * Shoulder.BLADE_ROOT) * .001
	var tip := (scapula * Shoulder.BLADE_TIP) * .001
	var socket := arm.origin * .001
	# Quiet fixed landmarks make the socket's translation legible.
	var spine := Vector3(sternum.x - .015, .0, -.05)
	link(spine + UP * .14, spine - UP * .23, .016, RIB, "rod")
	for i in 5:
		var a := spine - UP * (.009 + .035 * i)
		var previous := a
		for j in range(1, 13):
			var t := float(j) / 12.
			var rib := a.lerp(sternum - UP * (.044 + .035 * i), t)
			rib += RIGHT * (.083 + .008 * i) * sin(t * PI)
			rib.z -= .018 * sin(t * TAU)
			link(previous, rib, .006, RIB, "rod")
			previous = rib
	link(sternum, sternum - UP * .19, .013, RIB, "rod")
	var bend := (clavicle * Vector3(-75, 20, 41)) * .001
	link(sternum, bend, .013, COLLAR, "rod")
	link(bend, pivot, .013, COLLAR, "rod")
	joint(sternum, .019, COLLAR)
	joint(bend, .013, COLLAR)
	joint(pivot, .019, COLLAR)
	var neck := (scapula * Shoulder.NECK) * .001
	link(root, pivot, .014, BLADE, "rod")
	link(root, tip, .007, BLADE, "rod")
	link(neck, tip, .009, BLADE, "rod")
	link(neck, pivot, .016, BLADE, "rod")
	link(neck, socket, .024, BLADE, "rod")
	for p in [root, tip, neck]:
		joint(p, .014, BLADE)
	part("humerus", socket, arm.basis, Vector3(1., patch.length_mm / 300., 1.))
