shader_type spatial;
// Sculpted Tabletop Miniature Shader (Self-Contained GLB: Object-Space Normal + Detail/AO + Board Hooks)
// Shared by CombatBoard3D, Dungeon rooms, and Character Creation/Sheet turntable previews.

uniform vec4 base_color : source_color = vec4(0.76, 0.72, 0.64, 1.0);
uniform vec4 wash_color : source_color = vec4(0.14, 0.09, 0.06, 1.0);
uniform vec4 drybrush_color : source_color = vec4(0.96, 0.93, 0.86, 1.0);
uniform vec4 under_color : source_color = vec4(0.24, 0.23, 0.25, 1.0);

uniform float metallic_base = 0.0;
uniform float metallic_edge = 0.0;
uniform float rough_base = 0.56;
uniform float rough_recess = 0.92;
uniform float rough_edge = 0.34;

uniform float wash_strength = 0.82;
uniform float ao_strength = 0.78;
uniform float drybrush_strength = 0.42;
uniform float zenithal_strength = 0.36;
uniform float fresnel_sheen = 0.14;
uniform float emission_strength = 0.0;
uniform vec4 emission_color : source_color = vec4(0.35, 0.88, 1.0, 1.0);
uniform float cut_y = -1e9;

// CombatBoard3D integration uniforms (no-ops when left at defaults in previews)
uniform float hurt = 0.0;
uniform sampler2D light_grid : hint_default_white, filter_nearest, repeat_disable;
uniform vec4 grid_rect = vec4(-6.0, -6.0, 12.0, 12.0);
uniform float grid_on = 0.0;

uniform sampler2D normal_os : hint_default_white, filter_linear_mipmap;
uniform sampler2D detail_map : hint_default_white, filter_linear_mipmap;

varying float local_y;
varying vec3 wpos;

void vertex() {
	local_y = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (local_y < cut_y) {
		discard;
	}

	vec3 n_obj = normalize(texture(normal_os, UV).rgb * 2.0 - 1.0);
	vec3 world_n = normalize((MODEL_NORMAL_MATRIX * n_obj));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	vec3 dt = texture(detail_map, UV).rgb;
	float fine = dt.r * 2.0 - 1.0;
	float broad = dt.g * 2.0 - 1.0;
	float v_ao = clamp(dt.b, 0.05, 1.0);
	float up = clamp(world_n.y * 0.5 + 0.5, 0.0, 1.0);

	// 1. Zenithal undercoat gradient
	vec3 col = mix(under_color.rgb, base_color.rgb, smoothstep(0.18, 0.82, up * 0.85 + 0.15 * v_ao));
	col = mix(base_color.rgb, col, zenithal_strength);

	// 2. Tabletop oil wash pooling in 3D AO pockets + sculpted creases
	float crevice = clamp(-broad * 0.72 - fine * 0.55, 0.0, 1.0);
	float ao_pool = pow(clamp(1.0 - v_ao, 0.0, 1.0), 1.15) * ao_strength;
	float pool = clamp(crevice * wash_strength + ao_pool * 0.82, 0.0, 0.94);
	vec3 washed = mix(col * wash_color.rgb * 2.2, wash_color.rgb, 0.55);
	col = mix(col, washed, pool);

	// 3. Directional top-down drybrush catching sharp sculpted ridges
	float ridge = smoothstep(0.12, 0.78, fine) * smoothstep(0.15, 0.85, v_ao);
	float top_mask = smoothstep(0.22, 0.88, up);
	float dry = ridge * mix(0.45, 1.0, top_mask) * drybrush_strength;
	col = mix(col, drybrush_color.rgb, clamp(dry, 0.0, 0.85));

	// 4. Subtle tabletop resin/satin rim catchlight
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, 3.0) * v_ao * fresnel_sheen;
	col += drybrush_color.rgb * rim * 0.35;

	vec3 light_tint = vec3(0.0);
	if (grid_on > 0.5) {
		vec2 g = (wpos.xz - grid_rect.xy) / grid_rect.zw;
		vec4 lg = texture(light_grid, g);
		col *= mix(0.22, 1.0, lg.a);
		light_tint = lg.rgb;
	}

	// 5. Roughness & Metallic variation
	float metal = clamp(mix(metallic_base, metallic_edge, ridge) * (1.0 - pool * 0.78), 0.0, 1.0);
	float rough = mix(rough_base, rough_edge, ridge * top_mask);
	rough = mix(rough, rough_recess, pool);

	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.12, 0.98);
	AO = mix(1.0, v_ao, 0.82);

	vec3 emit = vec3(0.0);
	if (emission_strength > 0.001) {
		emit += emission_color.rgb * emission_strength * (0.45 + 0.55 * smoothstep(-0.2, 0.6, fine));
	}
	if (grid_on > 0.5) {
		emit += light_tint * col * 0.18;
	}
	if (hurt > 0.05 && hurt <= 1.5) {
		emit += vec3(0.80, 0.12, 0.08) * pow(1.0 - ndotv, 2.4) * clamp(hurt, 0.0, 1.0) * 0.75;
	}
	EMISSION = emit;
}
