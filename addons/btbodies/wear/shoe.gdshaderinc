uniform mat3 shin;
uniform float hinge;
uniform vec3 ankle;
uniform float ball;
uniform float breadth;
uniform float calf;
uniform float height_scale;
uniform vec4 sole_plane = vec4(0.0);

void fit_shoe(vec2 uv, inout vec3 point, inout vec3 normal) {
	if (uv.y > .5) {
		vec3 local = point - ankle;
		float taper = smoothstep(.01, .2, local.y);
		local.y *= height_scale;
		local.xz *= mix(1.0, calf, taper);
		point = ankle + shin * local;
		normal = shin * normal;
	} else {
		point.x *= breadth;
		// A flexible upper and a firm tread hinged at the forefoot.
		float dz = point.z - ball;
		float blend = smoothstep(.016, .06, point.y);
		float angle = hinge * mix(step(0.0, dz), smoothstep(-.04, .04, dz), blend);
		float c = cos(angle);
		float s = sin(angle);
		mat2 roll = mat2(vec2(c, s), vec2(-s, c));
		point.yz = roll * vec2(point.y, dz) + vec2(0.0, ball);
		normal.yz = roll * normal.yz;
	}
	// The fitted tread follows the same support plane as bare skin.
	float gap = dot(point, sole_plane.xyz) - sole_plane.w;
	point -= sole_plane.xyz * min(gap, 0.0);
}
