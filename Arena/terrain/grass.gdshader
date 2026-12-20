shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D blade_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 actors[6];

void vertex() {
	vec2 center = MODEL_MATRIX[3].xz;
	vec2 displacement = vec2(0.0);
	float standing = 1.0;
	for (int i = 0; i < 6; i++) {
		vec2 away = center - actors[i];
		float distance_to_actor = length(away);
		float factor = smoothstep(16.0, 64.0, distance_to_actor);
		if (factor < standing) {
			displacement = away / max(distance_to_actor, 1.0);
			standing = factor;
		}
	}
	float h = VERTEX.y;
	vec2 side = normalize(MODEL_MATRIX[0].xz);
	vec2 ahead = normalize(MODEL_MATRIX[2].xz);
	vec2 lean = vec2(dot(side, displacement), dot(ahead, displacement));
	float wave = sin(TIME * 2.0 + center.x * 0.023 + center.y * 0.018);
	VERTEX.xz += (vec2(0.12, 0.065) * wave + lean * (1.0 - standing) * 0.39) * h * h;
	VERTEX.y *= 0.26 + 0.74 * standing;
	COLOR.rgb *= 0.86 + 0.14 * standing;
}

void fragment() {
	vec3 blade = texture(blade_map, UV).rgb;
	ALBEDO = blade * COLOR.rgb * mix(vec3(0.70, 0.84, 0.83), vec3(1.08, 1.04, 0.88), UV.y);
}
