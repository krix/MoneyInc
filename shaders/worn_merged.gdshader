shader_type spatial;
// Handyfassung von worn: Farbe und Verschleiß stecken in den Eckpunkten, eine Textur statt sechs Abfragen.
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
varying vec3 opos;
varying vec3 onrm;
varying float height;
varying flat vec4 base;
varying flat vec4 prop;

void vertex() {
	opos = VERTEX * 0.45;
	onrm = NORMAL;
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	// Compatibility rechnet Materialfarben ohne Umwandlung, deshalb hier auch nicht
	base = vec4(CUSTOM0.rgb, 1.0);
	prop = vec4(UV, UV2); // Metall, Rauheit, Verschleiß, Leuchten
}

void fragment() {
	vec3 w = abs(normalize(onrm));
	vec2 uv = w.x > w.y && w.x > w.z ? opos.zy : (w.y > w.z ? opos.xz : opos.xy);
	vec4 m = texture(mask_tex, uv);
	float wear = prop.b;
	float edge = COLOR.g;
	float limit = 1.04 - wear * 0.24 - edge * wear * 0.62;
	float chip = smoothstep(limit - 0.03, limit + 0.03, m.r) * step(0.01, wear);
	vec3 rust = mix(vec3(0.10, 0.032, 0.012), vec3(0.34, 0.13, 0.045), m.a);
	vec3 col = base.rgb * (0.82 + 0.30 * m.a);
	col = mix(col, col * 1.4 + 0.04, m.g * 0.6 * wear);
	col = mix(col, mix(rust, vec3(0.30, 0.29, 0.28), edge * 0.55), chip);
	float dust = smoothstep(0.45, 1.0, m.b) * 0.38 + (1.0 - smoothstep(0.0, 1.1, height)) * 0.22 + (1.0 - COLOR.r) * 0.3;
	col = mix(col, vec3(0.115, 0.082, 0.055), clamp(dust * (0.35 + wear), 0.0, 0.75) * step(0.01, wear));
	ALBEDO = col * mix(0.42, 1.0, COLOR.r);
	METALLIC = prop.r * (1.0 - chip);
	ROUGHNESS = clamp(mix(prop.g, 0.8, chip) + dust * 0.4 * wear, 0.05, 1.0);
	EMISSION = base.rgb * prop.a * 4.0;
}
