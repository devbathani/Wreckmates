shader_type sky;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform float horizon;
uniform float gain;
uniform vec3 upper;
void sky() {
	float x = abs(atan(EYEDIR.x,EYEDIR.z)/PI+.23);
	x=1.-abs(1.-x);
	float y = horizon-asin(clamp(EYEDIR.y,-1.0,1.0))*1.43;
	vec3 sky=textureLod(panorama,vec2(x,clamp(y,.001,.999)),0.).rgb;
	sky=mix(sky,upper,1.-smoothstep(-.32,.06,y));
	sky=mix(sky,vec3(.065,.067,.08),smoothstep(.96,1.12,y));
	COLOR=sky*gain;
}
