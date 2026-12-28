shader_type spatial;
render_mode unshaded;
uniform vec3 heel;
uniform vec3 ball;
uniform vec3 toe;
uniform vec3 heel2;
uniform vec3 ball2;
uniform vec3 toe2;
uniform float travel;
varying vec2 pos;

void vertex(){
	pos=VERTEX.xz;
}

float shadow(vec3 pivot, vec2 extent){
	vec2 d=(pos-pivot.xz)/(extent+pivot.y*.4);
	return exp(-dot(d,d)-max(0.,pivot.y)*.025);
}

float foot(vec3 h,vec3 b,vec3 t){
	return shadow(h+vec3(0.,0.,23.),vec2(50.,74.))+
		shadow(b,vec2(60.,89.))+shadow(t,vec2(48.,42.));
}

void fragment(){
	float light=exp(-dot(pos,pos)/1550000.);
	vec2 grid=(pos+vec2(0.,travel))/250.;
	vec2 lines=abs(fract(grid+.5)-.5)/max(fwidth(grid),vec2(.001));
	float rule=1.-smoothstep(.1,.9,min(lines.x,lines.y));
	vec3 rgb=vec3(.106,.173,.247)+light*(vec3(.112,.134,.146)+.034*rule);
	float shade=foot(heel,ball,toe)+foot(heel2,ball2,toe2);
	rgb*=1.-min(.77,shade*.69);
	ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
}
