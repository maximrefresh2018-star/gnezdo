shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 team_tint : source_color = vec4(.25,.68,.95,1.0);
void vertex() {
	// Thin screen-legible contour, rendered occluded by world geometry.
	VERTEX += NORMAL * .012;
}
void fragment() {
	ALBEDO = team_tint.rgb;
}
