shader_type canvas_item;
// Paper + watercolour wash from per-hex data + inked layer composite + fog + lamplight.
uniform sampler2D ink_tex : filter_linear;
uniform sampler2D hex_data : filter_nearest;
uniform vec2 res = vec2(1920.0, 1080.0);
uniform vec2 origin;
uniform float R = 70.0;
uniform float night = 0.0;
uniform vec2 lamp;
uniform vec3 wash[9];
uniform float vignette = 1.0;

float h21(vec2 p){ p = fract(p*vec2(123.34, 456.21)); p += dot(p, p+45.32); return fract(p.x*p.y); }
float noise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h21(i), h21(i+vec2(1.0,0.0)), f.x), mix(h21(i+vec2(0.0,1.0)), h21(i+vec2(1.0,1.0)), f.x), f.y); }
float fbm(vec2 p){ float a = 0.5, s = 0.0; for(int i = 0; i < 5; i++){ s += a*noise(p); p = p*2.03 + 17.1; a *= 0.5; } return s; }

vec4 cell(vec2 px){
	vec2 p = (px - origin)/R;
	float q = 0.57735*p.x - 0.33333*p.y, r = 0.66667*p.y, s = -q-r;
	float rq = round(q), rr = round(r), rs = round(s);
	float dq = abs(rq-q), dr = abs(rr-r), ds = abs(rs-s);
	if(dq > dr && dq > ds) rq = -rr-rs; else if(dr > ds) rr = -rq-rs;
	ivec2 t = ivec2(int(rq)+32, int(rr)+32);
	if(t.x < 0 || t.y < 0 || t.x > 63 || t.y > 63) return vec4(0.0);
	return texelFetch(hex_data, t, 0);
}

void fragment(){
	vec2 px = UV*res;
	// paper
	vec3 paper = vec3(0.91, 0.85, 0.71);
	float st = fbm(px*0.004);
	paper *= 0.9 + 0.12*st;
	paper *= 1.0 - 0.06*smoothstep(0.55, 0.8, fbm(px*0.011 + 3.0));
	paper *= 0.97 + 0.03*noise(vec2(px.x*0.9, px.y*0.05));
	// watercolour wash: warped, multi-sample so terrain edges bleed into each other
	vec2 warp = (vec2(fbm(px*0.012), fbm(px*0.012 + 9.3)) - 0.5)*R*1.1;
	vec3 wc = vec3(0.0); float wa = 0.0, rev = 0.0, vis = 0.0;
	for(int i = 0; i < 6; i++){
		float a = float(i)*1.047;
		vec4 c = cell(px + warp + vec2(cos(a), sin(a))*R*0.3);
		float g = c.g;
		float revealed = step(0.4, g);           // 128 / 255
		float visible = step(0.9, g);            // 255
		int ti = int(round(c.r*255.0/20.0));
		wc += wash[clamp(ti, 0, 8)]*revealed; wa += revealed;
		rev += revealed; vis += visible;
	}
	rev /= 6.0; vis /= 6.0;
	// ragged explored edge: noise pushes the threshold around
	float edge = rev + (fbm(px*0.03 + 5.0) - 0.5)*0.55;
	float revm = smoothstep(0.3, 0.55, edge);
	vec3 col = paper;
	if(wa > 0.0){
		vec3 w = wc/wa;
		float gran = 0.75 + 0.5*fbm(px*0.09);
		w = mix(vec3(dot(w, vec3(0.33))), w, 0.75);
		float amt = revm*(0.42 + 0.2*vis)*gran;
		col = mix(col, col*w*1.12, clamp(amt, 0.0, 1.0));
		// pigment pools a touch darker just inside the explored edge
		col *= 1.0 - 0.1*smoothstep(0.3, 0.5, edge)*(1.0 - smoothstep(0.5, 0.75, edge));
	}
	// ink, with a little bleed and grain
	vec2 px1 = 1.0/res;
	vec4 k = texture(ink_tex, UV);
	vec4 kb = (texture(ink_tex, UV + vec2(px1.x, 0.0)) + texture(ink_tex, UV - vec2(px1.x, 0.0))
		+ texture(ink_tex, UV + vec2(0.0, px1.y)) + texture(ink_tex, UV - vec2(0.0, px1.y)))*0.25;
	float ink = k.a*(1.0 - k.r);
	ink = max(ink, 0.3*kb.a*(1.0 - kb.r));
	float pencil = k.b;
	ink *= mix(0.82 + 0.18*noise(px*0.7), 0.45 + 0.55*noise(px*vec2(1.6, 0.4)), pencil);
	vec3 inkc = mix(vec3(0.17, 0.1, 0.06), vec3(0.36, 0.36, 0.4), pencil);
	col = mix(col, inkc, clamp(ink, 0.0, 1.0));
	// vignette + lamplight
	vec2 v = UV - 0.5;
	col *= 1.0 - 0.35*dot(v, v)*2.0*vignette;
	float ld = length(px - lamp)/(R*4.2);
	float pool = exp(-ld*ld*1.6);
	vec3 lampc = vec3(1.0, 0.72, 0.42);
	col = mix(col, col*(vec3(0.22, 0.23, 0.33) + lampc*pool*1.25), night);
	COLOR = vec4(col, 1.0);
}
