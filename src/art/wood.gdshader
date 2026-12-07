shader_type spatial;
// Walnut table from noise: long grain along x, a few darker rings.
varying vec3 wp;
uniform float units = 1.0; // metres per world unit

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * units;
}

void fragment() {
	vec2 g = vec2(wp.x * 1.2, wp.z * 26.0 + fbm(wp.xz * vec2(1.5, 3.0)) * 6.0);
	float grain = fbm(g);
	float rings = sin(g.y * 1.3 + fbm(wp.xz * 2.0) * 4.0) * 0.5 + 0.5;
	vec3 dark = vec3(0.11, 0.065, 0.04);
	vec3 light = vec3(0.30, 0.19, 0.11);
	ALBEDO = mix(dark, light, grain * 0.8 + rings * 0.25);
	ROUGHNESS = 0.55 + 0.2 * grain;
	SPECULAR = 0.35;
}
