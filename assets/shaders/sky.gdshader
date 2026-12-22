shader_type sky;

// Neo Earth night sky: deep plum gradient, stars, neon horizon glow and a planet.
uniform vec4 top_color : source_color = vec4(0.035, 0.02, 0.11, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.23, 0.1, 0.42, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.06, 0.03, 0.14, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.18, 0.53, 1.0);
uniform vec4 planet_color : source_color = vec4(0.1, 0.94, 0.85, 1.0);
uniform vec3 planet_dir = vec3(-0.35, 0.32, -0.88);
uniform float star_density : hint_range(0.99, 0.9999) = 0.9972;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;
	vec3 col = mix(horizon_color.rgb, top_color.rgb, smoothstep(0.0, 0.6, y));
	col = mix(col, bottom_color.rgb, smoothstep(0.0, -0.35, y));
	float h = fract(sin(dot(floor(dir * 260.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	col += vec3(step(star_density, h) * (0.5 + 0.5 * clamp(y, 0.0, 1.0)));
	float pd = distance(dir, normalize(planet_dir));
	col = mix(col, planet_color.rgb, smoothstep(0.155, 0.145, pd));
	col += planet_color.rgb * smoothstep(0.3, 0.16, pd) * 0.22;
	col += glow_color.rgb * pow(max(0.0, 1.0 - abs(y)), 7.0) * 0.28;
	COLOR = col;
}
