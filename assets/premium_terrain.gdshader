shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
uniform sampler2D bricks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_pos;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    vec2 p=world_pos.xz;
    vec2 buv=p*.63;
    vec2 suv=p*.82;
    vec3 b=texture(bricks,buv).rgb;
    vec3 s=texture(sand,suv).rgb;
    float noise0=texture(sand,p*.057).r;
    float strip=1.0-smoothstep(3.3,6.9,abs(p.x)+(noise0-.36)*5.0);
    float plaza=1.0-smoothstep(5.0,14.0,abs(p.y)+(noise0-.36)*4.0);
    float edge=1.0-smoothstep(.45,1.4,abs(abs(p.x)-9.0));
    float track=1.0-smoothstep(.8,2.6,abs(abs(p.x)-18.0));
    float paved=clamp(strip*(.55+.42*plaza)+edge*.8+track*.42,0.0,1.0);
    // Wide worn cobblestone path and sandy side streets, no visible rectangle seam.
    float mottling=.86+.24*texture(sand,p*.18).g;
    vec3 brick_grade=b*vec3(1.14,1.02,.93);
    vec3 sand_grade=s*vec3(1.04,.96,.87)*mottling;
    ALBEDO=mix(sand_grade,brick_grade,paved);
    NORMAL_MAP=mix(texture(sand_normal,suv).rgb,texture(brick_normal,buv).rgb,paved);
    NORMAL_MAP_DEPTH=.65;
    ROUGHNESS=.94;
}
