shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
varying float strength;
void vertex(){strength=INSTANCE_CUSTOM.x;}
void fragment(){
    vec2 p=(UV-vec2(.5))*vec2(1.0,1.22);
    float r=length(p);
    float soft=exp(-r*r*14.0)*(1.0-smoothstep(.27,.49,r));
    float lobe=.78+.22*sin(UV.x*18.0+UV.y*12.0);
    ALBEDO=vec3(.69,.49,.30);
    ALPHA=soft*lobe*strength;
}
