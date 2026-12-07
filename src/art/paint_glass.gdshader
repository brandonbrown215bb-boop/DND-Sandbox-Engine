shader_type spatial;
// Translucent pigment (oozes): same paint inputs, see-through, no shadow.
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = c;
	ALPHA = 0.5;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	RIM = 0.4;
}
