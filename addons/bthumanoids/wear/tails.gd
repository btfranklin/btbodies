extends "cloth.gd"
## Split coat pinned at the belt. Each strip follows its own thigh.
var breadth: float
var depth: float
var radius: float
var thigh: float


func _init(measures: Dictionary, color: Color):
	super(measures, color)
	thigh = measures.thigh_length
	radius = .103 * measures.thigh_scale * unit
	breadth = measures.hip_span * .5 + (.097 + .05 * measures.hip_scale) * unit
	# A deep waist can extend past the thigh capsules during pickup.
	var seat_ease := .18 * maxf(0., measures.hip_scale - .06)
	seat_ease += .035 * maxf(0., measures.waist_scale - 1.15)
	depth = (.139 + measures.hip_scale * .11 + seat_ease) * unit


func apply(pose: Dictionary, belt: Transform3D, level: int, moving: bool, cutaway: bool,
		history := Callable(), obstacles := {}):
	grid(level)
	var force: Vector3 = obstacles.get("force", Vector3.ZERO) * (1. - .64 * fabric.bend)
	var impulse := lag(pose, history) if moving else Vector3.ZERO
	var x := belt.basis.x
	var z := belt.basis.z
	var bend := smoothstep(.15, .82, pose.chest.y.z)
	var seat: Vector3 = pose.get("seat", Vector3.DOWN * 2.)
	var sitting := smoothstep(.48, .08, pose.pelvis.y - seat.y)
	var has_pack := obstacles.has("pack")
	var pack: Transform3D = obstacles.pack.inverse() if has_pack else Transform3D.IDENTITY
	var rail: PackedVector3Array = obstacles.get("rail", PackedVector3Array())
	var has_rail := not rail.is_empty()
	var has_seat := pose.has("seat")
	var resistance: float = .44 * fabric.bend
	var stretch: float = fabric.stretch
	var hem := draft.coat_length if draft else .438 * unit
	var margin: float = fabric.thickness + .003 * ease * unit
	# Flexible fabric can bow between links during a forward swing. Reserve
	# the extra travel of the free length at the seat, fading toward the knee.
	var bow: float = .44 * unit * maxf(fabric.stretch - .03, 0.)
	for s in 2:
		var side := s * 2. - 1.
		var leg: Dictionary = pose.sides[s]
		var hip: Vector3 = leg.hip
		var wrist: Vector3 = leg.wrist
		var axis: Vector3 = (leg.knee - hip).normalized()
		var retreat := smoothstep(.14, .48, -axis.z)
		var reach := clampf(axis.z, -.95, .36)
		var extension := 1. + stretch * absf(impulse[s])
		# Let a hanging hand press the flap toward the thigh. Fade the
		# pressure when reaching across the body or swinging clear of it.
		var outside := x * side
		var palm: Vector3 = leg.hand
		var fingers := palm.lerp(wrist, -.76)
		var contact := smoothstep(.068 * unit, .14 * unit, (palm - hip).dot(outside))
		for col in columns:
			var u := float(col) / (columns - 1)
			var angle := u * 2.03
			var lateral := sin(angle)
			var rear := cos(angle)
			var edge := x * lateral * side - z * rear
			var length := hem - .146 * unit * pow(u, 3.)
			var step := length / (rows - 1) * extension
			lengths[s * columns + col] = step
			var start := s * columns * rows + col
			var p := belt.origin + x * side * lateral * breadth * .83 - z * rear * depth * .78
			points[start] = p
			var previous := Vector3.DOWN
			var back := maxf(0., rear)
			var hip_pull := .38 * bend * back
			var seat_pull := .15 * back * retreat
			for j in range(1, rows):
				var f := float(j) / (rows - 1)
				var flare := .56 * (1. - smoothstep(.0, .15 * unit, (j - 1) * step))
				var pull := flare + .04 + .08 * ease + .06 * f + hip_pull
				# Leave room for the seat above the retreating thigh in a run.
				pull += seat_pull * (1. - smoothstep(.34, .72, f))
				var travel := reach * smoothstep(.22, .72, f)
				var direction := Vector3.DOWN + edge * pull + z * (travel + impulse[s] * .48 * f)
				direction += force * f
				direction += x * (side * .06 + impulse.z * .68 * f)
				direction.z -= .95 * sitting
				if j > 1:
					direction = direction.normalized().lerp(previous, resistance)
				var q := p + direction.normalized() * step
				var hand := Geometry3D.get_closest_point_to_segment(q, wrist, fingers)
				var separation := hand - q
				var gap_to_hand := separation.dot(outside) - .046 * unit
				if gap_to_hand < 0.:
					var pressure := contact * smoothstep(.166 * unit, .061 * unit, separation.slide(outside).length())
					q = project_link(p, q, -outside, gap_to_hand * pressure, step)
				var gap := 0.
				for iteration in 5:
					if has_pack and j == 1:
						# Slide underneath the bottom of the mounted pack.
						var local := pack * q
						var bottom := local.y + .119 * unit + margin
						if bottom > 0. and absf(local.x) < .112 * unit and local.z < .01 * unit:
							q = project_link(p, q, -pack.basis.transposed().y, -bottom, step)
					if has_rail:
						q = clear_rail(p, q, rail, step)
					if has_seat and absf(q.x) < .252 and q.z >= seat.z - .196:
						var height := q.y - seat.y - .006 - margin
						if height < 0.:
							q = project_link(p, q, Vector3.UP, height, step)
					# The tapered thigh envelope includes the trouser layer.
					var along := clampf((q - hip).dot(axis), 0., thigh)
					var delta := q - (hip + along * axis)
					var room := radius * lerpf(1.31, .97, smoothstep(0., .31 * unit, along))
					if bow > 0.:
						room += bow * smoothstep(.32 * unit, .11 * unit, along)
					gap = delta.length() - room - margin
					if gap >= -.00001:
						break
					q = project_link(p, q, delta.normalized(), gap, step)
				var index := start + j * columns
				points[index] = q
				clearances[index] = gap
				previous = (q - p).normalized()
				p = q
	publish(cutaway)
