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
	var impulse := lag(pose, history) if moving else Vector3.ZERO
	var x := belt.basis.x
	var z := belt.basis.z
	var bend := smoothstep(.15, .82, pose.chest.y.z)
	var seat: Vector3 = pose.get("seat", Vector3.DOWN * 2.)
	var sitting := smoothstep(.48, .08, pose.pelvis.y - seat.y)
	var pack: Transform3D = obstacles.get("pack", Transform3D.IDENTITY).inverse()
	var margin: float = fabric.thickness + .003 * ease * unit
	# Flexible fabric can bow between links during a forward swing. Reserve
	# the extra travel of the free length at the seat, fading toward the knee.
	var bow: float = .44 * unit * maxf(fabric.stretch - .03, 0.)
	for s in 2:
		var side := s * 2. - 1.
		var leg: Dictionary = pose.sides[s]
		var axis: Vector3 = (leg.knee - leg.hip).normalized()
		# Let a hanging hand press the flap toward the thigh. Fade the
		# pressure when reaching across the body or swinging clear of it.
		var outside := x * side
		var palm: Vector3 = leg.hand
		var contact := smoothstep(.068 * unit, .14 * unit, (palm - Vector3(leg.hip)).dot(outside))
		for col in columns:
			var u := float(col) / (columns - 1)
			var angle := u * 2.03
			var lateral := sin(angle)
			var rear := cos(angle)
			var edge := x * lateral * side - z * rear
			var length := (draft.coat_length if draft else .438 * unit) - .146 * unit * pow(u, 3.)
			var step: float = length / (rows - 1) * (1. + fabric.stretch * absf(impulse[s]))
			lengths.append(step)
			var start := s * columns * rows + col
			var p := belt.origin + x * side * lateral * breadth * .83 - z * rear * depth * .78
			points[start] = p
			var previous := Vector3.DOWN
			for j in range(1, rows):
				var f := float(j) / (rows - 1)
				var flare := .56 * (1. - smoothstep(.0, .15 * unit, (j - 1) * step))
				var pull := flare + .04 + .08 * ease + .06 * f + .38 * bend * maxf(0., rear)
				# Leave room for the seat above the retreating thigh in a run.
				pull += .15 * maxf(rear, 0.) * smoothstep(.14, .48, -axis.z) * (1. - smoothstep(.34, .72, f))
				var travel := clampf(axis.z, -.95, .36) * smoothstep(.22, .72, f)
				var direction := Vector3.DOWN + edge * pull + z * (travel + impulse[s] * .48 * f)
				direction += x * (side * .06 + impulse.z * .68 * f)
				direction.z -= .95 * sitting
				if j > 1:
					direction = direction.normalized().lerp(previous, .44 * fabric.bend)
				var q := p + direction.normalized() * step
				var hand := Geometry3D.get_closest_point_to_segment(q, leg.wrist, palm.lerp(leg.wrist, -.76))
				var separation := hand - q
				var gap_to_hand := separation.dot(outside) - .046 * unit
				if gap_to_hand < 0.:
					var pressure := contact * smoothstep(.166 * unit, .061 * unit, separation.slide(outside).length())
					q = project_link(p, q, -outside, gap_to_hand * pressure, step)
				var gap := 0.
				for iteration in 5:
					if obstacles.has("pack") and j == 1:
						# Slide underneath the bottom of the mounted pack.
						var local := pack * q
						var bottom := local.y + .119 * unit + margin
						if bottom > 0. and absf(local.x) < .112 * unit and local.z < .01 * unit:
							q = project_link(p, q, -pack.basis.transposed().y, -bottom, step)
					if obstacles.has("rail"):
						q = clear_rail(p, q, obstacles.rail, step)
					if absf(q.x) < .252 and q.z >= seat.z - .196:
						var height := q.y - seat.y - .006 - margin
						if height < 0.:
							q = project_link(p, q, Vector3.UP, height, step)
					# The tapered thigh envelope includes the trouser layer.
					var along := clampf((q - Vector3(leg.hip)).dot(axis), 0., thigh)
					var delta: Vector3 = q - (leg.hip + along * axis)
					var room := radius * lerpf(1.31, .97, smoothstep(0., .31 * unit, along))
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
