shader_type spatial;
render_mode cull_disabled;

uniform vec3 leather;
uniform vec3 felt;
#include "shoe.gdshaderinc"
uniform bool shoe;
varying vec3 block;

void vertex() {
	block = VERTEX;
	if (shoe) {
		fit_shoe(UV, VERTEX, NORMAL);
	}
}

void fragment() {
	vec3 pigment = leather;
	if (!shoe && UV.x < 5.5) {
		float radius = length(block.xz / vec2(.100, .117));
		pigment = felt;
		if (radius > 1.575 || (block.y > .004 && block.y < .026 && radius < 1.06)) {
			pigment = leather;
		}
	} else if (UV.x > 5.5) {
		pigment = vec3(.83, .53, .22);
	} else if (UV.x > 4.5) {
		pigment = vec3(.67, .52, .35);
	} else if (UV.x > 3.5) {
		pigment *= .61;
	} else if (UV.x > 2.5) {
		pigment *= 1.27;
	} else if (UV.x > 1.5) {
		pigment = vec3(.105, .093, .09);
	} else if (UV.x > .5) {
		pigment = felt;
	}
	// Stitched toe cap, stacked welt and a reinforced heel counter.
	if (shoe && UV.y < .5 && UV.x < 2.5) {
		float seam = block.z - .18 - .11 * abs(block.x);
		float stitch = step(.42, fract((block.x + block.y) * 170.));
		pigment *= 1. - .25 * smoothstep(.0, .003, seam);
		pigment *= 1. - .33 * (1. - smoothstep(.0, .003, abs(seam)));
		pigment *= 1. + .65 * stitch * (1. - smoothstep(.0, .0016, abs(seam + .004)));
		pigment *= .66 + .34 * smoothstep(.027, .032, block.z + .42 * block.y);
		pigment = mix(pigment, leather * 1.12, 1. - smoothstep(.001, .002, abs(block.y - .012)));
	}
	ALBEDO = OUTPUT_IS_SRGB ? pigment : pow(pigment, vec3(2.2));
	METALLIC = UV.x > 5.5 ? .64 : 0.;
	ROUGHNESS = UV.x > 5.5 ? .32 : .68;
}
