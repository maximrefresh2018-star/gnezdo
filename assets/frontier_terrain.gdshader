shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D bricks : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p=world_pos.xz;
	vec3 b=texture(bricks,p*0.52).rgb;
	vec3 s=texture(sand,p*0.36).rgb;
	// Irregular, dusty remnants of plaza pavers rather than obvious overlap rectangles.
	float dust=texture(sand,p*0.068).r;
	float center=1.0-smoothstep(4.0,7.5,abs(p.x)+(dust-.5)*3.2);
	float plaza=1.0-smoothstep(6.0,9.5,abs(p.y)+(dust-.5)*3.3);
	float track=1.0-smoothstep(1.7,3.1,abs(abs(p.x)-18.0)+(dust-.5)*1.8);
	float paved=clamp(center*plaza+track*.44,0.0,1.0);
	vec3 brick_grade=b*vec3(1.22,1.13,1.02);
	vec3 sand_grade=s*vec3(1.12,1.02,.91);
	ALBEDO=mix(sand_grade,brick_grade,paved);
	ROUGHNESS=.96;
}
