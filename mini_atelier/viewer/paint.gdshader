shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// UV.y holds Brush.Finish. Work in object space so the paint turns with the part.
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), u.x), u.y);
}

// Dark pockets under each row, a narrow dry-brushed lip and individual glazes.
float scales(vec2 p) {
	p *= vec2(14.5, 19.0);
	float result = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 cell = p + vec2(0.5, 1.0) * float(i);
		float x = fract(cell.x) - 0.5;
		float y = mod(cell.y, 2.0) - 0.83 + 2.65 * x * x;
		float rim = 1.0 - smoothstep(0.0, 0.16, abs(y + 0.12));
		float crease = 1.0 - smoothstep(0.0, 0.23, abs(y - 0.07));
		result += 0.24 * rim - 0.35 * crease;
	}
	return result + 0.22 * (noise(p * 0.7) - 0.5);
}

float coat(vec2 p) {
	// Short broken strokes. Vary the direction across each lock.
	float swirl = noise(p * 7.5);
	p.x += 0.022 * swirl + 0.14 * p.y;
	float locks = noise(p * vec2(42.0, 16.0));
	float strands = noise(p * vec2(114.0, 28.0));
	return 0.31 * (locks - 0.5) + 0.52 * (strands - 0.5) + 0.16 * (swirl - 0.5);
}

void fragment() {
	vec3 p = local_pos;
	vec3 n = local_normal;
	vec3 w = pow(abs(n), vec3(5.0));
	w /= max(dot(w, vec3(1.0)), 0.001);
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	float fine = 1.0 - smoothstep(0.004, 0.019, pixel);
	float grain = hash(floor((p.xy + p.z * vec2(0.44, 0.73)) * 172.0));
	float mottling = noise(19.0 * (p.xy + p.z * 0.65)) - 0.5;
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	float wash = 0.64 + 0.36 * smoothstep(-0.68, 0.65, n.y);
	vec3 paint = COLOR.rgb;
	int finish = int(UV.y + 0.5);
	float detail = 0.0;
	if (finish == 1) {
		detail = dot(w, vec3(coat(p.yz), coat(p.xz), coat(p.xy)));
		paint = mix(paint, vec3(0.90, 0.84, 0.71), 0.085 * smoothstep(0.0, 0.23, detail) * fine);
	} else if (finish == 2) {
		vec3 q = p + 0.009 * mottling;
		detail = dot(w, vec3(scales(q.zy), scales(q.xz), scales(q.xy)));
		paint *= vec3(0.81, 0.77, 0.72);
		paint += vec3(0.17, 0.12, 0.05) * max(detail, 0.0) * fine;
	} else if (finish == 3) {
		detail = 0.34 * mottling + 0.13 * (grain - 0.5);
	} else if (finish == 4) {
		detail = 0.07 * sin(p.y * 385.0) + 0.08 * sin((p.x + p.z) * 310.0);
	} else if (finish == 5) {
		detail = 0.27 * mottling + 0.09 * sin(92.0 * p.x + p.y * 39.0 + 1.5 * mottling);
	}
	float visibility = finish == 2 ? 1.0 - smoothstep(0.012, 0.043, pixel) : fine;
	float texture_value = 1.0 + visibility * detail + 0.12 * mottling + 0.12 * fine * (grain - 0.5);
	ALBEDO = paint * texture_value * wash * (1.0 - edge * (finish == 1 ? 0.34 : 0.60));
	ROUGHNESS = mix(0.74, 0.29, UV.x);
	METALLIC = UV.x * 0.28;
}
