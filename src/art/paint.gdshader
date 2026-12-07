shader_type spatial;
// Miniature paint. COLOR = pigment (a=1 bare metal; magenta = faction slot),
// UV.x = cavity (baked), UV.y = glow. Faction + hurt are per instance.
// hurt: 0 = healthy, 1 = bloodied (chipped primer + crimson rim), 2 = defeated (dimmed base).
instance uniform vec3 team_color = vec3(0.62, 0.14, 0.12);
instance uniform float hurt = 0.0; // 0 healthy .. 1 bloodied .. 2 defeated
uniform sampler2D light_grid : filter_nearest, repeat_disable;
uniform vec4 grid_rect = vec4(-6.0, -6.0, 12.0, 12.0); // world xz origin + size
uniform float grid_on = 0.0;
varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec3 c = COLOR.rgb;
	bool team = COLOR.r > 0.99 && COLOR.g < 0.01 && COLOR.b > 0.99;
	if (team) {
		c = team_color;
		if (hurt > 1.5) {
			c *= 0.30; // 0 HP: dim the faction base
		}
	}
	float metal = step(0.5, COLOR.a);
	float ao = UV.x;
	// cavity wash: darker, slightly browner in creases
	c = mix(c * vec3(0.42, 0.36, 0.32), c, smoothstep(0.35, 0.95, ao));
	// dry-brush: edges (screen-space normal change) and up-facing surfaces catch pale paint
	vec3 n = normalize(wn);
	float edge = clamp(length(fwidth(n)) * 2.2, 0.0, 1.0);
	float up = smoothstep(0.55, 1.0, n.y);
	c = mix(c, min(c * 1.55 + 0.06, vec3(1.0)), clamp(edge * 0.55 + up * 0.18, 0.0, 0.6) * ao);
	// bloodied / defeated: chipped primer
	float bloodied = clamp(hurt, 0.0, 1.0);
	float chip = step(1.0 - bloodied * 0.35, hash(floor(wpos * 60.0)));
	c = mix(c, vec3(0.22, 0.2, 0.2), chip * (1.0 - metal) * 0.8);
	// rules light grid: darken albedo outside lit cells (lg.a = illumination visibility)
	vec3 light_tint = vec3(0.0);
	if (grid_on > 0.5) {
		vec2 g = (wpos.xz - grid_rect.xy) / grid_rect.zw;
		vec4 lg = texture(light_grid, g);
		c *= mix(0.14, 1.0, lg.a);
		light_tint = lg.rgb;
	}
	ALBEDO = c;
	METALLIC = metal * 0.45;
	ROUGHNESS = mix(0.68, 0.38, metal);
	SPECULAR = 0.35;
	vec3 emit = COLOR.rgb * UV.y * 2.2;
	if (grid_on > 0.5) {
		emit += light_tint * ALBEDO * 0.55;
	}
	// bloodied crimson rim (0 < hurt <= 1.5; off once defeated at 0 HP)
	if (!team && hurt > 0.05 && hurt <= 1.5) {
		float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
		emit += vec3(0.75, 0.10, 0.08) * fresnel * bloodied * 0.75;
	}
	EMISSION = emit;
	if (team) {
		RIM = 0.0;
	}
}
