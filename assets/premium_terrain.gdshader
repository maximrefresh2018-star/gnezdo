shader_type spatial;
render_mode diffuse_lambert,specular_disabled;
uniform sampler2D bricks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D baked_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D light_map : filter_linear_mipmap, repeat_disable;
uniform bool baked_ground_mode=false;
uniform bool has_light_map=false;
uniform float static_shadow_strength : hint_range(0.0,1.0)=0.0;
varying vec3 world_pos;
void vertex(){
    world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    vec2 p=world_pos.xz;
    vec2 world_uv=clamp((p+vec2(27.0,33.0))/vec2(54.0,66.0),vec2(0.0),vec2(1.0));
    vec3 surface_color;
    if (baked_ground_mode){
        // Adaptive low tier: 1 albedo lookup, retaining the exact surface blend.
        surface_color=texture(baked_color,world_uv).rgb;
    } else {
        vec2 buv=p*.43;
        vec2 suv=p*.82;
        vec3 b=texture(bricks,buv).rgb;
        vec3 s=texture(sand,suv).rgb;
        float noise0=texture(sand,p*.057).r;
        float strip=1.0-smoothstep(3.3,6.9,abs(p.x)+(noise0-.36)*5.0);
        float plaza=1.0-smoothstep(5.0,14.0,abs(p.y)+(noise0-.36)*4.0);
        float edge=1.0-smoothstep(.45,1.4,abs(abs(p.x)-9.0));
        float track=1.0-smoothstep(.8,2.6,abs(abs(p.x)-18.0));
        float paved=clamp(strip*(.55+.42*plaza)+edge*.8+track*.42,0.0,1.0);
        float mottling=.80+.30*texture(sand,p*.18).g;
        vec3 brick_grade=b*vec3(1.04,.94,.88);
        vec3 sand_grade=s*vec3(1.04,.96,.87)*mottling;
        surface_color=mix(sand_grade,brick_grade,paved);
        NORMAL_MAP=mix(texture(sand_normal,suv).rgb,texture(brick_normal,buv).rgb,paved);
        NORMAL_MAP_DEPTH=.65;
    }
    if (has_light_map){
        // R = local contact shading, G = actual-direction static sun visibility.
        // On the detail tier dynamic sun shadows are not double-applied.
        vec2 light=texture(light_map,world_uv).rg;
        surface_color*=light.r*mix(1.0,light.g,static_shadow_strength);
    }
    ALBEDO=surface_color;
    ROUGHNESS=.94;
}
