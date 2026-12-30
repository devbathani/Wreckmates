shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D turbulence : filter_linear_mipmap, repeat_enable;
uniform int mode;
void vertex() {
	// Billboards keep their initial size and expand as the plume cools.
	vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*size.x,INV_VIEW_MATRIX[1]*size.y,INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p=UV*2.-1.;
	vec2 phase=vec2(COLOR.r*.9,TIME*.12);
	float cloud=texture(turbulence,UV*.75+phase).r*.72+texture(turbulence,UV*1.8-phase).r*.28;
	float density=1.-smoothstep(.02,1.,length(p)+(.5-cloud)*.57);
	float opacity=COLOR.a*density*(.44+cloud);
	vec3 tint=vec3(.68,.69,.72)*(.58+.57*cloud);
	if(mode==1) {
		float heat=clamp(density*.78+cloud*.62-.21,0.,1.);
		tint=mix(vec3(.45,.036,.004),vec3(3.2,.61,.032),heat);
		tint+=vec3(.89,1.12,.52)*smoothstep(.71,.93,heat);
		opacity*=.89;
	} else if(mode==2) {
		tint=vec3(.076,.065,.057)*(.56+.89*cloud);
		opacity*=.59;
	} else {
		opacity*=.42;
	}
	ALBEDO=tint;
	ALPHA=clamp(opacity,0.,1.);
}
