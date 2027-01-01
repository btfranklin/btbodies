shader_type spatial;
render_mode cull_disabled;
uniform vec3 bends[49];
uniform vec4 scarf;

void vertex() {
	if (UV2.x >= 0.5) {
		float column = clamp(UV2.x - 1., 0., 6.);
		float row = clamp(UV2.y, 0., 6.);
		int x = min(5, int(column));
		int y = min(5, int(row));
		int i = x * 7 + y;
		vec3 a = mix(bends[i], bends[i+1], row-float(y));
		vec3 b = mix(bends[i+7], bends[i+8], row-float(y));
		VERTEX += mix(a,b,column-float(x));
		// The folded collar is wider than the neck. Slide the hem out
		// over it while leaving the seam and the knot completely fixed.
		vec3 d = VERTEX - scarf.xyz;
		float extent = length(d.xz);
		float clearance = scarf.w * (1. - smoothstep(.029, .097, abs(d.y)));
		VERTEX.xz += d.xz / max(.001,extent) * max(0.,clearance-extent) * smoothstep(0., 2., row);
	}
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
	ROUGHNESS = .87;
}
