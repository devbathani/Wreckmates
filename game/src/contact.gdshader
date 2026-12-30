shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 p=abs(UV*2.-1.);
	float d=length(pow(p,vec2(3.)));
	ALBEDO=vec3(.006,.005,.009);
	ALPHA=.78*(1.-smoothstep(.15,.96,d));
}
