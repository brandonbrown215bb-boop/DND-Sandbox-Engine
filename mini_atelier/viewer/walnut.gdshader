shader_type spatial;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

void fragment() {
	float line = p.y * 42.0 + sin(p.x * 1.2 + sin(p.y * 2.0)) * 1.2;
	float wood = 0.05 * sin(line) + 0.025 * sin(line * 3.3);
	float light = 0.25 + 0.75 * exp(-0.018 * p.x * p.x - 0.19 * p.y * p.y);
	ALBEDO = vec3(0.37, 0.235, 0.15) * light * (1.0 + wood);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
