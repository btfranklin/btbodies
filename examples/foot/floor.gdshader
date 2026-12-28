shader_type spatial;
render_mode unshaded;
uniform vec3 heel;
uniform vec3 ball;
uniform vec3 toe;
uniform bool both;
uniform vec3 heel2;
uniform vec3 ball2;
uniform vec3 toe2;
uniform float travel;
uniform float track;
varying vec2 pos;
void vertex(){
	pos=VERTEX.xz;
}
// Project the three support regions onto the moving ruler.
float shade(vec3 pivot,vec2 extent){
	vec2 d=(pos-pivot.xz)/(extent+pivot.y*.4);
	return exp(-dot(d,d)-max(0.,pivot.y)*.025);
}
void fragment(){
	float across=abs(pos.x-track);
	float scale=abs(fract((pos.y+travel)*.02+.5)-.5)*50.;
	float tick=1.-smoothstep(.2,1.1,scale);
	vec3 rgb=mix(vec3(.205,.294,.367),vec3(.106,.173,.247),smoothstep(0.,320.,across));
	rgb+=vec3(.067,.09,.10)*tick;
	rgb+=vec3(.23,.33,.38)*tick*(1.-smoothstep(7.,9.,abs(across-85.)));
	rgb+=vec3(.07,.14,.16)*(1.-smoothstep(.1,1.6,abs(across-93.)));
	float shadow=shade(heel+vec3(0.,0.,23.),vec2(43.,54.));
	shadow+=shade(ball,vec2(55.,68.))+shade(toe,vec2(43.,34.));
	if(both){
		shadow+=shade(heel2+vec3(0.,0.,23.),vec2(43.,54.));
		shadow+=shade(ball2,vec2(55.,68.))+shade(toe2,vec2(43.,34.));
	}
	rgb*=1.-min(.74,shadow*.64);
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
}
