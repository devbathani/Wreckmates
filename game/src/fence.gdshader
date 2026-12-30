shader_type spatial;
render_mode cull_disabled;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=vec2(pos.x+pos.z+pos.y,pos.x+pos.z-pos.y)*6.25;
	vec2 fw=max(fwidth(p),vec2(.0001));
	vec2 d=abs(fract(p)-.5)/fw;
	ALPHA=clamp((.75-min(d.x,d.y))*.42/(1.+fw.x),0.,.48);
	ALBEDO=vec3(.095,.102,.11);
	METALLIC=.56;
	ROUGHNESS=.62;
}
