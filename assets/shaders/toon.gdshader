shader_type spatial;
render_mode cull_back, specular_disabled;

// One shared toon shader (crazy-visuals): 2 light bands + rim light + emission.
uniform vec4 base_color : source_color = vec4(1.0, 0.9, 0.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 0.7;
uniform float rim_power : hint_range(0.5, 8.0) = 2.6;
uniform vec4 shadow_tint : source_color = vec4(0.42, 0.36, 0.66, 1.0);
uniform float band_low : hint_range(0.0, 1.0) = 0.1;
uniform float band_high : hint_range(0.0, 1.0) = 0.56;
uniform float band_softness : hint_range(0.001, 0.25) = 0.025;

void fragment() {
	ALBEDO = base_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	EMISSION = emission_color.rgb * emission_energy + rim_color.rgb * rim * rim_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(band_low - band_softness, band_low + band_softness, ndl);
	float band2 = smoothstep(band_high - band_softness, band_high + band_softness, ndl);
	float lit = band1 * 0.38 + band2 * 0.62;
	vec3 shade = mix(shadow_tint.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * lit * shade * 0.85;
}
