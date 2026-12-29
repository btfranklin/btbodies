shader_type spatial;
render_mode cull_disabled;

#include "deform.gdshaderinc"
uniform vec3 tone;
varying float height;

void vertex() {
	deform(UV2, VERTEX, NORMAL);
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
	rgb *= mix(.64, 1., smoothstep(0., .058, height));
	ROUGHNESS = .74;
	SPECULAR = .31;
	ALBEDO = OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
}
