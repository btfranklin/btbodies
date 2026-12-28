shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool head;
uniform bool show_lines;
varying vec3 local;

void vertex(){
	local=VERTEX;
}

void fragment(){
	if(head && local.y < -.103) discard;
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-.48,.78,.57));
	float lambert = clamp((dot(n,key)+.42)/1.42,0.,1.);
	float edge = max(0.,dot(n,normalize(vec3(.71,.39,-.64))));
	float bounce = max(0.,dot(n,normalize(vec3(.5,-.7,.25))));
	float shine = pow(max(dot(n,normalize(key+vec3(0,0,1))),0.),23.);
	vec3 color=COLOR.rgb;
	float ao=head?1.:mix(.64,1.,smoothstep(0.,58.,local.y));
	float rim=pow(1.-abs(n.z),3.);
	vec3 rgb = color * (vec3(.35,.345,.39)+lambert*.84+bounce*vec3(.19,.19,.23));
	rgb+=vec3(.27,.34,.39)*pow(edge,2.)+vec3(.14,.17,.22)*rim+.075*shine;
	if(show_lines && !head){
		vec2 grid = abs(fract(UV+.5)-.5)/max(fwidth(UV),vec2(.0001));
		rgb=mix(rgb,rgb*.34,.66*(1.-smoothstep(.2,.95,min(grid.x,grid.y))));
	}
	rgb*=ao;
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
}
