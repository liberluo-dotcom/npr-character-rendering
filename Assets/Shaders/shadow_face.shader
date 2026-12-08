Shader "Custom/shadow_face"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
    }
    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
        }

        HLSLINCLUDE
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Common.hlsl"
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/EntityLighting.hlsl"
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/ImageBasedLighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "BRDF_library.hlsl"

            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHT_SHADOWS 


            CBUFFER_START(UnityPerMaterial)
            float4 _Color; 
            CBUFFER_END
            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 tangentOS : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
                float4 tangentWS : TEXCOORD3;
            };      
        ENDHLSL

        Pass
        {
            Tags { "LightMode" = "UniversalForward" }
            Blend SrcAlpha OneMinusSrcAlpha 
            HLSLPROGRAM
                #pragma vertex vert
                #pragma fragment frag
                Varyings vert(Attributes IN)
                {
                    Varyings OUT;
                    float3 posOS = IN.positionOS.xyz;
                    float3 offset =mul((float3x3)unity_WorldToObject,normalize(shadow_offset(IN.positionOS.xyz)))*-0.01;
                    posOS.xy += offset.xy;
                    posOS.x -=0.02;
                    OUT.positionCS = TransformObjectToHClip(posOS);
                    OUT.positionWS = TransformObjectToWorld(posOS);
                    OUT.normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    OUT.tangentWS = float4(TransformObjectToWorldDir(IN.tangentOS).xyz, IN.tangentOS.w);
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 frag(Varyings IN) : SV_Target
                {
                    
                    return float4(_Color.rgb,0.5);
                }
            ENDHLSL
        }
    }
}
