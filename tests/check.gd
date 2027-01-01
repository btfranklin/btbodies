extends SceneTree
const Motion = preload("res://addons/bthumanoids/motion.gd")


func _initialize():
	for index in 6:
		var rig := Motion.new(
			Seedpath.create(2857927792).child("person", "port/%02d" % index), index
		)
		var minimum := 100.
		var max_delta := 0.
		var drift := 0.
		var max_change := 0.
		var high := 0.
		var low := 10.
		var lo_knee := 180.
		var hi_knee := 0.
		var previous := rig.walk(-.001)
		var sole := [rig.step(.25, -1.), rig.step(.25, 1.)]
		var first := [rig.step(0., -1.), rig.step(0., 1.)]
		var start := Time.get_ticks_usec()
		for i in 1001:
			var p := i * .001
			var body := rig.walk(p)
			high = maxf(high, body.pelvis.y)
			low = minf(low, body.pelvis.y)
			var leg: Dictionary = body.sides[0]
			var angle := rad_to_deg((leg.knee - leg.hip).angle_to(leg.ankle - leg.knee))
			lo_knee = minf(lo_knee, angle)
			hi_knee = maxf(hi_knee, angle)
			for j in 2:
				var l: Dictionary = body.sides[j]
				var phase := fposmod(p + .5 * j, 1.)
				var travel := Vector3.BACK * rig.stride
				if phase <= .35:
					drift = maxf(drift, (l.heel + travel * phase).distance_to(first[j].heel))
				if phase >= .115 and phase <= .60:
					drift = maxf(drift, (l.toe + travel * (phase - .25)).distance_to(sole[j].toe))
				for point in [l.ankle, l.hip, l.knee, l.shoulder, l.elbow, l.wrist, l.hand]:
					if not point.is_finite():
						quit(1)
						return
				# Allow a thigh radius and an inward curl of the fingers.
				var gap: float = (l.wrist.x - l.hip.x) * (2 * j - 1)
				assert(gap >= .073 * rig.height)
				max_delta = maxf(max_delta, absf(l.shoulder.distance_to(l.elbow) - rig.arm * .535))
				max_delta = maxf(max_delta, absf(l.elbow.distance_to(l.wrist) - rig.arm * .465))
				minimum = minf(minimum, minf(l.toe.y, minf(l.ball.y, l.heel.y)))
				max_delta = maxf(max_delta, absf(l.hip.distance_to(l.knee) - rig.thigh))
				max_delta = maxf(max_delta, absf(l.ankle.distance_to(l.knee) - rig.shin))
				max_change = maxf(max_change, l.knee.distance_to(previous.sides[j].knee))
			if index == 0 and i % 50 == 0:
				print("%.2f knee %.1f hip %.3f toe %.3f" % [p, angle, body.pelvis.y, leg.toe.y])
			previous = body
		print(
			(
				"%s | %.1f cm | %.3f stride | %.3f s | %.3f mm length error | %.3f mm drift | %.3f mm min | %.2f cm rise | %.1f to %.1f deg | %.1f mm max step | %.1f us"
				% [
					Motion.TYPES[index][0],
					rig.height * 100,
					rig.stride,
					rig.period,
					max_delta * 1000,
					drift * 1000,
					minimum * 1000,
					(high - low) * 100,
					lo_knee,
					hi_knee,
					1000 * max_change,
					(Time.get_ticks_usec() - start) / 1001.
				]
			)
		)
		if max_delta > .00001 or drift > .0001 or minimum < -.00001 or max_change > .01:
			quit(1)
			return
		var max_error := 0.
		var clear := 1.
		for i in 1001:
			var lift := rig.lift(i * .001)
			for j in 2:
				var side: Dictionary = lift.sides[j]
				var target: Vector3 = (
					lift.box + Vector3((2 * j - 1) * .246, .06, 0.) * (rig.height / 1.74)
				)
				max_error = maxf(max_error, side.hand.distance_to(target))
				max_error = maxf(
					max_error, absf(side.wrist.distance_to(side.hand) - rig.profile.measurements.wrist_reach)
				)
				max_error = maxf(
					max_error, absf(side.elbow.distance_to(side.wrist) - rig.arm * .465)
				)
				max_error = maxf(
					max_error, absf(side.elbow.distance_to(side.shoulder) - rig.arm * .535)
				)
				max_error = maxf(max_error, absf(side.ankle.distance_to(side.knee) - rig.shin))
				max_error = maxf(max_error, absf(side.knee.distance_to(side.hip) - rig.thigh))
				var nearest := Geometry3D.get_closest_point_to_segment(
					side.knee, side.elbow, side.hand
				)
				clear = minf(clear, nearest.distance_to(side.knee))
		print(
			(
				"Lift | worst segment error %.4f mm | knee to forearm center %.1f mm"
				% [max_error * 1000., clear * 1000.]
			)
		)
		if max_error > .0001:
			quit(1)
			return
	print("Completed check")
	quit()
