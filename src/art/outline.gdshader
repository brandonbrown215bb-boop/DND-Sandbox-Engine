shader_type spatial;
// Ink outline (inverted hull). Width in world units scales with the piece;
// UV2.x is the per-part outline weight (0 for face details and small trim).
// CUSTOM0.w == 2 marks a mesh that carries its own outline direction in CUSTOM0.xyz
// (sculpted grain: the shading normal would push the hull through the bumps).
// A mesh without CUSTOM0 reads a default w of 0 or 1 and keeps NORMAL.
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.012;

void vertex() {
	vec3 dir = CUSTOM0.w > 1.5 ? CUSTOM0.xyz : NORMAL;
	VERTEX += dir * width * UV2.x;
}

void fragment() {
	ALBEDO = vec3(0.17, 0.10, 0.06);
}
