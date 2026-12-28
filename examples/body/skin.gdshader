shader_type spatial;
render_mode cull_disabled;
uniform bool show_lines;
varying vec3 local;

void vertex(){
	local=VERTEX;
}

void fragment(){
	vec3 rgb = COLOR.rgb * mix(.64,1.,smoothstep(0.,58.,local.y));
	if(show_lines){
		vec2 grid = abs(fract(UV+.5)-.5)/max(fwidth(UV),vec2(.0001));
		rgb=mix(rgb,rgb*.34,.66*(1.-smoothstep(.2,.95,min(grid.x,grid.y))));
	}
	ROUGHNESS=.74;
	SPECULAR=.31;
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
}
