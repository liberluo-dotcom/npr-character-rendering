Shader "Custom/hair"
{
	Properties
    {
        _BaseColor ("Color", Color) = (1,1,1,1)
        [Toggle]_has_trans ("is obj has trans" , int) = 0

        [NoScaleOffset]_albedo ("Main texture", 2D) = "white" {}      
        [NoScaleOffset]_normal_map ("Normal Map", 2D) = "bump" {}
        [NoScaleOffset]_ramp("ramp",2D) = ""{}
        [NoScaleOffset]_mso("mso",2D) = ""{}
        [NoScaleOffset]_mask1("mask1",2D) = ""{}
        [NoScaleOffset]_noise("noise",2D) = ""{}
        [NoScaleOffset]_ramp_hl("ramp hl",2D) = ""{}
        [NoScaleOffset]_noise_hl("noise hl",2D) = ""{}
        _ramp_intensity("_ramp_intensity",Range(0,1)) = 0.1     
        _ambient_intensity("ambient intensity",float) = 1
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
            float4 _BaseColor;
            float _ramp_intensity,_ambient_intensity;
            int _has_trans;
            CBUFFER_END

            TEXTURE2D(_albedo);
            SAMPLER(sampler_albedo);
            
            TEXTURE2D(_mso);
            SAMPLER(sampler_mso);
            
            TEXTURE2D(_mask1);
            SAMPLER(sampler_mask1);
            
            TEXTURE2D(_noise);
            SAMPLER(sampler_noise);

            TEXTURE2D(_normal_map);
            SAMPLER(sampler_normal_map);

            TEXTURE2D(_ramp);
            SAMPLER(sampler_ramp);
            
            TEXTURE2D(_ramp_hl);
            SAMPLER(sampler_ramp_hl);
            
            TEXTURE2D(_noise_hl);
            SAMPLER(sampler_noise_hl);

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


        //forward-----------------------------------------------------------------------------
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
                    OUT.positionCS = TransformObjectToHClip(IN.positionOS.xyz);
                    OUT.positionWS = TransformObjectToWorld(IN.positionOS.xyz);
                    OUT.normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    OUT.tangentWS = float4(TransformObjectToWorldDir(IN.tangentOS).xyz, IN.tangentOS.w);
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 frag(Varyings IN) : SV_Target
                {
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb ;              
                    half4 mso = SAMPLE_TEXTURE2D(_mso, sampler_mso, IN.uv); //b=ao,                                           
                    half4 mask1 = SAMPLE_TEXTURE2D_LOD(_mask1, sampler_mask1, IN.uv, 0);
                    float a = lerp(1 , SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).a , _has_trans);
            
                    //normal--------------------------------------------------------------------------
                    float3 tangentNormal = UnpackNormal(SAMPLE_TEXTURE2D(_normal_map, sampler_normal_map, IN.uv));
                    float3 normalWS = normalize(IN.normalWS);
                    float3 tangentWS = normalize(IN.tangentWS.xyz);
                    float3 bitangentWS = normalize(cross(normalWS, tangentWS) * IN.tangentWS.w);
                    float3x3 TBN = float3x3(tangentWS, bitangentWS, normalWS);
                    float3 hnormalWS = normalize(mul(tangentNormal, TBN));
                    float3 hbitangentWS =  normalize(cross(hnormalWS, tangentWS))* IN.tangentWS.w;   
                    float3 htangentWS = normalize(cross(hnormalWS, bitangentWS));
                    //view----------------------------------------------------------------------------
                    float3 viewDirWS = GetWorldSpaceViewDir(IN.positionWS);
                    float3 viewDir = normalize(viewDirWS);
                    float NdotV = max(dot(normalWS, viewDir), 0.0);

                    //PBR
                    float3 F = FresnelTerm(0.04, NdotV);
                    float3 color = (1.0-F) * albedo * 0.9 * mso.b ;
                    color += (1 - mso.b)*_BaseColor;
                    color += F * albedo + RAMPLight_direct( hnormalWS, viewDir, albedo, mso.r, 1 - mso.g, IN.positionWS, _ramp, sampler_ramp,_ramp_intensity);
                    float3 spec = RAMPLight_direct_kk(IN.uv,htangentWS,hnormalWS,hbitangentWS, viewDir, 1 - mso.g, IN.positionWS,_ramp_hl,sampler_ramp_hl,_noise_hl,sampler_noise_hl) * mask1.r;
                    return half4(color + spec,a);
                }
            ENDHLSL
        }
        //outline-----------------------------------------------------------------------------
        Pass
        {
            Name "outline_pass"
            Tags { 
                    "LightMode" = "SRPDefaultUnlit" 
                    "Queue" = "Geometry"
                 }
            Cull Front
            Blend SrcAlpha OneMinusSrcAlpha 
            HLSLPROGRAM
                #pragma vertex vertoutline
                #pragma fragment fragoutline               
                Varyings vertoutline(Attributes IN)
                {
                    Varyings OUT;
                    float4 posCS = TransformObjectToHClip(IN.positionOS.xyz);
                    float3 normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    float3 normalCS = mul((float3x3)UNITY_MATRIX_VP, normalWS);
                    
                    half3 mask1 = SAMPLE_TEXTURE2D_LOD(_mask1, sampler_mask1, IN.uv, 0);
                    float2 offset = normalCS.xy * 0.002 * posCS.w * (1-mask1);
                    posCS.xy += offset;
                    OUT.positionCS = posCS;
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 fragoutline(Varyings IN) : SV_Target
                {
                    half4 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv); 
                    half3 hsv = RGBToHSV(albedo.rgb);
                    hsv.z *= 0.5;
                    half3 darkenedAlbedo = HSVToRGB(hsv);
                    return float4(darkenedAlbedo, albedo.a);
                }
            ENDHLSL
        }
        //shadow_caster----------------------------------------------------------------------
        Pass
        {
            Name "ShadowCaster"
            Tags { 
                    "LightMode" = "ShadowCaster" 
                 }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            HLSLPROGRAM
            #pragma vertex ShadowVert
            #pragma fragment ShadowFrag
            float3 _LightDirection;
            Varyings ShadowVert(Attributes input)
            {
                Varyings output;
                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
                float3 biasedPosWS = ApplyShadowBias(positionWS, normalWS, _LightDirection);
                output.positionCS = TransformWorldToHClip(biasedPosWS);
                output.uv = input.uv;
                return output;
            }

            half4 ShadowFrag(Varyings input) : SV_TARGET
            {
                return 0;
            }
            ENDHLSL
        }
    }
}
