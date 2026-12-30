shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back;

uniform float seconds_left;
varying float height;

void vertex() {
	// World height keeps the band aligned across body panels and spinning wheels.
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.5 + 0.5 * cos(seconds_left * TAU * 1.5);
	float wave = 0.5 + 0.5 * cos((height + seconds_left * 1.9) * TAU);
	float gleam = pow(wave, 8.0);
	float strength = 0.32 + 0.13 * pulse + 0.7 * edge + 0.56 * gleam;
	ALBEDO = vec3(0.003, 0.035, 0.72) + vec3(0.018, 0.31, 1.55) * strength;
	ALPHA = min(0.90, 0.38 + 0.41 * strength) * smoothstep(0.0, 0.28, seconds_left);
}
