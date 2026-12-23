shader_type spatial;
// Lack oder Metall mit Platzern, Kratzern, Rost und Staub. Eckfarbe: R = Verdeckung, G = Kante.
uniform vec3 base_color : source_color = vec3(1.0);
uniform float metallic = 0.1;
uniform float roughness = 0.5;
uniform float wear = 0.5;
uniform float edges = 1.0;
uniform float tex_scale = 0.45;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 opos;
varying vec3 onrm;
varying float height;

void vertex() {
	opos = VERTEX * tex_scale;
	onrm = NORMAL;
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 m = texture(mask_tex, opos.zy) * w.x + texture(mask_tex, opos.xz) * w.y + texture(mask_tex, opos.xy) * w.z;
	vec2 nx = texture(normal_tex, opos.zy).xy - 0.5;
	vec2 ny = texture(normal_tex, opos.xz).xy - 0.5;
	vec2 nz = texture(normal_tex, opos.xy).xy - 0.5;
	vec3 bump = vec3(0.0, -nx.y, nx.x) * w.x + vec3(ny.x, 0.0, -ny.y) * w.y + vec3(nz.x, -nz.y, 0.0) * w.z;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * normalize(n + bump * 1.1));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);

	float edge = COLOR.g * edges;
	float limit = 1.04 - wear * 0.24 - edge * wear * 0.62;
	float chip = smoothstep(limit - 0.02, limit + 0.02, m.r);
	float halo = smoothstep(limit - 0.14, limit, m.r) * (1.0 - chip);
	vec3 rust = mix(vec3(0.10, 0.032, 0.012), vec3(0.34, 0.13, 0.045), m.a);
	vec3 under = mix(rust, vec3(0.30, 0.29, 0.28), edge * 0.55);
	vec3 col = base_color * (0.82 + 0.30 * m.a);
	col = mix(col, col * 1.4 + 0.04, m.g * 0.6 * wear);
	col = mix(col, rust, halo * 0.35);
	col = mix(col, under, chip);
	float dust = smoothstep(0.45, 1.0, m.b) * 0.38 + (1.0 - smoothstep(0.0, 1.1, height)) * 0.22;
	dust += (1.0 - COLOR.r) * 0.3;
	col = mix(col, vec3(0.115, 0.082, 0.055), clamp(dust * (0.35 + wear), 0.0, 0.75));
	ALBEDO = col * mix(0.42, 1.0, COLOR.r);
	METALLIC = mix(metallic, 0.45 * edge, chip) * (1.0 - dust * 0.6);
	ROUGHNESS = clamp(mix(roughness, 0.85 - edge * 0.35, chip) + dust * 0.4 + (m.a - 0.5) * 0.18, 0.05, 1.0);
	AO = COLOR.r;
}
