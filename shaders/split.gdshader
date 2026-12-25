shader_type canvas_item;
// Zeigt die Ansicht von Spieler 2 auf dessen Seite der Trennlinie.
uniform vec2 size = vec2(1600.0, 900.0);
uniform vec2 center = vec2(0.5);
uniform vec2 normal = vec2(1.0, 0.0);
uniform float line = 3.0;

void fragment() {
	float d = dot((UV - center) * size, normal);
	float bar = 1.0 - smoothstep(line - 1.0, line + 0.5, abs(d));
	float side = smoothstep(-0.7, 0.7, d);
	vec3 view = texture(TEXTURE, UV).rgb;
	COLOR = vec4(mix(view, vec3(0.05, 0.06, 0.09), bar), max(side, bar));
}
