shader_type spatial;
// Painted pewter: vertex colour is the paint, alpha > 0.5 marks bare metal.
// Upward faces get a dry-brush lift; crevices (low AO-ish via normal) a wash.
render_mode cull_disabled;
varying vec3 wn;
void vertex(){ wn = (MODEL_MATRIX*vec4(NORMAL, 0.0)).xyz; }
void fragment(){
	vec3 c = COLOR.rgb;
	float metal = step(0.5, COLOR.a);
	float up = clamp(normalize(wn).y, 0.0, 1.0);
	c *= 0.82 + 0.3*smoothstep(0.55, 1.0, up);
	ALBEDO = c;
	METALLIC = metal*0.3;
	ROUGHNESS = mix(0.62, 0.45, metal);
	SPECULAR = 0.4;
}
