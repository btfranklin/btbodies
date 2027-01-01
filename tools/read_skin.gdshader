shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled;
#include "res://addons/bthumanoids/human/deform.gdshaderinc"

#include "res://addons/bthumanoids/wear/panels.gdshaderinc"
uniform bool inspect_panels;
uniform vec3 grips[2];
uniform vec2 handle;

// Two points encode one xyz position in 1/16 mm steps on the GL Compatibility path.
varying vec3 bytes;
void vertex() {
	vec3 point, normal;
	deform(UV2, point, normal);
	if (inspect_panels) {
		int bone = int(UV2.y + 0.5);
		vec3 base = point;
		vec4 panel = tailor(CUSTOM0, bone, point, normal);
		vec3 v = point - grips[bone < 11 ? 0 : 1];
		float gap = abs(v.z) < handle.y ? length(v.xy) - handle.x : 1.0;
		point = vec3(dot(point - base, normal), panel.w * .001, min(1.0, gap));
	}
	vec3 encoded = round(point * 16000.) + 32768.;
	bytes = (VERTEX_ID % 2 == 0 ? floor(encoded / 256.) : mod(encoded, 256.)) / 255.;
	vec2 pixel = vec2(float(VERTEX_ID % 256), float(VERTEX_ID / 256));
	POSITION = vec4((pixel + 0.5) / vec2(128., 80.) - 1., 0., 1.);
	POINT_SIZE = 1.;
}

void fragment() {
	ALBEDO = bytes;
}
