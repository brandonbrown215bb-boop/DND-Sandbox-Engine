shader_type spatial;
// Ink outline (inverted hull). Width in world units scales with the piece;
// UV2.x is the per-part outline weight (0 for face details and small trim).
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.012;

void vertex() {
	VERTEX += NORMAL * width * UV2.x;
}

void fragment() {
	ALBEDO = vec3(0.17, 0.10, 0.06);
}
