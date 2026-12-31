shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float coverage = texture(TEXTURE, UV).a;
	COLOR = vec4(vec3(.80, .88, .95) * coverage, coverage);
}
