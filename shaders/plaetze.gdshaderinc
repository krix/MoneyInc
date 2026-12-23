// Böden von Geheimlabor und Raumhafen: Platten, Warnstreifen, aufgemalte Zeichen und Lichter.
float ring(float r, float a, float b) {
	return smoothstep(a - 0.03, a + 0.03, r) * smoothstep(b + 0.03, b - 0.03, r);
}

float block(vec2 q, vec2 h) {
	vec2 d = abs(q) - h;
	return smoothstep(0.03, -0.03, max(d.x, d.y));
}

// noise = 0..1 für Abrieb, joint = Fugen
void places(vec2 pos, float lab, float port, float noise, float joint, vec2 cell, inout vec3 col, inout float rough, inout vec3 glow) {
	float worn = smoothstep(0.86, 0.60, noise);
	if (lab > 0.01) {
		vec3 tile = vec3(0.17, 0.20, 0.25) * (0.80 + 0.25 * fract(sin(dot(cell, vec2(41.3, 17.9))) * 951.1)) * (0.88 + 0.24 * noise) * (1.0 - 0.75 * joint);
		vec2 e = abs(pos - vec2(-69.8, 0.0)) - vec2(16.2, 15.0);
		float edge = -max(e.x, e.y);
		float band = smoothstep(0.25, 0.30, edge) * smoothstep(0.95, 0.90, edge);
		float hazard = smoothstep(0.47, 0.53, abs(fract((pos.x + pos.y) * 0.55) - 0.5) * 2.0);
		tile = mix(tile, mix(vec3(0.02), vec3(0.85, 0.50, 0.02), hazard), band * worn);
		vec2 q = pos - vec2(-66.0, 6.5); // Strahlenzeichen
		float r = length(q);
		float leaf = smoothstep(-0.06, 0.06, cos(3.0 * atan(q.y, q.x) - 1.5708)) * ring(r, 1.15, 3.1);
		float disc = smoothstep(4.03, 3.97, r);
		tile = mix(tile, vec3(0.80, 0.47, 0.02), disc * worn * 0.9);
		tile = mix(tile, vec3(0.02), max(max(leaf, smoothstep(0.73, 0.67, r)), ring(r, 3.6, 3.8)) * worn);
		col = mix(col, tile, lab);
		rough = mix(rough, 0.42, lab);
		glow += vec3(0.05, 0.75, 0.9) * ring(r, 4.2, 4.32) * lab * (0.6 + 0.4 * sin(TIME * 2.0));
	}
	if (port > 0.01) {
		vec3 c = col * 1.05;
		vec2 q = pos - vec2(66.5, 6.8); // Landeplatz
		float r = length(q);
		float a = atan(q.y, q.x);
		c = mix(c, vec3(0.055, 0.06, 0.07) * (0.8 + 0.5 * noise), smoothstep(5.63, 5.57, r));
		float white = max(ring(r, 4.9, 5.25), max(max(block(q - vec2(1.0, 0.0), vec2(0.26, 1.6)), block(q + vec2(1.0, 0.0), vec2(0.26, 1.6))), block(q, vec2(1.0, 0.26))));
		c = mix(c, vec3(0.82), white * worn);
		c = mix(c, vec3(0.85, 0.48, 0.02), ring(r, 3.3, 3.55) * step(0.35, fract(a * 16.0 / TAU)) * worn);
		// Rollweg vom Tor zum Startplatz
		float way = block(vec2(pos.y + 0.2, 0.0), vec2(0.13, 1.0)) * step(0.4, fract(pos.x * 0.4)) * step(5.7, r);
		c = mix(c, vec3(0.85, 0.48, 0.02), way * worn);
		vec2 e = abs(pos - vec2(69.8, 0.0)) - vec2(16.2, 15.0);
		float edge = -max(e.x, e.y);
		float band = smoothstep(0.25, 0.30, edge) * smoothstep(0.75, 0.70, edge);
		c = mix(c, mix(vec3(0.75), vec3(0.70, 0.10, 0.02), step(0.5, fract((pos.x + pos.y) * 0.25))), band * worn);
		col = mix(col, c, port);
		// Lauflicht um den Landeplatz
		float slot = floor(a * 16.0 / TAU);
		float mid = (slot + 0.5) * TAU / 16.0;
		float lamp = smoothstep(0.17, 0.12, length(q - vec2(cos(mid), sin(mid)) * 5.45));
		float run = 0.35 + 1.6 * pow(max(0.0, cos((slot / 16.0 - TIME * 0.35) * TAU * 2.0)), 6.0);
		glow += vec3(0.3, 0.65, 1.0) * lamp * run * 1.6 * port;
	}
}
