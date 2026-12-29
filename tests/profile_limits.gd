extends RefCounted
## A narrow frame with a large upper arm and the opposite combination.
## Pair the shortest fingers with the broadest hands, and vice versa.
static func sample(sign_x: float) -> Dictionary:
	return {
		"age_years": 85. if sign_x > 0. else 18.,
		"muscle": sign_x, "body_fat": sign_x, "shoulder_breadth": -sign_x,
		"shoulder_slope": sign_x, "rib_depth": sign_x, "rib_width": sign_x,
		"thigh": sign_x, "calf": -sign_x, "hip_fullness": sign_x, "waist": sign_x,
		"upper_arm": sign_x, "forearm": sign_x, "hand_span": sign_x,
		"finger_length": -sign_x, "finger_taper": sign_x,
		"foot_breadth": -sign_x, "foot_length": sign_x, "arch": -sign_x, "toe_taper": sign_x
	}
