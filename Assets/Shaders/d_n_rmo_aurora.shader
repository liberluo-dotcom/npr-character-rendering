Shader "Custom/d_n_rmo_aurora"
{
    Properties
    {
        _BaseColor ("Color", Color) = (1,1,1,1)
        [Toggle]_has_trans ("is obj has trans" , int) = 0

        [NoScaleOffset]_albedo ("Main texture", 2D) = "white" {}
        
        [Toggle]_is_normal_on("is_normal_on", int) = 0
        [NoScaleOffset]_normal_map ("Normal Map", 2D) = "bump" {}
        
        [Toggle]_is_rmo_on("is_rmo_on", int) = 0
        [NoScaleOffset]_rmo ("Roughness-Metallic-Occlusion", 2D) = "white" {}
        
        [NoScaleOffset]_GlobalEnvCube("GlobalEnvCube", Cube) = ""
        
        [Toggle]_is_Emission_on("is_Emission_on", int) = 0
        [NoScaleOffset]_Emission("Emission", 2D) = "Black" {}
        _emi_intensity("emission intensity",float) = 1
        
        [NoScaleOffset]_ramp("ramp",2D) = ""{}
        _ramp_intensity("_ramp_intensity",Range(0,1)) = 0.1

        [Toggle]_is_spec_ramp_on("is_spec_ramp_on", int) = 0
        [NoScaleOffset]_spec_ramp("spec ramp",2D) = ""{}
        _spec_ramp_intensity("_spec_ramp_intensity",Range(0,1)) = 0.1

        [Toggle]_is_sss_on("is_sss_on", int) = 0
        _sss_color("sss color",color) = (1,1,1,1)
        _sss_size("sss size",float) = 1

        [Toggle]_apply_lut("apply LUT",int) = 0
        [NoScaleOffset]_lut("LUT",2D) = ""{}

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
            float4 _BaseColor,
                _sss_color;
            int _is_Emission_on, 
                _is_normal_on, 
                _is_rmo_on,
                _is_spec_ramp_on,
                _is_sss_on,
                _apply_lut;
            float _emi_intensity, 
                _ramp_intensity, 
                _spec_ramp_intensity,
                _sss_size,
                _ambient_intensity;
            int _has_trans;
            CBUFFER_END

            TEXTURECUBE(_GlobalEnvCube);
            SAMPLER(sampler_GlobalEnvCube);

            TEXTURE2D(_albedo);
            SAMPLER(sampler_albedo);

            TEXTURE2D(_normal_map);
            SAMPLER(sampler_normal_map);

            TEXTURE2D(_rmo);
            SAMPLER(sampler_rmo);

            TEXTURE2D(_Emission);
            SAMPLER(sampler_Emission);

            TEXTURE2D(_ramp);
            SAMPLER(sampler_ramp);

            TEXTURE2D(_spec_ramp);
            SAMPLER(sampler_spec_ramp);
            
            TEXTURE2D(_lut);
            SAMPLER(sampler_lut);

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
                    //texture--rmo(r->_Metallic,b->_Occlusion,a->_Roughness,g->gloal_mask)------------
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb * _BaseColor.rgb;
                    float _Roughness = 1- SAMPLE_TEXTURE2D(_rmo, sampler_rmo, IN.uv).a;
                    float _Metallic = SAMPLE_TEXTURE2D(_rmo, sampler_rmo, IN.uv).r;
                    float _Occlusion = SAMPLE_TEXTURE2D(_rmo, sampler_rmo, IN.uv).b;
                    float3 emi = SAMPLE_TEXTURE2D(_Emission,sampler_Emission,IN.uv);
                    float a = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).a;
                    a = lerp(1 , a , _has_trans);
                    _Roughness = lerp(0.9,_Roughness,_is_rmo_on);
                    _Metallic = lerp(0,_Metallic,_is_rmo_on);
                    _Occlusion = lerp(1,_Occlusion,_is_rmo_on);
                    emi = lerp(float3(0,0,0),emi,_is_Emission_on);
                    
                    //normal--------------------------------------------------------------------------
                    float3 tangentNormal = UnpackNormal(SAMPLE_TEXTURE2D(_normal_map, sampler_normal_map, IN.uv));
                    float3 normalWS = normalize(IN.normalWS);
                    float3 tangentWS = normalize(IN.tangentWS.xyz);
                    float3 bitangentWS = normalize(cross(normalWS, tangentWS) * IN.tangentWS.w);
                    float3x3 TBN = float3x3(tangentWS, bitangentWS, normalWS);
                    normalWS = normalize(mul(tangentNormal, TBN));
                    normalWS = lerp(IN.normalWS,normalWS,_is_normal_on);
                    
                    //view----------------------------------------------------------------------------
                    float3 viewDirWS = GetWorldSpaceViewDir(IN.positionWS);
                    float3 viewDir = normalize(viewDirWS);
                    
                    float NdotV = max(dot(normalWS, viewDir), 0.0);

                    //sss------------------------------------------------------------
                    float sss_NoV = NdotV * 0.85 + 0.15;
                    float sss_area = saturate(_sss_size * (1.0 - sss_NoV));
                    float3 sssColorEffect = lerp(float3(1.0, 1.0, 1.0), _sss_color, sss_area);
                    float3 albedo_sssRefine = albedo.rgb * sssColorEffect;
                    albedo = lerp(albedo,albedo_sssRefine,_is_sss_on);

                    //PBR
                    float3 f0 = lerp(0.04, albedo, _Metallic);
                    float3 F = FresnelTerm(f0, NdotV);
                    float3 kD = (1.0 - F) * (1.0 - _Metallic);

                    //IBL
                    float maxMip = 8.0;
                    float3 irradiance = SAMPLE_TEXTURECUBE_LOD(_GlobalEnvCube, sampler_GlobalEnvCube, normalWS, maxMip).rgb;
                    float3 ambientDiffuse = kD * albedo * irradiance * _Occlusion ;
                    float specularMip = _Roughness * maxMip;
                    float3 reflectVec = reflect(-viewDir, normalWS);
                    float3 prefilteredColor = SAMPLE_TEXTURECUBE_LOD(_GlobalEnvCube, sampler_GlobalEnvCube, reflectVec, specularMip).rgb;
                    float3 indirectSpecular = prefilteredColor * F  * _Occlusion;
                    half3 ambient = ambientDiffuse + indirectSpecular; 
                    half3 color = ambient + emi * _emi_intensity;                 
                    color = RGBToHSV(color);
                    color.b *= _ambient_intensity;
                    color = HSVToRGB(color);
                    half3 directl = RAMPLight_direct( normalWS, viewDir, albedo, _Metallic, _Roughness, IN.positionWS, _ramp, sampler_ramp, _ramp_intensity);
                    color += directl;
                    half3 specc = SPECRAMPLight_direct( normalWS, viewDir, albedo, _Metallic, _Roughness, IN.positionWS, _spec_ramp, sampler_spec_ramp, _spec_ramp_intensity);
                    specc = lerp(float3(1,1,1),specc,_is_spec_ramp_on);
                    color = a < 1 ? color * specc: color;
                    color += F * albedo;
                    float3 color_lut = ApplyLUT(color,32,_lut,sampler_lut);
                    half luminance = dot(color, half3(0.299, 0.587, 0.114));
                    half darkMask = 1.0 - smoothstep(0.0, 0.5, luminance - 0.3);
                    color_lut = lerp(color,color_lut,darkMask);
                    color = lerp(color,color_lut,_apply_lut);
           
                    return half4(color, a);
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
            ZWrite On
            HLSLPROGRAM
                #pragma vertex vertoutline
                #pragma fragment fragoutline               
                Varyings vertoutline(Attributes IN)
                {
                    Varyings OUT;
                    float4 posCS = TransformObjectToHClip(IN.positionOS.xyz);
                    float3 normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    float3 normalCS = mul((float3x3)UNITY_MATRIX_VP, normalWS);
                    float2 offset = normalCS.xy * 0.003 * posCS.w;
                    posCS.xy += offset;
                    OUT.positionCS = posCS;
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 fragoutline(Varyings IN) : SV_Target
                {
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb; 
                    half3 hsv = RGBToHSV(albedo);
                    hsv.z *= 0.2;
                    half3 darkenedAlbedo = HSVToRGB(hsv);
                    return float4(darkenedAlbedo, 1.0);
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
