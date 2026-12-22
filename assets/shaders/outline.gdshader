shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// Inverted-hull outline paired with toon.gdshader.
uniform vec4 outline_color : source_color = vec4(0.055, 0.035, 0.13, 1.0);
uniform float outline_width : hint_range(0.0, 0.2) = 0.025;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
