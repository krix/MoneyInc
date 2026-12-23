shader_type spatial;
// Boden aus Weltkoordinaten: Erde, Betonplatten, Pfützen und Ölflecken.
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
varying vec2 p;
#include "res://shaders/plaetze.gdshaderinc"

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float rect(vec2 q, vec2 c, vec2 h) {
	vec2 d = abs(q - c) - h;
	return -max(d.x, d.y);
}

void fragment() {
	vec4 macro = texture(mask_tex, p / 43.0);
	vec4 micro = texture(mask_tex, p / 9.0 + 0.3);
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec4 d1 = texture(dirt, p / 7.5);
	vec4 d2 = texture(dirt, rot * p / 9.3);
	float b = smoothstep(0.35, 0.65, macro.a);
	vec4 d = mix(d1, d2, b);
	vec3 dn = mix(texture(dirt_n, p / 7.5).xyz, texture(dirt_n, rot * p / 9.3).xyz, b) - 0.5;
	d.rgb *= mix(0.80, 1.45, macro.b);
	float yard2 = smoothstep(19.5, 23.0, p.x);
	d.rgb = mix(d.rgb, d.rgb * vec3(0.66, 0.66, 0.72), yard2);

	vec4 c = texture(conc, p / 7.0);
	vec3 cn = texture(conc_n, p / 7.0).xyz - 0.5;
	float port = smoothstep(52.5, 55.0, p.x);
	float lab = smoothstep(-53.0, -54.2, p.x);
	d.rgb = mix(d.rgb, vec3(dot(d.rgb, vec3(0.33))) * vec3(0.92, 0.96, 1.12) * 1.25, port);
	float big = max(step(p.x, -20.3), step(53.6, p.x));
	vec2 size = mix(vec2(2.0), vec2(4.0), big);
	vec2 cell = floor(p / size);
	vec2 f = abs(fract(p / size) - 0.5) * size;
	float joint = smoothstep(0.05, 0.015, size.x * 0.5 - max(f.x, f.y));
	c.rgb *= 0.84 + 0.32 * fract(sin(dot(cell, vec2(12.9, 78.2))) * 437.5);
	c.rgb *= 1.0 - 0.7 * joint;
	float area = max(rect(p, vec2(0.0, -5.0), vec2(11.5, 4.2)), rect(p, vec2(-70.0, 0.0), vec2(49.6, 34.0)));
	area = max(area, rect(p, vec2(72.0, -8.0), vec2(18.4, 24.0)));
	// ausgefranster Rand: Erde liegt zuerst in den Fugen
	float con = smoothstep(-0.1, 0.25, area + (micro.r - 0.5) * 2.2 - joint * 0.5 - (d.a - 0.5) * 0.7);

	vec3 col = mix(d.rgb, c.rgb, con);
	vec3 nrm = mix(dn * 1.0, cn * 0.7, con);
	float rough = mix(0.95, 0.82, con);
	float oil = smoothstep(0.86, 0.94, micro.b * 0.65 + macro.r * 0.42) * mix(0.55, 0.9, yard2);
	col = mix(col, col * 0.22, oil);
	rough = mix(rough, 0.32, oil);
	float wet = smoothstep(0.80, 0.90, macro.b + (1.0 - mix(d.a, c.a, con)) * 0.22);
	float pool = smoothstep(0.93, 0.99, macro.b + (1.0 - mix(d.a, c.a, con)) * 0.22);
	col *= mix(1.0, 0.55, wet);
	col = mix(col, vec3(0.03, 0.032, 0.035), pool * 0.7);
	rough = mix(mix(rough, 0.5, wet), 0.04, pool);
	nrm *= 1.0 - pool;
	vec3 glow = vec3(0.0);
	places(p, lab, port, micro.r, joint, cell, col, rough, glow);
	nrm *= 1.0 - 0.8 * lab;
	ALBEDO = col;
	// im Labor leuchten die Fugen
	float pulse = 0.55 + 0.45 * sin(TIME * 1.6 + cell.x * 0.9 + cell.y * 1.7);
	EMISSION = vec3(0.05, 0.75, 0.9) * joint * lab * con * pulse * 0.9 + glow;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	vec3 wn = normalize(vec3(nrm.x * 1.3, 0.5, -nrm.y * 1.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
