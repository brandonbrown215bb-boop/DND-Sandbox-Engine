shader_type canvas_item;

// Living Tabletop shader for HexMultiMeshRenderer.
// 100% gl_compatibility / GLES3-safe (no Vulkan-only features).
//
// layer_mode:
//   0 = Terrain + Elevation + Illumination + Surface animations
//   1 = Tactical Highlight Overlay (pulsing range / AoE / terrain zones / hover)
//   2 = Drifting Ambient Embers / Dust / Spores

uniform int layer_mode = 0;
uniform sampler2D terrain_atlas : filter_linear;
uniform float use_terrain_atlas = 0.0;
uniform float time_scale = 1.0;

varying vec4 v_custom;
varying vec2 v_world_pos;
varying vec2 v_instance_origin;

// Simple GLES3-safe 2D value noise helpers.
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Exact normalized pointy-top hex distance in [0.0 (center), 1.0 (outer edges)].
// Assumes local_pos is in [-1, 1] with vertices at 60*i - 30 degrees.
float pointy_hex_dist(vec2 local_pos) {
	vec2 p = abs(local_pos);
	return max(p.x, dot(p, vec2(0.5, 0.8660254))) / 0.8660254;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_instance_origin = MODEL_MATRIX[3].xy;

	if (layer_mode == 2) {
		// Ambient drifting embers / dust / spores animated purely in vertex shader.
		float t = TIME * time_scale * max(v_custom.g, 0.15) + v_custom.r * 6.2831853;
		float radius = max(v_custom.b, 4.0);
		float kind = v_custom.a;
		vec2 drift = vec2(
			sin(t * 0.9 + v_custom.r * 13.7) * radius,
			cos(t * 0.7 + v_custom.r * 7.3) * radius * 0.65
		);
		if (kind > 0.5 && kind < 1.5) {
			// Rising ember loop over lava / hazards.
			float rise = fract(TIME * time_scale * 0.22 * max(v_custom.g, 0.3) + v_custom.r);
			drift.y = mix(radius * 0.6, -radius * 1.1, rise);
			drift.x = sin(t * 1.6) * radius * 0.55;
		}
		VERTEX += drift;
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME * time_scale;

	if (layer_mode == 0) {
		// ---- PASS 0: TERRAIN + ELEVATION + ILLUMINATION ----
		vec2 local_pos = (UV - vec2(0.5)) * 2.0;
		float hex_d = pointy_hex_dist(local_pos);

		float surface_code = floor(v_custom.r + 0.5);
		float elevation = v_custom.g;      // [-1.0, 1.0]
		float illumination = v_custom.b;   // [0.0 (dark), 0.5 (dim), 1.0 (bright)]
		float atlas_cell = v_custom.a;     // 0..8 for 3x3 atlas, < 0 for solid/fog

		vec4 base_col = COLOR;

		// Sample 3x3 terrain atlas when enabled and tile has a valid revealed cell.
		if (use_terrain_atlas > 0.5 && atlas_cell >= 0.0) {
			float cell_idx = floor(atlas_cell + 0.5);
			float col_idx = mod(cell_idx, 3.0);
			float row_idx = floor(cell_idx / 3.0);
			vec2 uv_center = vec2((col_idx + 0.5) / 3.0, (row_idx + 0.5) / 3.0);
			float uv_radius = (1.0 / 3.0) * 0.47;
			vec2 atlas_uv = uv_center + local_pos * uv_radius;

			// Gentle UV ripple for water tiles.
			if (abs(surface_code - 1.0) < 0.25) {
				vec2 wave_uv = v_world_pos * 0.06;
				atlas_uv += vec2(
					sin(wave_uv.y + t * 1.9) * 0.0045,
					cos(wave_uv.x + t * 1.5) * 0.0045
				);
			}
			vec4 tex_col = texture(terrain_atlas, atlas_uv);
			base_col.rgb = tex_col.rgb * COLOR.rgb;
			base_col.a = tex_col.a * COLOR.a;
		}

		// Per-surface living tabletop effects.
		if (abs(surface_code - 1.0) < 0.25) {
			// WATER: gentle caustic ripples + subtle shoreline shimmer.
			vec2 wp = v_world_pos * 0.085;
			float n1 = value_noise(wp + vec2(t * 0.42, t * 0.24));
			float n2 = value_noise(wp * 1.45 - vec2(t * 0.31, -t * 0.36));
			float caustic = smoothstep(0.54, 0.88, (n1 + n2) * 0.5);
			base_col.rgb = mix(base_col.rgb, base_col.rgb + vec3(0.16, 0.28, 0.36), caustic * 0.72);
			float shore = smoothstep(0.76, 0.96, hex_d) * (0.5 + 0.5 * sin(t * 2.2 + wp.x + wp.y));
			base_col.rgb += vec3(0.10, 0.18, 0.22) * shore * 0.45;
		} else if (abs(surface_code - 2.0) < 0.25) {
			// LAVA / HAZARD: glowing magma veins + molten heat pulse.
			vec2 lp = v_world_pos * 0.075;
			float n1 = value_noise(lp + vec2(t * 0.18, -t * 0.14));
			float n2 = value_noise(lp * 1.8 - vec2(t * 0.12, t * 0.16));
			float ridge = 1.0 - abs(n1 - n2) * 2.2;
			float vein = smoothstep(0.58, 0.94, ridge);
			float pulse = 0.75 + 0.25 * sin(t * 2.6 + v_instance_origin.x * 0.05 + v_instance_origin.y * 0.05);
			vec3 magma_glow = mix(vec3(0.95, 0.26, 0.05), vec3(1.0, 0.76, 0.22), vein);
			base_col.rgb = mix(base_col.rgb * 0.72, magma_glow, vein * 0.78 * pulse);
		} else if (abs(surface_code - 3.0) < 0.25) {
			// FOREST: subtle dappled canopy shimmer.
			vec2 fp = v_world_pos * 0.065;
			float sway = value_noise(fp + vec2(sin(t * 0.55) * 0.45, cos(t * 0.42) * 0.35));
			float dapple = smoothstep(0.45, 0.85, sway);
			base_col.rgb += vec3(0.05, 0.09, 0.03) * (dapple - 0.35);
		} else if (abs(surface_code - 4.0) < 0.25) {
			// SWAMP / ACID: slow toxic/murky sheen.
			vec2 sp = v_world_pos * 0.09;
			float bubble = value_noise(sp + vec2(0.0, -t * 0.22));
			float glow = smoothstep(0.66, 0.92, bubble);
			base_col.rgb += vec3(0.10, 0.18, 0.04) * glow;
		} else if (abs(surface_code - 5.0) < 0.25) {
			// SNOW / ICE: subtle crystalline sparkle.
			vec2 ip = v_world_pos * 0.18;
			float glint = smoothstep(0.82, 0.97, value_noise(ip + vec2(t * 0.2, t * 0.15)));
			base_col.rgb += vec3(0.18, 0.22, 0.28) * glint;
		} else if (abs(surface_code - 6.0) < 0.25) {
			// FOG OF WAR: subtle dark atmospheric drift.
			float mist = value_noise(v_world_pos * 0.035 + vec2(t * 0.08, t * 0.05));
			base_col.rgb += vec3(0.025, 0.028, 0.04) * (mist - 0.5);
		}

		// Extruded elevation bevel / rim shading (for raised or recessed tiles).
		if (abs(elevation) > 0.01) {
			float elev_mag = clamp(abs(elevation), 0.0, 1.0);
			float rim = smoothstep(0.76, 0.96, hex_d);
			// Top-left light direction in 2D screen space (-x, -y).
			vec2 light_dir = normalize(vec2(-0.65, -0.76));
			vec2 n_dir = length(local_pos) > 0.001 ? normalize(local_pos) : vec2(0.0);
			float bevel_dot = dot(n_dir, light_dir) * sign(elevation);
			float highlight_rim = max(bevel_dot, 0.0) * rim * (0.28 + 0.24 * elev_mag);
			float shadow_rim = max(-bevel_dot, 0.0) * rim * (0.34 + 0.28 * elev_mag);
			// Slight overall plateau lift / pit recess tone shift.
			base_col.rgb += vec3(0.05, 0.045, 0.03) * elevation;
			base_col.rgb += vec3(0.95, 0.90, 0.75) * highlight_rim;
			base_col.rgb *= (1.0 - shadow_rim);
		}

		// Crisp hex border line (matching HexArt's 1px beveled border).
		float border_mask = smoothstep(0.92, 0.99, hex_d);
		vec3 border_col = mix(vec3(0.08, 0.08, 0.11), vec3(0.04, 0.04, 0.06), step(5.5, surface_code));
		base_col.rgb = mix(base_col.rgb, border_col, border_mask * 0.65);

		// Smooth illumination / darkness dimming (bright = 1.0, dim = ~0.65, dark = ~0.32).
		if (illumination < 0.99 && surface_code < 5.5) {
			float dark_amount = clamp(1.0 - illumination, 0.0, 0.85);
			vec3 dark_tint = vec3(0.015, 0.02, 0.045);
			base_col.rgb = mix(base_col.rgb, dark_tint, dark_amount * 0.88);
		}

		COLOR = base_col;
	} else if (layer_mode == 1) {
		// ---- PASS 1: TACTICAL HIGHLIGHT OVERLAY ----
		vec2 local_pos = (UV - vec2(0.5)) * 2.0;
		float hex_d = pointy_hex_dist(local_pos);

		float style = floor(v_custom.r + 0.5);
		float pulse_speed = max(v_custom.g, 0.5);
		float border_w = clamp(v_custom.b, 0.03, 0.25);
		float fill_alpha = clamp(v_custom.a, 0.0, 0.6);

		float phase = (v_instance_origin.x + v_instance_origin.y) * 0.012;
		float pulse = 0.78 + 0.22 * sin(t * pulse_speed + phase);

		float border = smoothstep(1.0 - border_w, 1.0 - border_w * 0.25, hex_d);
		float inner_glow = smoothstep(0.65, 1.0, hex_d) * 0.22;

		// Runic corner pips near the 6 pointy-top vertices.
		float corner_dist = length(local_pos);
		float corner_pip = smoothstep(0.86, 0.98, corner_dist) * smoothstep(0.88, 0.99, hex_d);

		float alpha = fill_alpha * (0.85 + 0.15 * pulse);
		if (abs(style - 1.0) < 0.25) {
			// Hover outline ring: crisp pulsing rim with minimal fill.
			alpha = max(fill_alpha, border * 0.92 * pulse);
		} else {
			alpha = max(alpha + inner_glow * pulse, border * 0.88 * pulse);
			alpha = max(alpha, corner_pip * 0.95);
		}

		vec3 col = COLOR.rgb * (1.0 + corner_pip * 0.28 + border * 0.12);
		COLOR = vec4(col, clamp(alpha * COLOR.a, 0.0, 1.0));
	} else {
		// ---- PASS 2: AMBIENT EMBERS / DUST / SPORES ----
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float d = length(p);
		if (d > 1.0) {
			discard;
		}
		float soft = (1.0 - d) * (1.0 - d);
		float twinkle = 0.55 + 0.45 * sin(t * (1.8 + v_custom.g) + v_custom.r * 19.3);
		COLOR = vec4(COLOR.rgb, COLOR.a * soft * twinkle);
	}
}
