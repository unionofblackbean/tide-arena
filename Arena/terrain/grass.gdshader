shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec2 actors[6];

void vertex() {
	vec2 center = MODEL_MATRIX[3].xz;
	vec2 displacement = vec2(0.0);
	float standing = 1.0;
	for (int i = 0; i < 6; i++) {
		vec2 away = center - actors[i];
		float distance_to_actor = length(away);
		float factor = smoothstep(15.0, 61.0, distance_to_actor);
		if (factor < standing) {
			displacement = away / max(distance_to_actor, 1.0);
			standing = factor;
		}
	}
	float h = VERTEX.y;
	vec2 side = normalize(MODEL_MATRIX[0].xz);
	vec2 ahead = normalize(MODEL_MATRIX[2].xz);
	vec2 lean = vec2(dot(side, displacement), dot(ahead, displacement));
	float wave = sin(TIME * 1.75 + center.x * 0.021 + center.y * 0.018);
	VERTEX.xz += (vec2(0.077, 0.052) * wave + lean * (1.0 - standing) * 0.34) * h * h;
	VERTEX.y *= 0.28 + 0.72 * standing;
	COLOR.rgb *= 0.91 + 0.09 * standing;
}

void fragment() {
	float border = min(min(UV.x, 1.0 - UV.x), (1.0 - UV.y) * 1.6);
	float fill = smoothstep(0.052, 0.105, border);
	float shade = smoothstep(0.24, 0.28, UV.y);
	vec3 base = mix(COLOR.rgb * vec3(0.71, 0.83, 0.83), COLOR.rgb, shade);
	vec2 accent = (UV - vec2(0.39, 0.62)) / vec2(0.17, 0.24);
	float upper_patch = 1.0 - smoothstep(0.90, 1.00, length(accent));
	base = mix(base, min(COLOR.rgb + vec3(0.15, 0.14, 0.10), vec3(1.0)), upper_patch * 0.86);
	ALBEDO = mix(vec3(0.14, 0.34, 0.29), base, fill);
}
