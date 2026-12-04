shader_type canvas_item;

// Parameterized procedural spell VFX shader (100% gl_compatibility / GLES3-safe).
// Modes:
//   0 = rune_circle (rotating concentric arcane ring with radial ticks)
//   1 = bolt        (directional energy streak with bright core and soft tail)
//   2 = burst       (expanding shockwave + radial sparks)
//   3 = emanation   (pulsing soft AoE aura ring)

uniform int mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 primary_color : source_color = vec4(0.776, 0.604, 0.290, 1.0);
uniform vec4 accent_color : source_color = vec4(0.941, 0.788, 0.427, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 1.0;

const float PI_VAL = 3.14159265359;
const float TAU_VAL = 6.28318530718;

float ring_mask(float r, float radius, float width) {
	return exp(-pow((r - radius) / max(width, 0.001), 2.0));
}

float polygon_ring(vec2 p, float sides, float radius, float width, float rot) {
	float a = atan(p.y, p.x) + rot;
	float sector = TAU_VAL / sides;
	float d = cos(floor(0.5 + a / sector) * sector - a) * length(p);
	return exp(-pow((d - radius) / max(width, 0.001), 2.0));
}

void fragment() {
	float t = clamp(progress, 0.0, 1.0);
	vec2 p = UV * 2.0 - vec2(1.0);
	float r = length(p);
	float a = atan(p.y, p.x);

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (mode == 0) {
		// 0: rune_circle — rotating concentric geometric arcane ring with radial ticks
		float env = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.72, 1.0, t));
		float scale_in = mix(0.78, 1.0, smoothstep(0.0, 0.22, t));
		vec2 sp = p / max(scale_in, 0.01);
		float sr = length(sp);
		float rot_cw = t * 2.1;
		float rot_ccw = -t * 1.4;

		float outer_ring = ring_mask(sr, 0.80, 0.032);
		float mid_ring = ring_mask(sr, 0.60, 0.022);
		float inner_ring = ring_mask(sr, 0.36, 0.026);
		float hex_a = polygon_ring(sp, 6.0, 0.56, 0.024, rot_cw);
		float hex_b = polygon_ring(sp, 6.0, 0.56, 0.024, rot_cw + PI_VAL / 6.0);
		float poly = max(hex_a, hex_b) * smoothstep(0.86, 0.72, sr);

		// Radial ticks between mid_ring and outer_ring
		float tick_band = smoothstep(0.61, 0.64, sr) * (1.0 - smoothstep(0.75, 0.79, sr));
		float ticks_major = pow(max(0.0, cos((a + rot_ccw) * 12.0)), 14.0) * tick_band;
		float ticks_minor = pow(max(0.0, cos((a - rot_cw * 0.5) * 24.0)), 18.0) * tick_band * 0.55;

		// Soft inner arcane glow
		float core_glow = exp(-sr * sr * 4.5) * 0.45;
		float ring_glow = ring_mask(sr, 0.80, 0.11) * 0.35;

		float line_val = clamp(outer_ring + mid_ring * 0.85 + inner_ring * 0.9 + poly * 0.75 + ticks_major + ticks_minor, 0.0, 1.5);
		float glow_val = core_glow + ring_glow;

		col = mix(primary_color.rgb, accent_color.rgb, clamp(line_val * 0.85, 0.0, 1.0));
		alpha = clamp((line_val * 0.95 + glow_val) * env * intensity, 0.0, 1.0);
		alpha *= smoothstep(1.0, 0.92, sr);
	} else if (mode == 1) {
		// 1: bolt — glowing directional energy streak with bright core and soft tail
		// UV.x = 0 (tail) -> 1 (head), UV.y = 0.5 (centerline)
		float env = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.85, 1.0, t));
		float x = UV.x;
		float y = (UV.y - 0.5) * 2.0;

		// Subtle energy flutter along the tail
		float wave = sin(x * 18.0 - t * 22.0) * 0.055 * (1.0 - x);
		float dy = abs(y + wave);

		// Tapered width: narrow at tail, fullest near head (x ~ 0.78), rounded nose
		float width_profile = mix(0.08, 0.34, smoothstep(0.0, 0.76, x)) * (1.0 - smoothstep(0.76, 0.98, x));
		float head_dist = length(vec2((x - 0.78) * 2.6, y * 1.4));
		float head_core = exp(-head_dist * head_dist * 5.5);

		float body_halo = exp(-pow(dy / max(width_profile, 0.015), 2.0)) * smoothstep(0.0, 0.18, x) * (1.0 - smoothstep(0.82, 0.99, x));
		float hot_core = exp(-pow(dy / max(width_profile * 0.38, 0.008), 2.0)) * smoothstep(0.15, 0.65, x) * (1.0 - smoothstep(0.80, 0.95, x));

		float energy = clamp(body_halo * 0.9 + hot_core * 0.85 + head_core * 1.25, 0.0, 1.6);
		float core_mix = clamp(hot_core * 0.85 + head_core, 0.0, 1.0);
		col = mix(primary_color.rgb, accent_color.rgb, core_mix);
		col = mix(col, vec3(1.0, 0.98, 0.94), clamp(head_core * 0.55, 0.0, 0.55));
		alpha = clamp(energy * env * intensity, 0.0, 1.0);
		alpha *= smoothstep(1.0, 0.88, abs(y)) * smoothstep(0.0, 0.05, x) * smoothstep(1.0, 0.96, x);
	} else if (mode == 2) {
		// 2: burst — expanding shockwave + radial sparks
		float env = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.55, 1.0, t));
		float shock_r = mix(0.10, 0.88, pow(t, 0.62));
		float shock_w = mix(0.10, 0.032, t);
		float shock_ring = ring_mask(r, shock_r, shock_w);
		float secondary_ring = ring_mask(r, shock_r * 0.72, shock_w * 0.75) * 0.55 * (1.0 - t);

		// Early center flash
		float flash = exp(-r * r * mix(6.0, 14.0, t)) * (1.0 - smoothstep(0.0, 0.45, t));

		// Radial sparks trailing near the expanding front
		float spark_band = exp(-pow((r - shock_r * 0.86) / 0.16, 2.0));
		float sparks_a = pow(max(0.0, cos(a * 6.0 + t * 1.2)), 10.0);
		float sparks_b = pow(max(0.0, cos(a * 12.0 - 0.65 - t * 0.8)), 16.0);
		float sparks = (sparks_a * 0.85 + sparks_b * 0.75) * spark_band * (1.0 - smoothstep(0.55, 1.0, t));

		float total = clamp(shock_ring * 1.05 + secondary_ring + flash * 1.25 + sparks, 0.0, 1.6);
		float hot = clamp(flash * 0.9 + shock_ring * 0.65 + sparks * 0.8, 0.0, 1.0);
		col = mix(primary_color.rgb, accent_color.rgb, hot);
		col = mix(col, vec3(1.0, 0.98, 0.95), clamp(flash * 0.5, 0.0, 0.5));
		alpha = clamp(total * env * intensity, 0.0, 1.0);
		alpha *= smoothstep(1.0, 0.90, r);
	} else {
		// 3: emanation — pulsing soft AoE aura ring
		float env = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.68, 1.0, t));
		float pulse = 0.86 + 0.14 * sin(t * TAU_VAL * 2.0);
		float outer_edge = ring_mask(r, 0.84, 0.042);
		float inner_dash = ring_mask(r, 0.74, 0.022) * (0.55 + 0.45 * cos(a * 12.0 + t * 2.5));
		float ripples = (0.5 + 0.5 * sin(r * 18.0 - t * 12.0)) * smoothstep(0.86, 0.20, r) * 0.28;
		float soft_fill = smoothstep(0.90, 0.05, r) * 0.24 * pulse;

		float total = clamp(outer_edge * 0.95 + inner_dash * 0.65 + ripples + soft_fill, 0.0, 1.3);
		col = mix(primary_color.rgb, accent_color.rgb, clamp(outer_edge * 0.8 + inner_dash * 0.5, 0.0, 1.0));
		alpha = clamp(total * env * intensity, 0.0, 1.0);
		alpha *= smoothstep(1.0, 0.90, r);
	}

	COLOR = vec4(col, alpha * primary_color.a);
}
