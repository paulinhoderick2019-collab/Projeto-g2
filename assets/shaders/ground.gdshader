shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool is_road = true;
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hgt : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : filter_linear_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float pitch = 83.2;
uniform float street = 19.2;
uniform float origin = -208.0;
uniform float half_size = 217.6;
uniform float minh_z = -41.6;
uniform float wet : hint_range(0.0, 1.0) = 0.8;
uniform float damage : hint_range(0.0, 1.5) = 1.0;
uniform vec4 tint : source_color = vec4(1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float sstep(float a, float b, float x) { return smoothstep(a, b, x); }

void fragment() {
	vec2 p = wpos.xz;
	vec2 uv1 = p / tile;
	vec2 uv2 = p / (tile * 2.93) + vec2(0.37, 0.61);
	vec3 a1 = texture(alb, uv1).rgb;
	vec3 a2 = texture(alb, uv2).rgb;
	vec4 nr1 = texture(nrm, uv1);
	vec3 n2 = texture(nrm, uv2).rgb;
	float hv = texture(hgt, uv1).r;
	float r1 = texture(rgh, uv1).r;
	vec3 mc = texture(macro, p / 120.0).rgb;
	vec3 mc2 = texture(macro, p / 29.0 + vec2(0.3, 0.7)).rgb;
	float bl = sstep(0.3, 0.7, mc.g);
	vec3 asph = mix(a1, a2 * 1.05, 0.38 * bl) * tint.rgb;
	vec3 nmap = mix(nr1.rgb, n2, 0.38 * bl);
	// distância ao meio-fio
	vec2 lat = mod(p - vec2(origin) + vec2(pitch * 0.5), vec2(pitch)) - vec2(pitch * 0.5);
	float ex = street * 0.5 - abs(lat.x);
	float ez = street * 0.5 - abs(lat.y);
	float e = (ex > 0.0 && ez > 0.0) ? length(vec2(ex, ez)) : max(ex, ez);
	// dano
	float D = sstep(0.28, 0.78, 0.55 * mc.r + 0.45 * mc2.g) * damage;
	float low = 1.0 - sstep(0.33, 0.52, hv);
	float edge_m = sstep(1.8, 0.0, e) * (0.55 + 0.45 * mc2.b);
	if (!is_road) {
		edge_m = sstep(0.9, -0.2, -e) * 0.0 + sstep(0.7, 0.0, -e) * (0.6 + 0.4 * mc2.b);
	}
	float soilw = sstep(0.30, 0.75, low * (0.5 + D) + edge_m * 0.55 + D * 0.25);
	float vegw = sstep(0.50, 0.92, D * 0.55 + low * (0.25 + D * 0.9) + edge_m * 0.75 + (mc2.r - 0.5) * 0.5);
	vec3 soil = texture(dirt_a, p / 4.0).rgb * vec3(0.34, 0.32, 0.28);
	vec3 moss = texture(moss_a, p / 3.1).rgb;
	moss = moss * vec3(0.30, 0.50, 0.24);
	vec3 col = mix(asph, soil, soilw * 0.7);
	col = mix(col, moss, vegw);
	vec3 nm = mix(nmap, texture(moss_n, p / 3.1).rgb, vegw);
	float rough = mix(r1, 0.97, max(vegw, soilw));
	// marcações viárias
	float paint_y = 0.0;
	float paint_w = 0.0;
	if (is_road) {
		float s_x = p.x + half_size - 1.0;
		float s_z = p.y + half_size - 1.0;
		bool near_xint = abs(lat.x) < street * 0.5 + 1.5;
		bool near_zint = abs(lat.y) < street * 0.5 + 1.5;
		bool skipA = abs(p.y - minh_z) < street * 0.5 + 0.5;
		// rua A (ao longo de X, linha em z=centro)
		if (!near_xint && !skipA) {
			if (abs(lat.y) < 0.09 && mod(s_x, 7.0) < 3.0) paint_y = 1.0;
			if (abs(abs(lat.y) - (street * 0.5 - 0.9)) < 0.07) paint_w = 1.0;
		}
		// rua B (ao longo de Z)
		if (!near_zint) {
			if (abs(lat.x) < 0.09 && mod(s_z, 7.0) < 3.0) paint_y = 1.0;
			if (abs(abs(lat.x) - (street * 0.5 - 0.9)) < 0.07) paint_w = 1.0;
		}
		// faixas de pedestre
		if (abs(abs(lat.x) - (street * 0.5 + 1.2)) < 1.5 && abs(lat.y) < street * 0.5 - 1.2 && !skipA) {
			if (mod(lat.y + street * 0.5 - 1.2, 2.1) < 0.9) paint_w = 1.0;
		}
		if (abs(abs(lat.y) - (street * 0.5 + 1.2)) < 1.5 && abs(lat.x) < street * 0.5 - 1.2) {
			if (mod(lat.x + street * 0.5 - 1.2, 2.1) < 0.9) paint_w = 1.0;
		}
		float wear = sstep(0.18, 0.62, mc2.r * 0.55 + mc.b * 0.45 - D * 0.25 + (hv - 0.5) * 0.9 - low * 0.8 + (texture(alb, uv1 * 4.0).r - 0.2) * 0.9);
		float pa = (paint_y + paint_w > 0.5) ? wear * (1.0 - vegw) * (1.0 - soilw * 0.9) : 0.0;
		vec3 pc = paint_y > 0.5 ? vec3(0.50, 0.40, 0.12) : vec3(0.46, 0.46, 0.43);
		pc *= (0.55 + 0.45 * texture(alb, uv1 * 6.0).r * 3.0);
		col = mix(col, pc, pa * 0.92);
		rough = mix(rough, 0.72, pa);
	}
	// poças (água parada nas depressões)
	float pud = sstep(0.56, 0.70, (1.0 - mc.r) * 0.62 + (1.0 - mc2.g) * 0.36 + low * 0.12) * wet * (1.0 - vegw * 0.6);
	pud *= is_road ? 1.0 : 0.5;
	col = mix(col, col * 0.38 + vec3(0.012, 0.014, 0.016), pud);
	rough = mix(rough, 0.035, pud);
	nm = mix(nm, vec3(0.5, 0.5, 1.0), pud * 0.9);
	// molhado geral (levemente mais escuro e liso)
	col *= (1.0 - 0.22 * wet);
	rough = mix(rough, rough * 0.55, wet * 0.6);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	SPECULAR = 0.5 + 0.3 * pud;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.8;
	AO = 1.0;
}
