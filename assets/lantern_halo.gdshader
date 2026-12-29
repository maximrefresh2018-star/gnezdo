shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
void fragment(){
    vec2 p=UV-vec2(.5);
    float r=length(p);
    float glow=exp(-r*r*16.0)*(1.0-smoothstep(.26,.50,r));
    ALBEDO=vec3(1.0,.48,.12);
    ALPHA=glow*.33;
}
