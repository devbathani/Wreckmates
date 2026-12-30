shader_type spatial;
render_mode cull_disabled;
uniform vec4 base : source_color;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int kind;
uniform int stone_theme;
varying vec3 pos;
varying vec3 axis;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=abs(MODEL_NORMAL_MATRIX*NORMAL);
}
vec3 tile(vec2 coords,vec2 origin){
	vec2 uv=abs(fract(coords*.5)*2.-1.)*.48+origin+.01;
	return textureGrad(atlas,uv,dFdx(coords)*.48,dFdy(coords)*.48).rgb;
}
void fragment(){
	vec3 n=pow(axis,vec3(4.));
	n/=max(.0001,n.x+n.y+n.z);
	float h=pos.y;
	vec2 uv=vec2(pos.x+pos.z,h);
	vec3 color=base.rgb;
	if(kind==1){
		vec2 st=vec2(pos.x+pos.z,-h)*vec2(.155,.26);
		if(n.y>.6)st=pos.xz*.21;
		color=tile(st,vec2(0.))*1.12;
	} else if(kind==2){
		vec3 p=pos*vec3(.093,-.103,.093);
		p.y+=.054*sin(.86*pos.x+.62*pos.z)+.041*sin(pos.y*.8+pos.x*.28);
		p.xz+=.22*sin(p.zx*2.4+p.y);
		vec2 o=vec2(.5,0.);
		color=tile(p.zy,o)*n.x+tile(p.xz,o)*n.y+tile(p.xy,o)*n.z;
		if(stone_theme>=0){
			float noise=texture(grain,vec2(pos.x+pos.z*.7,h)*.24).r;
			float beds=h*8.7+sin(pos.x*.82+pos.z*.55)+noise*2.6;
			float fissure=smoothstep(.74,.98,sin(beds));
			float variation=.81+.44*noise-.21*fissure;
			float luminance=dot(color,vec3(.32,.55,.13));
			if(stone_theme==0){
				color=luminance*mix(vec3(.58,.57,.51),vec3(.42,.52,.33),n.y*noise);
			} else if(stone_theme==2){
				color=luminance*vec3(.26,.31,.38);
			} else {
				color=mix(color,vec3(.84,.44,.22),.09*n.y);
			}
			color*=variation;
		}
	} else if(kind==3){
		vec3 steel=tile(vec2(uv.x,-h)*vec2(.22,.352),vec2(0.,.5));
		color=mix(steel,base.rgb*(steel.r+steel.g+steel.b)*2.,.65);
	} else if(kind==4){
		color=tile(uv*.28,vec2(.5,.5))*.85;
	}
	// Vary the normal with material luminance. Fade before the grain goes subpixel.
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	float relief=dot(color,vec3(.2126,.7152,.0722));
	float strength=(kind==2 ? .19 : .055)*(1.-smoothstep(16.,60.,length(VERTEX)));
	vec3 r1=cross(dy,NORMAL),r2=cross(NORMAL,dx);
	float det=dot(dx,r1);
	vec3 slope=(r1*dFdx(relief)+r2*dFdy(relief))*sign(det);
	NORMAL=normalize(NORMAL-strength*slope/max(abs(det),.0001));
	float fine=texture(grain,uv*.46).r;
	float occlusion=.47+.53*smoothstep(0.,1.2,h);
	ALBEDO=color*(.79+.32*fine)*occlusion;
	ROUGHNESS=kind==3 ? .48 : ((kind==2 && stone_theme==2) ? .36 : .83);
	METALLIC=kind==3 ? .48 : .03;
}
