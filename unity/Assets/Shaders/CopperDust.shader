Shader "CopperCrossing/AmbientDust"
{
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "RenderPipeline"="UniversalPipeline" }
        Pass
        {
            Tags { "LightMode"="UniversalForward" }
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct Attributes { float4 positionOS : POSITION; half4 color : COLOR; float2 uv : TEXCOORD0; };
            struct Varyings { float4 positionCS : SV_POSITION; half4 color : COLOR; float2 uv : TEXCOORD0; };
            Varyings vert(Attributes v)
            {
                Varyings o;
                o.positionCS=TransformObjectToHClip(v.positionOS.xyz);
                o.color=v.color;
                o.uv=v.uv;
                return o;
            }
            half4 frag(Varyings i) : SV_Target
            {
                half2 p=(half2)i.uv*2.0h-1.0h;
                half r2=dot(p,p);
                half soft=saturate(1.0h-r2);
                // Diffuse imperceptible edge, brighter center; no hard square.
                return half4(i.color.rgb,i.color.a*soft*soft);
            }
            ENDHLSL
        }
    }
}
