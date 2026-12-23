shader_type spatial;
// Wie worn_merged, aber mit allen Einzelheiten der PC-Fassung (worn). Für die Grafikstufe Hoch.
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 opos;
varying vec3 onrm;
varying float height;
varying flat mat3 turn; // Drehung des Teils, auch bei gesammelt gezeichneten
varying flat vec4 base;
varying flat vec4 prop;

void vertex() {
	opos = VERTEX * 0.45;
	onrm = NORMAL;
	turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	// Compatibility rechnet Materialfarben ohne Umwandlung, deshalb hier auch nicht
	base = vec4(CUSTOM0.rgb, 1.0);
	prop = vec4(UV, UV2); // Metall, Rauheit, Verschleiß, Leuchten
}

void fragment() {
	vec3 base_color = base.rgb;
	float wear = prop.b;
	float worn = step(0.01, wear); // glatte Teile ohne Verschleiß bleiben sauber
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec4 m = texture(mask_tex, opos.zy) * w.x + texture(mask_tex, opos.xz) * w.y + texture(mask_tex, opos.xy) * w.z;
	vec2 nx = texture(normal_tex, opos.zy).xy - 0.5;
	vec2 ny = texture(normal_tex, opos.xz).xy - 0.5;
	vec2 nz = texture(normal_tex, opos.xy).xy - 0.5;
	vec3 bump = vec3(0.0, -nx.y, nx.x) * w.x + vec3(ny.x, 0.0, -ny.y) * w.y + vec3(nz.x, -nz.y, 0.0) * w.z;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (turn * bump) * 1.1 * worn);

	float edge = COLOR.g;
	float limit = 1.04 - wear * 0.24 - edge * wear * 0.62;
	float chip = smoothstep(limit - 0.02, limit + 0.02, m.r) * worn;
	float halo = smoothstep(limit - 0.14, limit, m.r) * (1.0 - chip) * worn;
	vec3 rust = mix(vec3(0.10, 0.032, 0.012), vec3(0.34, 0.13, 0.045), m.a);
	vec3 under = mix(rust, vec3(0.30, 0.29, 0.28), edge * 0.55);
	vec3 col = base_color * (0.82 + 0.30 * m.a);
	col = mix(col, col * 1.4 + 0.04, m.g * 0.6 * wear);
	col = mix(col, rust, halo * 0.35);
	col = mix(col, under, chip);
	float dust = smoothstep(0.45, 1.0, m.b) * 0.38 + (1.0 - smoothstep(0.0, 1.1, height)) * 0.22;
	dust = (dust + (1.0 - COLOR.r) * 0.3) * worn;
	col = mix(col, vec3(0.115, 0.082, 0.055), clamp(dust * (0.35 + wear), 0.0, 0.75));
	ALBEDO = col * mix(0.42, 1.0, COLOR.r);
	METALLIC = mix(prop.r, 0.45 * edge, chip) * (1.0 - dust * 0.6);
	ROUGHNESS = clamp(mix(prop.g, 0.85 - edge * 0.35, chip) + dust * 0.4 + (m.a - 0.5) * 0.18, 0.05, 1.0);
	AO = COLOR.r;
	EMISSION = base.rgb * prop.a * 4.0;
}
