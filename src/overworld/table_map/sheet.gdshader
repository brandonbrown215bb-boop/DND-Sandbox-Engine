shader_type spatial;
// The map sheet: the inked/washed map as albedo, with a slight corner curl.
uniform sampler2D map_tex : source_color, filter_linear;
uniform float curl = 0.035;

void vertex(){
	vec2 c = abs(UV - 0.5)*2.0;
	float corner = smoothstep(0.7, 1.0, c.x)*smoothstep(0.55, 1.0, c.y);
	float edge = pow(c.x, 8.0)*0.004 + pow(c.y, 8.0)*0.003;
	VERTEX.y += corner*corner*curl + edge;
}

void fragment(){
	vec3 m = texture(map_tex, UV).rgb;
	// paper fibre catches the light a little
	ALBEDO = m;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
