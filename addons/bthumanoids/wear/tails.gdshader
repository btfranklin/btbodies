shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth;
uniform vec3 panels[96];
uniform float clearance[96];
uniform int columns;
uniform int rows;
uniform bool cutaway;
uniform bool scarf;
uniform vec4 finish; // bend resistance, wear, repair position
uniform int view_mode;
varying float gap;

void vertex() {
	int i = int(round(UV2.x));
	gap = 0.0;
	if (i >= 0) {
		int col = i % columns;
		int row = (i / columns) % rows;
		VERTEX = panels[i];
		vec3 across = panels[i + (col < columns - 1 ? 1 : 0)] - panels[i - (col > 0 ? 1 : 0)];
		vec3 down = panels[i + (row < rows - 1 ? columns : 0)] - panels[i - (row > 0 ? columns : 0)];
		NORMAL = normalize(cross(across, down)) * UV2.y * (scarf ? -1.0 : 1.0);
		gap = clearance[i];
	}
}

void fragment() {
	if (cutaway && UV2.y > 0.0) { discard; }
	vec3 trim = vec3(0.887, 0.62, 0.29);
	float folds = scarf ? 12.0 : 29.0;
	vec3 dye = cloth * (0.91 + 0.09 * cos(folds * UV.x + 0.6 * UV.y));
	float hem = min(1.0 - UV.y, min(1.0 - UV.x, UV.x));
	float seam = 1.0 - smoothstep(0.005, 0.010, abs(hem - 0.042));
	float wear = finish.y;
	dye = mix(dye, dye * 0.74 + vec3(0.16), wear);
	dye *= 1.0 - wear * 0.38 * smoothstep(0.68, 1.0, UV.y);
	dye = mix(dye * 0.63, dye, smoothstep(0.028, 0.04, hem));
	// A repaired panel retains its patch and stitches as the grid changes.
	vec2 offset = abs(UV - vec2(finish.z, 0.43 + finish.w));
	float repair = max(offset.x * 9.0, offset.y * 13.0);
	if (!scarf && UV2.y < 0.0 && wear > 0.56 && repair < 1.0) {
		dye = mix(dye, cloth.bgr * 0.72, 0.84);
		float thread = 0.5 + 0.5 * cos((UV.x + UV.y) * 280.0);
		seam = max(seam, thread * (1.0 - smoothstep(0.025, 0.10, abs(repair - 0.85))));
	}
	dye = mix(dye, trim, seam);
	if (scarf) {
		float stripe = abs(abs(UV.y - 0.83) - 0.036);
		dye = mix(dye, trim, 0.72 * (1.0 - smoothstep(0.010, 0.018, stripe)));
	}
	if (view_mode == 1) {
		dye = UV2.y > 0.0 ? vec3(0.82, 0.46, 0.26) : vec3(0.25, 0.66, 0.82);
	} else if (view_mode == 2) {
		dye = mix(dye * 0.35, trim, seam);
	} else if (view_mode == 3) {
		dye = mix(vec3(0.94, 0.22, 0.08), vec3(0.19, 0.76, 0.61), smoothstep(-0.001, 0.002, gap));
	}
	ALBEDO = OUTPUT_IS_SRGB ? dye : pow(dye, vec3(2.2));
	ROUGHNESS = 0.96 - finish.x * 0.38;
	SPECULAR = 0.16 + finish.x * 0.18;
}
