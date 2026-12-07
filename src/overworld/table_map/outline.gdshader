shader_type spatial;
// Faint ink outline for minis (inverted hull), so they sit with the paper.
render_mode unshaded, cull_front;
uniform float width = 0.0024;
void vertex(){ VERTEX += NORMAL*width; }
void fragment(){ ALBEDO = vec3(0.17, 0.10, 0.06); }
