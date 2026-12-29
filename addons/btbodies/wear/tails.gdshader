shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth;
uniform vec3 panels[96];
uniform int columns;
uniform int rows;
uniform bool cutaway;

void vertex() {
	int i = int(round(UV2.x));
	int col = i % columns;
	int row = (i / columns) % rows;
	VERTEX = panels[i];
	vec3 across = panels[i + (col < columns - 1 ? 1 : 0)] - panels[i - (col > 0 ? 1 : 0)];
	vec3 down = panels[i + (row < rows - 1 ? columns : 0)] - panels[i - (row > 0 ? columns : 0)];
	NORMAL = normalize(cross(across, down)) * UV2.y;
}

void fragment() {
	if (cutaway && UV2.y > 0.0) { discard; }
	vec3 dye = cloth * (0.91 + 0.09 * cos(29.0 * UV.x + 0.6 * UV.y));
	float hem = min(1.0 - UV.y, 1.0 - UV.x);
	dye = mix(dye * 0.63, dye, smoothstep(0.028, 0.04, hem));
	dye = mix(dye, vec3(0.887, 0.62, 0.29), 1.0 - smoothstep(0.005, 0.010, abs(hem - 0.042)));
	ALBEDO = OUTPUT_IS_SRGB ? dye : pow(dye, vec3(2.2));
	ROUGHNESS = 0.87;
	SPECULAR = 0.22;
}
