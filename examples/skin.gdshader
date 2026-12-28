shader_type spatial;
render_mode unshaded, cull_back;

uniform vec2 bone;
uniform float load;
uniform bool show_lines;
uniform bool shoulder;
varying vec3 local;
varying vec3 bind;
void vertex(){
	local=VERTEX;
	bind=vec3(UV.x,cos(UV.y/35.),sin(UV.y/35.));
}
float hash(vec3 p){
	vec3 h=fract(p*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float noise(vec3 p){
	vec3 f=fract(p);
	vec3 i=floor(p);
	f=f*f*(3.-2.*f);
	vec3 a=vec3(1,0,0);
	vec3 b=vec3(0,1,0);
	vec3 c=vec3(0,0,1);
	return mix(mix(mix(hash(i),hash(i+a),f.x),mix(hash(i+b),hash(i+a+b),f.x),f.y),
			   mix(mix(hash(i+c),hash(i+a+c),f.x),mix(hash(i+b+c),hash(i+a+b+c),f.x),f.y),f.z);
}
void fragment(){
	// Material coordinates stay on the skin as the bones turn.
	vec2 p=UV;
	float v=atan(bind.z,bind.y);
	vec3 st=bind*vec3(1.,36.,36.);
	if(shoulder) st*=vec3(1.55,2.,2.);
	float mottling=noise(st*.09)-.5;
	float grain=noise(st*.67)-.5;
	float pore=noise(st*1.65)-.5;
	float freckle=smoothstep(.805,.927,grain+.5)*smoothstep(.27,.65,noise(st*.05));
	float flush=exp(-pow(abs(p.x-2.)/39.,2.))*(.56-.42*cos(v));
	if(shoulder) flush=.27*exp(-abs(p.x-24.)/72.);
	vec3 skin=mix(vec3(.777,.506,.354),vec3(.769,.412,.305),flush);
	skin+=mottling*vec3(.027,.041,.046)+grain*.045+pore*.050-freckle*vec3(.096,.112,.09);
	vec3 n=normalize(NORMAL);
	vec3 sun=normalize(vec3(-.36,.8,.51));
	float key=clamp((dot(n,sun)+.39)/1.39,0.,1.);
	float bounce=max(dot(n,normalize(vec3(.53,-.64,.24))),0.);
	float rim=max(dot(n,normalize(vec3(.60,.49,-.63))),0.);
	float fresnel=pow(1.-max(0.,n.z),2.);
	float spec=pow(max(0.,dot(n,normalize(sun+vec3(0,0,1)))),18.);
	vec3 light=vec3(.38,.362,.40)+vec3(.827,.835,.813)*key+vec3(.19,.21,.25)*bounce;
	vec3 rgb=skin*light+vec3(.095,.084,.075)*spec*(.9+grain*.54)+vec3(.28,.29,.32)*rim+vec3(.16,.21,.28)*fresnel;
	// Approximate occlusion of the crease by the opposing limb.
	vec3 other=vec3(-sign(p.x)*bone.x,bone.y,0.);
	float projection=max(0.,dot(local,other));
	float gap=length(local-other*projection)-39.;
	float contact=(1.-smoothstep(-2.,41.,gap))*smoothstep(0.,45.,projection);
	float valley=exp(-abs(p.x)/17.)*smoothstep(-.18,.65,bind.y);
	if(shoulder){
		float fold=exp(-abs(p.x-6.)/32.)*smoothstep(.3,.98,-bind.y);
		rgb*=1.-fold*(.7-.47*load)*vec3(.76,.9,1.);
	}else rgb*=1.-load*(contact*vec3(.44,.51,.57)+valley*vec3(.25,.38,.43));
	if(show_lines){
		vec2 uv=vec2(p.x/10.,v*20./6.283185);
		vec2 edge=abs(fract(uv+.5)-.5)/max(fwidth(uv),vec2(.0001));
		rgb=mix(rgb,vec3(.18,.10,.08),.63*(1.-smoothstep(.25,1.,min(edge.x,edge.y))));
	}
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
}
