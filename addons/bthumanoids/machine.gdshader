shader_type spatial;

// The baked mesh stores stock sRGB metals and three pure primary masks.
// Finish uniforms use the same space so all channels convert together.
uniform vec3 enamel = vec3(.32, .43, .48);
uniform vec3 trim = vec3(.63, .55, .39);
uniform vec3 indicator = vec3(.43, .85, 1.);
uniform float oxidation = 0.;
uniform float band_width = 0.;
varying vec3 mm;

void vertex() {
	mm = VERTEX * 1000.;
}

void fragment() {
	bool painted = COLOR.r > .99;
	bool lit = COLOR.b > .99;
	vec3 base = painted ? enamel : (COLOR.g > .99 ? trim : (lit ? indicator : COLOR.rgb));
	// Keep finish grain attached to the casting and fade below a pixel.
	float pitch = max(length(dFdx(mm)), length(dFdy(mm)));
	vec3 cell = fract(floor(mm * vec3(2., .32, 2.)) * vec3(.103, .097, .109));
	cell += dot(cell, cell.zxy + 19.17);
	float grain = fract((cell.x + cell.z) * cell.y) - .5;
	float wear = .105 * grain * (1. - smoothstep(.35, 1.6, pitch));
	// A replacement carries a diagonal inspection stripe. Both arm and
	// leg beams are stamped from the same 300 mm blank before scaling.
	if (band_width > 0. && !lit) {
		float dist = abs(mm.y + .43 * mm.z + 127.) - .5 * band_width;
		float edge = max(.5, .5 * pitch);
		base = mix(base, vec3(.08, .11, .12), 1. - smoothstep(3. - edge, 3. + edge, dist));
		base = mix(base, vec3(.94, .73, .34), 1. - smoothstep(-edge, edge, dist));
	}
	if (oxidation > 0. && !lit) {
		// Streaks follow the casting, with dark deposits near the collars.
		float streak = sin(.39 * mm.x + .55 * mm.z + .04 * mm.y);
		float deposit = abs(cos(.021 * mm.y)) + .2 * streak + wear * 4.;
		float rust = smoothstep(1.35, 1.95, deposit + oxidation);
		base = mix(base, vec3(.43, .22, .12), rust * .92);
		base *= 1. - oxidation * .27;
		wear += rust * .34;
	}
	base *= 1. + wear;
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	bool gasket = max(base.r, max(base.g, base.b)) < .19;
	METALLIC = painted ? .23 : (gasket || lit ? .05 : .74);
	ROUGHNESS = (painted ? .5 : (gasket ? .72 : .36)) + wear;
	SPECULAR = .39;
	EMISSION = lit ? ALBEDO * .72 : vec3(0.);
}
