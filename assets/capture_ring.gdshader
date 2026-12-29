shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
uniform vec4 tint : source_color=vec4(0.2,0.7,1.0,1.0);
uniform float radius=0.48;
void fragment(){
	vec2 p=UV-vec2(.5);
	float r=length(p);
	float edge=abs(r-radius);
	float glow=exp(-edge*edge/.00013)*.40;
	float line=1.0-smoothstep(.0012,.0038,edge);
	float theta=atan(p.y,p.x);
	float dash=step(.73,fract(theta*3.82));
	float inner=(1.0-smoothstep(.001,.0035,abs(r-(radius-.022))))*dash*.70;
	ALBEDO=mix(tint.rgb,vec3(1.0),line*.40);
	ALPHA=clamp(glow+line*.70+inner,0.0,1.0);
}
