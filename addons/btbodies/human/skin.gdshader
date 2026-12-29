shader_type spatial;
render_mode cull_disabled;

#include "deform.gdshaderinc"
#include "../wear/panels.gdshaderinc"
uniform vec3 tone;
// Arms first, then legs. 0 hides the limb, 1 keeps the shaft, 2 includes the hand or foot.
uniform vec4 coverage = vec4(2.0);
uniform bool torso_visible = true;
varying float exposed;
// Interpolate coverage on each side of a seam independently. A single
// triangle can join panels with different longitudinal coordinates.
varying vec4 trunk;
varying vec4 limb;
varying vec4 regions;
varying float cut;
varying float height;
varying float clearance;

void vertex() {
	deform(UV2, VERTEX, NORMAL);
	int bone = int(UV2.y + 0.5);
	int section = (bone - 3) % 8;
	exposed = float(torso_visible);
	if (bone >= 3) {
		int slot = (bone < 11 ? 0 : 1) + (section < 5 ? 2 : 0);
		bool end = section == 7 || (section >= 2 && section <= 4);
		exposed = step(end ? 1.5 : 0.5, coverage[slot]);
	}
	vec3 surface = VERTEX;
	vec4 fit = vec4(0.0);
	if (torso_visible) { fit = tailor(CUSTOM0, bone, VERTEX, NORMAL); }
	clearance = dot(VERTEX - surface, NORMAL);
	trunk = vec4(fit.xyz, 1.0) * float(fit.w == 1.0 || fit.w == 3.0);
	limb = vec4(fit.xyz, 1.0) * float(fit.w == 2.0 || fit.w == 4.0 || fit.w == 5.0);
	regions = vec4(float(fit.w < 0.0), float(fit.w == 2.0), float(fit.w == 4.0), float(fit.w == 5.0));
	cut = layers.w * (int(UV2.y + 0.5) < 3 ? step(0.0, fit.x) : CUSTOM0.w * 255.0);
	height = VERTEX.y;
	COLOR.rgb += tone * (1.0 - COLOR.a);
}

void fragment() {
	vec3 shirt = vec3(0.157, 0.486, 0.514);
	vec3 hem = vec3(0.098, 0.161, 0.255);
	vec3 shorts = vec3(0.161, 0.239, 0.349);
	vec3 trim = vec3(1., 0.714, 0.388);
	float belt = UV.x;
	float cuff = UV.y;
	vec3 fabric = mix(hem, shirt, smoothstep(-21., -20., belt));
	fabric = mix(fabric, hem, smoothstep(-1., 0., belt));
	fabric = mix(fabric, shorts, smoothstep(1., 2., belt));
	fabric = mix(fabric, trim, smoothstep(-1., 0., cuff));
	float edge = belt > 2. ? 3.1 : 2.;
	vec3 rgb = mix(fabric, COLOR.rgb, smoothstep(edge - 1., edge, cuff));
	if (exposed < 0.5 || regions.x > 0.5) { discard; }
	if (trunk.w >= 0.5) {
		vec3 panel = trunk.xyz / trunk.w;
		rgb = textile(vec4(panel, panel.z < 25.5 ? 1.0 : 3.0), rgb, cut, clearance);
	} else if (limb.w >= 0.5) {
		float zone = regions.y > 0.0 ? 2.0 : (regions.z >= regions.w ? 4.0 : 5.0);
		rgb = textile(vec4(limb.xyz / limb.w, zone), rgb, cut, clearance);
	}
	rgb *= mix(.64, 1., smoothstep(0., .058, height));
	ROUGHNESS = (trunk.w + limb.w) > 0.5 ? 0.96 - 0.38 * finish.y : 0.74;
	SPECULAR = .31;
	ALBEDO = OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
}
