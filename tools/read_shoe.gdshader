shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled;
#include "res://addons/bthumanoids/wear/shoe.gdshaderinc"

// Match read_skin.gdshader so the same reader decodes both surfaces.
varying vec3 bytes;
void vertex() {
	vec3 point = VERTEX;
	vec3 normal = vec3(0.0, 1.0, 0.0);
	fit_shoe(UV, point, normal);
	vec3 encoded = round(point * 16000.) + 32768.;
	bytes = (VERTEX_ID % 2 == 0 ? floor(encoded / 256.) : mod(encoded, 256.)) / 255.;
	vec2 pixel = vec2(float(VERTEX_ID % 256), float(VERTEX_ID / 256));
	POSITION = vec4((pixel + 0.5) / vec2(128., 80.) - 1., 0., 1.);
	POINT_SIZE = 1.;
}

void fragment() {
	ALBEDO = bytes;
}
