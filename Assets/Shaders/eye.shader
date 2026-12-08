Shader "Custom/eye"
{
    Properties
    {
        [NoScaleOffset]_albedo ("albedo",2D) = ""{}
        [NoScaleOffset]_matcap ("mat cap",2D) = ""{}

        [Toggle]_is_matcap_on ("is matcap on",int) = 0
        [Toggle]_is_highlight_offset ("is Offset on",int) = 0
        [Toggle]_is_addlight_on ("is addlight on",int) = 0
        _intensity ("intensity",float) = 1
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
            int _is_matcap_on,
                _is_highlight_offset,
                _is_addlight_on;
            float _intensity;
            CBUFFER_END

            TEXTURE2D(_albedo);
            SAMPLER(sampler_albedo);
            
            TEXTURE2D(_matcap);
            SAMPLER(sampler_matcap);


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

                    float3 positionWS = TransformObjectToWorld(posOS);
                    float3 viewDirWS = normalize(_WorldSpaceCameraPos.xyz - positionWS);
                    float3 viewDirOS = mul((float3x3)unity_WorldToObject, viewDirWS);
                    viewDirOS = normalize(viewDirOS);
                    posOS.xy =lerp(posOS.xy,posOS.xy + viewDirOS.xy * 0.03,_is_highlight_offset);
                    OUT.positionCS = TransformObjectToHClip(posOS);
                    OUT.positionWS = TransformObjectToWorld(posOS);
                    OUT.normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    OUT.tangentWS = float4(TransformObjectToWorldDir(IN.tangentOS).xyz, IN.tangentOS.w);
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 frag(Varyings IN) : SV_Target
                {
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb;
                    float2 fracUV = frac(IN.uv);
                    float2 eyeCenterAreaUV = fracUV - float2(0.5, 0.5);
                    float eyeCenterArea = step(0.25, dot(eyeCenterAreaUV, eyeCenterAreaUV));
                    
                    float2 centeredUV = eyeCenterAreaUV * 2.0;
                    float uvSq = dot(centeredUV, centeredUV);
                    float zHemi = sqrt(max(0.0, 1.0 - min(1.0, uvSq)));
                    float2 corneaTS_xy = 0.125 * 3 *centeredUV;
                    float3 corneaNormalTS = float3(corneaTS_xy, zHemi); 
                    corneaNormalTS = lerp(corneaNormalTS, float3(0, 0, 1), eyeCenterArea);
                    corneaNormalTS.x = -corneaNormalTS.x;
                    float3 normalWS = normalize(IN.normalWS);
                    float3 tangentWS = normalize(IN.tangentWS.xyz);
                    float3 bitangentWS = normalize(cross(normalWS, tangentWS) * IN.tangentWS.w);
                    float3x3 TBN = float3x3(tangentWS, bitangentWS, normalWS);
                    normalWS = normalize(mul(corneaNormalTS, TBN));
                    float3 corneaNormalWS = normalize(normalWS);
                    
                    float2 matuv = GetMatcapUV(corneaNormalWS);
                    half3 mat = SAMPLE_TEXTURE2D(_matcap, sampler_matcap, matuv);
                    mat = lerp(float3(0,0,0),mat,_is_matcap_on);
                    
                    float3 color = albedo + mat * 2;
                    color = RGBToHSV(color);
                    color.g *= _intensity;
                    color = HSVToRGB(color);

                    float3 addlightcolor = addlighton(IN.positionWS);
                    color = lerp( color , 0.5 * color + 0.5 * addlightcolor, _is_addlight_on);
                    return float4(color,1);
                }
            ENDHLSL
        }
    }   
}
