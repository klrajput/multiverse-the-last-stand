shader_type spatial;
render_mode cull_back, specular_disabled;

// Neo Earth skyline: toon walls with lit window grid.
uniform vec4 wall_color : source_color = vec4(0.11, 0.06, 0.25, 1.0);
uniform vec4 window_a : source_color = vec4(1.0, 0.9, 0.0, 1.0);
uniform vec4 window_b : source_color = vec4(0.1, 0.94, 0.85, 1.0);
uniform vec4 window_c : source_color = vec4(1.0, 0.18, 0.53, 1.0);
uniform vec2 grid = vec2(5.0, 9.0);
uniform float lit_ratio : hint_range(0.0, 1.0) = 0.42;
uniform float emission_energy : hint_range(0.0, 4.0) = 1.5;
uniform float seed = 0.0;
uniform vec4 rim_color : source_color = vec4(0.1, 0.94, 0.85, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.36, 0.66, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.0) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * grid);
	vec2 f = fract(UV * grid);
	float h = hash(cell);
	float lit = step(1.0 - lit_ratio, h);
	float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.22, f.y) * step(f.y, 0.82);
	vec3 wcol = mix(window_a.rgb, window_b.rgb, step(0.5, fract(h * 7.31)));
	wcol = mix(wcol, window_c.rgb, step(0.82, fract(h * 3.17)));
	ALBEDO = wall_color.rgb + wcol * win * lit * 0.3;
	EMISSION = wcol * win * lit * emission_energy;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION += rim_color.rgb * rim * rim_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(0.15, 0.22, ndl);
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), band);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.3 + 0.7 * band) * shade * 0.85;
}
