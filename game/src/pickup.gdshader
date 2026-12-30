shader_type spatial;
varying vec2 face;
void vertex() {
	// Object-space mapping keeps the marking upright on all four sides.
	vec3 right=vec3(NORMAL.z,0.,-NORMAL.x);
	face=abs(NORMAL.y)>.5 ? VERTEX.xz : vec2(dot(VERTEX,right),VERTEX.y);
}
float stroke(vec2 p,vec2 a,vec2 b) {
	vec2 ab=b-a;
	return length(p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.,1.));
}
void fragment(){
	vec2 p=face/1.35;
	float edge=max(abs(p.x),abs(p.y));
	float frame=smoothstep(.414,.429,edge);
	float trim=smoothstep(.444,.458,edge)-smoothstep(.475,.49,edge);
	vec3 gold=mix(vec3(.7,.125,.005),vec3(1.,.54,.018),p.y+.5);
	vec2 q=p-vec2(0.,.16);
	float arc=abs(length(q)-.154);
	if(q.y<0.)arc=min(length(q-vec2(-.154,0)),length(q-vec2(.154,0)));
	float d=min(arc,stroke(p,vec2(.154,.16),vec2(.126,.065)));
	d=min(d,stroke(p,vec2(.126,.065),vec2(0.,-.02)));
	d=min(d,stroke(p,vec2(0.,-.02),vec2(0.,-.098)));
	d=min(d,length(p-vec2(0.,-.277))-.016);
	float aa=max(.004,fwidth(d)*.55);
	float letter=1.-smoothstep(.059-aa,.059+aa,d);
	float outline=1.-smoothstep(.082-aa,.082+aa,d);
	ALBEDO=mix(mix(gold,vec3(.026,.015,.011),max(frame,outline)),vec3(1.),letter);
	EMISSION=gold*.19*(1.-max(frame,outline))+trim*vec3(2.4,1.1,.13)+vec3(letter*1.2);
	METALLIC=.28;
	ROUGHNESS=.29;
}
