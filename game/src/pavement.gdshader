shader_type spatial;
render_mode cull_disabled;
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
uniform float wet;
uniform vec4 sediment : source_color;
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable;
uniform vec2 span;
uniform bool detailed=true;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec2 uv=world.xz/6.0;
	vec3 gravel=texture(color_map,uv).rgb;
	float grit=detailed ? texture(rough_map,uv).r : .64;
	float patch=texture(rough_map,uv*.113).r;
	vec3 mask=texture(contacts,world.xz/span+.5).rgb;
	float dust=clamp(mask.b*(.2+grit*1.3),0.,1.);
	vec3 pavement=mix(gravel,vec3(dot(gravel,vec3(.3,.59,.11))),.67);
	vec3 tar=pavement*tint.rgb*(.68+patch*.55)*(.14+mask.g*1.06);
	ALBEDO=mix(tar,sediment.rgb*(.5+gravel.r*2.),dust*.76)*mask.r;
	if(detailed){
		NORMAL_MAP=texture(normal_map,uv).rgb;
		NORMAL_MAP_DEPTH=.54;
	}
	ROUGHNESS=clamp(grit*.72+.19+dust*.32-wet*smoothstep(.35,.82,patch+mask.g*.22-.12),.19,.93);
	SPECULAR=.32+.21*wet;
}
