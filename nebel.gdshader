shader_type canvas_item;
// Nebel ueber der Karte, mit weichen Loechern um den Kern und jeden Spaehturm.

uniform vec3 loecher[64];   // Mitte und Radius in Feldern
uniform int anzahl = 0;
uniform float radius = 40.0;
varying vec2 ort;

void vertex() {
	ort = VERTEX / 64.0;
}

float zufall(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float wolken(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(zufall(i), zufall(i + vec2(1.0, 0.0)), f.x),
		mix(zufall(i + vec2(0.0, 1.0)), zufall(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float dicht = 1.0 - smoothstep(radius, radius + 0.8, length(ort));
	for (int i = 0; i < anzahl; i++) {
		dicht *= smoothstep(loecher[i].z, loecher[i].z + 1.4, distance(ort, loecher[i].xy));
	}
	float w = wolken(ort * 0.35 + TIME * 0.03) * 0.6 + wolken(ort * 0.9 - TIME * 0.02) * 0.4;
	COLOR = vec4(mix(vec3(0.105, 0.15, 0.19), vec3(0.17, 0.235, 0.285), w), dicht);
}
