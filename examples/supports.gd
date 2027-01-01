extends Node3D
## Props live in route space. The body supplies a displacement but never
## moves its own Node3D. In the standalone example this node owns travel.
const Stage := preload("workshop/stage.gd")
const Activity := BTHumanoids.Activity
var plan: Activity
var props := Stage.new()
var crate := Stage.new()
var actor: BTHumanoids.Body
var start: Transform3D


func setup(route: Activity):
	plan = route
	if not props.get_parent():
		add_child(props)
		add_child(crate)
	crate.cursor = 0
	crate.scale_unit = plan.rig.height / 1.74
	crate.draw_case(Vector3.ZERO, plan.rig.height / 1.74)
	crate.hide()


func follow(body: BTHumanoids.Body):
	actor = body
	setup(body.activity)
	process_priority = body.process_priority + 1
	start = body.transform
	transform = start
	_process(0.)


func _process(_delta: float):
	if is_instance_valid(actor):
		actor.transform = start * actor.displacement
		update_pose(actor)


func update_pose(body: BTHumanoids.Body):
	var pose := body.pose
	var c := plan.at(body.elapsed)
	var unit := plan.rig.height / 1.74
	props.cursor = 0
	props.scale_unit = unit
	props.transform = Activity.convert_frame(c.frame).rotated_local(Vector3.UP, PI)
	crate.visible = pose.has_prop
	if pose.has_prop:
		crate.transform = body.prop_transform.rotated_local(Vector3.UP, PI)
	var p: Vector3 = pose.root.origin
	if c.kind != &"stairs":
		for i in range(-6, 7):
			var z := (floorf(p.z * 4.) + i) * .25
			props.piece("line", "34495f", Vector3(p.x, -.004, z), Vector3(1.28, .003, .007))
		var flat: Vector3 = pose.root * pose.pelvis
		flat.y = -.007
		props.piece("ball", "111d2b", flat, Vector3(.44, .004, .40) * unit)
	match c.kind:
		&"place", &"pick":
			# Lower the platform flush before the first loaded step.
			var h: float = c.target.y - .164 * unit
			var phase: float = (body.elapsed - c.start) / c.seconds
			if c.kind == &"place":
				phase = 1. - phase
			h *= smoothstep(.97, .62, phase)
			if h > .001:
				props.piece("cube", "324863", Vector3(c.target.x, h * .5, c.target.z), Vector3(.40 * unit, h, .27 * unit))
		&"seat":
			props.piece("cube", "bb804e", c.target - Vector3(0., .024, .025), Vector3(.49, .048, .32))
			for i in [-1., 1.]:
				for j in [-1., 1.]:
					props.piece("cube", "445973", c.target + Vector3(.205 * i, -.5 * c.target.y, .125 * j - .025), Vector3(.036, c.target.y, .036))
		&"stairs":
			var path: Activity.Steps = c.path
			var depth := path.anchors[1].origin.z
			for anchor in path.anchors:
				var center: Vector3 = anchor.origin + Vector3.BACK * plan.rig.foot * (.5 - BTHumanoids.Motion.ANKLE_OFFSET)
				props.piece("cube", "3d536b", center - .045 * Vector3.UP, Vector3(.86, .09, depth))
				props.piece("cube", "efae62", center - Vector3(0., .0095, depth * .5 - .009), Vector3(.86, .02, .018))
		&"ladder":
			for side in [-1., 1.]:
				var end: Vector3 = c.bars[-1] + Vector3(side * .37, .07, 0.)
				props.link(Vector3(end.x, 0., end.z), end, .047, "526982", "rod")
			for bar in c.bars:
				props.bar(bar - Vector3.RIGHT * .37, bar + Vector3.RIGHT * .37)
	for i in range(props.cursor, props.pool.size()):
		props.pool[i].hide()
