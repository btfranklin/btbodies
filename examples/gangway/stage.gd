extends Node3D
## Sample a course into a scene. Capture tools can supply their own view.
const Case := preload("res://examples/workshop/stage.gd")
const Flip := BTHumanoids.Activity.FLIP
const CONTACT_COLORS := [Color("ffbb74"), Color("55e0c1")]

var body: BTHumanoids.Body
var animate_head := true
var course: RefCounted
var props := Case.new()
var supports := {}
var contacts: Array[Node3D] = []
var show_contacts := false:
	set(value):
		show_contacts = value
		_update_contacts()


func setup(actor: BTHumanoids.Body, trial: RefCounted) -> void:
	body = actor
	add_child(body)
	add_child(props)
	props.draw_case(Vector3.ZERO, body.rig.height / 1.74)
	for i in 2:
		var marker := Node3D.new()
		add_child(marker)
		var tip := SphereMesh.new()
		tip.radius = .023
		tip.height = .046
		_mesh(marker, tip, _marker_material(CONTACT_COLORS[i]))
		var normal := CylinderMesh.new()
		normal.top_radius = .004
		normal.bottom_radius = .006
		normal.height = .13
		var stem := _mesh(marker, normal, _marker_material(CONTACT_COLORS[i]))
		stem.position.y = normal.height * .5
		contacts.append(marker)
	set_course(trial)


func set_course(trial: RefCounted) -> void:
	course = trial
	props.visible = course.loaded
	for support in supports.values():
		support.hide()
	# Keep all motion on the same sampling clock, including the portrait.
	body.follow(course.plan)
	body.playing = false
	sample(0.)


func sample(seconds: float) -> void:
	if body.activity:
		body.seek_time(seconds)
	body.transform = body.displacement
	var head := body.get_head()
	if animate_head and head and head.has_method("sample_at"):
		head.call("sample_at", seconds)
	_update_supports(seconds)
	if course.loaded:
		props.transform = course.case_at(seconds, body.pose)
	_update_contacts()


func _update_supports(seconds: float) -> void:
	for sample_data: Dictionary in course.geometry(seconds):
		var surface: Node3D = supports.get(sample_data.id)
		if not surface:
			surface = _make_support(sample_data.id, sample_data.color)
			supports[sample_data.id] = surface
		surface.transform = sample_data.frame
		surface.scale = sample_data.size
		if not surface.visible:
			surface.show()


func _make_support(id: String, color: Color) -> Node3D:
	var surface := Node3D.new()
	surface.name = id.validate_node_name()
	add_child(surface)
	var slab := BoxMesh.new()
	slab.size = Vector3.ONE
	_mesh(surface, slab, _material(color))
	# This paint follows the support's transform and remains visible
	# at shallow view angles.
	if id in ["ramp", "gangway", "deck"]:
		var wear := _material(color.lerp(Color("dce7eb"), .30))
		var seam := BoxMesh.new()
		seam.size = Vector3(.94, .006, .005)
		for i in range(1, 10):
			var stripe := _mesh(surface, seam, wear)
			stripe.position = Vector3(0., .504, i * .10 - .5)
		var edge := BoxMesh.new()
		edge.size = Vector3(.016, .006, .995)
		var paint := _material(color.lerp(Color("f4af57"), .62))
		for side in [-1., 1.]:
			var band := _mesh(surface, edge, paint)
			band.position = Vector3(side * .467, .504, 0.)
	return surface


func _update_contacts() -> void:
	if not body:
		return
	for i in contacts.size():
		var marker := contacts[i]
		var side: Dictionary = body.pose.sides[i]
		marker.visible = show_contacts and side.get("planted", false) and side.has("pivot")
		if marker.visible:
			marker.position = body.transform * (Flip * side.pivot)
			var normal: Vector3 = body.transform.basis * (Flip * side.get("support_normal", Vector3.UP))
			marker.basis = Basis(Quaternion(Vector3.UP, normal.normalized()))


func _mesh(parent: Node3D, mesh: Mesh, finish: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = finish
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = .92
	return finish


func _marker_material(color: Color) -> StandardMaterial3D:
	var finish := _material(color)
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.no_depth_test = true
	return finish
