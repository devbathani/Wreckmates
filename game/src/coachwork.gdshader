shader_type spatial;
render_mode cull_disabled;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 lacquer : source_color;
uniform bool glass;
uniform float sky_gain;
uniform float horizon;
void fragment(){
	vec3 facing=FRONT_FACING ? NORMAL : -NORMAL;
	vec3 ray=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,facing),0.0)).xyz;
	float x=abs(atan(ray.x,ray.z)/PI+.23);
	x=1.-abs(1.-x);
	float v=horizon-asin(clamp(ray.y,-1.,1.))*1.43;
	vec3 reflected=textureLod(panorama,vec2(x,clamp(v,.015,.99)),glass ? 1.7 : 2.6).rgb;
	float fresnel=pow(1.-clamp(dot(facing,VIEW),0.,1.),3.);
	float outdoors=1.-smoothstep(.87,1.08,v);
	ALBEDO=lacquer.rgb*(glass ? .45 : 1.0);
	EMISSION=reflected*outdoors*sky_gain*(glass ? .13+fresnel*.34 : .055+fresnel*.32);
	METALLIC=glass ? .24 : .43;
	ROUGHNESS=glass ? .115 : .235;
	CLEARCOAT=glass ? .85 : .76;
	CLEARCOAT_ROUGHNESS=.18;
	SPECULAR=.48;
}
