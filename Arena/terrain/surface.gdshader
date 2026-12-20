shader_type spatial;
render_mode unshaded;

uniform sampler2D surface_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 period = vec3(130.0);
uniform bool horizontal = false;
uniform bool meadow = false;
uniform sampler2D paving_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brightness = 1.0;

varying vec3 terrain_position;
varying vec3 terrain_normal;

void vertex() {
	terrain_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	terrain_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(terrain_normal);
	vec3 p = terrain_position / period;
	vec3 pigment = texture(surface_map, p.xz).rgb;
	if (!horizontal) {
		vec3 weights = pow(abs(n), vec3(5.0));
		weights /= dot(weights, vec3(1.0));
		pigment = pigment * weights.y
			+ texture(surface_map, p.zy).rgb * weights.x
			+ texture(surface_map, p.xy).rgb * weights.z;
	}
	float diffuse = max(dot(n, normalize(vec3(-0.48, 0.77, 0.43))), 0.0);
	float up = smoothstep(-0.3, 0.95, n.y);
	float lit = 0.24 * smoothstep(0.15, 0.47, diffuse) + 0.76 * smoothstep(0.48, 0.80, diffuse);
	vec3 shade = mix(vec3(0.62, 0.68, 0.79), vec3(1.07, 1.045, 1.0), lit);
	shade *= 0.88 + 0.17 * up;
	vec3 surface = pigment * COLOR.rgb * brightness;
	if (meadow) {
		vec2 inset = min(UV, 1.0 - UV);
		float irregular = 0.009 * sin(terrain_position.x * 0.15) * sin(terrain_position.z * 0.12);
		float border = smoothstep(0.003, 0.095, min(inset.x, inset.y) + irregular);
		vec3 paving = texture(paving_map, terrain_position.xz / 470.0).rgb * vec3(0.983, 0.987, 0.975);
		surface = mix(paving, COLOR.rgb, border);
	}
	ALBEDO = surface * shade;
}
