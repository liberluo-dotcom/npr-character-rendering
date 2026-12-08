Shader "Custom/face"
{
    Properties
    {
        _BaseColor ("Color", Color) = (1,1,1,1)
        [Toggle]_has_trans ("is obj has trans" , int) = 0

        [NoScaleOffset]_albedo ("Main texture", 2D) = "white" {}
        [NoScaleOffset]_sdf ("sdf",2D) = ""
        [NoScaleOffset]_face_mask ("face mask",2D) =""
        [NoScaleOffset]_spec_mask ("spec mask",2D) =""
        
        [NoScaleOffset]_ramp("ramp",2D) = ""{}
        _ramp_intensity("_ramp_intensity",Range(0,1)) = 0.1

        [Toggle]_is_sss_on("is_sss_on", int) = 0
        _sss_color("sss color",color) = (1,1,1,1)
        _sss_size("sss size",float) = 1

        [Toggle]_apply_lut("apply LUT",int) = 0
        [NoScaleOffset]_lut("LUT",2D) = ""{}
        
        [NoScaleOffset]_mouse_hl("mouse highlight",2D) = "black"{}

        _shadow_smoothness("shadow smoothness",Range(0,1)) = 0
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
            float4 _BaseColor,
                _sss_color;
            int  _is_sss_on,
                _apply_lut;
            float _ramp_intensity, 
                _sss_size,
                _shadow_smoothness;
            int _has_trans;
            float3 _face_front,_face_right;
            float _intensity;
            CBUFFER_END

            TEXTURECUBE(_GlobalEnvCube);
            SAMPLER(sampler_GlobalEnvCube);

            TEXTURE2D(_albedo);
            SAMPLER(sampler_albedo);

            TEXTURE2D(_ramp);
            SAMPLER(sampler_ramp);

            TEXTURE2D(_lut);
            SAMPLER(sampler_lut);
            
            TEXTURE2D(_sdf);
            SAMPLER(sampler_sdf);
            
            TEXTURE2D(_face_mask);
            SAMPLER(sampler_face_mask);
            
            TEXTURE2D(_spec_mask);
            SAMPLER(sampler_spec_mask);
            
            TEXTURE2D(_mouse_hl);
            SAMPLER(sampler_mouse_hl);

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
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb * _BaseColor.rgb * _intensity;
                    float a = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).a;
                    a = lerp(1 , a , _has_trans);
                    half4 face_mask = SAMPLE_TEXTURE2D(_face_mask, sampler_face_mask, IN.uv).rgba;
                    half4 sdf = SAMPLE_TEXTURE2D(_sdf, sampler_sdf, IN.uv).rgba;
                    half4 r_sdf = SAMPLE_TEXTURE2D(_sdf, sampler_sdf, float2(1 - IN.uv.x,IN.uv.y)).rgba;
                    
                    //normal--------------------------------------------------------------------------
                    float3 normalWS = normalize(IN.normalWS);
                    
                    //view----------------------------------------------------------------------------
                    float3 viewDirWS = GetWorldSpaceViewDir(IN.positionWS);
                    float3 viewDir = normalize(viewDirWS);                    
                    float NdotV = max(dot(normalWS, viewDir), 0.0);

                    //sss------------------------------------------------------------
                    float sss_NoV = NdotV * 0.85 + 0.15;
                    float sss_area = saturate(_sss_size * (1.0 - sss_NoV));
                    float3 sssColorEffect = lerp(float3(1.0, 1.0, 1.0), _sss_color, sss_area);
                    float3 albedo_sssRefine = albedo.rgb * sssColorEffect;
                    albedo_sssRefine = lerp( albedo.rgb , albedo_sssRefine , face_mask.r);
                    albedo = lerp(albedo,albedo_sssRefine,_is_sss_on);
                    
                    float3 F = FresnelTerm(0.04, NdotV);
                    float3 ambientDiffuse = (1 - F) * albedo * 0.8;
                    float3 color = ambientDiffuse;
                    float t = (sdf.r + sdf.g )/2;
                    float r_t = (r_sdf.r + r_sdf.g )/2;
                    float sdf_shadow =face_mask.g +lightsdf(_face_front, _face_right, t, r_t, IN.positionWS, _shadow_smoothness);
                    float3 ramp = SAMPLE_TEXTURE2D(_ramp, sampler_ramp, float2(1 - sdf_shadow,0.5));
                    
                    color += F * albedo + ramp * albedo * _ramp_intensity;
                    float3 color_lut = ApplyLUT(color,32,_lut,sampler_lut);
                    half luminance = dot(color, half3(0.299, 0.587, 0.114));
                    half darkMask = 1.0 - smoothstep(0.0, 0.5, luminance - 0.3);
                    color_lut = lerp(color,color_lut, darkMask );
                    color = lerp(color,color_lut,_apply_lut);                 
                    half hl =1.5 * SAMPLE_TEXTURE2D(_mouse_hl, sampler_mouse_hl, IN.uv).r;
                    return half4(color + hl , a);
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
                    half spec = SAMPLE_TEXTURE2D_LOD(_spec_mask, sampler_spec_mask, IN.uv, 0).r;
                    float4 posCS = TransformObjectToHClip(IN.positionOS.xyz);
                    float3 normalWS = TransformObjectToWorldNormal(IN.normalOS);
                    float3 normalCS = mul((float3x3)UNITY_MATRIX_VP, normalWS);
                    float2 offset = normalCS.xy * 0.002 * posCS.w * spec;
                    posCS.xy += offset;
                    OUT.positionCS = posCS;
                    OUT.uv = IN.uv;
                    return OUT;
                }

                half4 fragoutline(Varyings IN) : SV_Target
                {   
                    half3 albedo = SAMPLE_TEXTURE2D(_albedo, sampler_albedo, IN.uv).rgb; 
                    half3 hsv = RGBToHSV(albedo);
                    hsv.z *= 0.5;
                    half3 darkenedAlbedo = HSVToRGB(hsv);
                    return float4(darkenedAlbedo, 1.0);
                }
            ENDHLSL
        }
        //shadow_caster----------------------------------------------------------------------
        UsePass "Custom/d_n_rmo_aurora/SHADOWCASTER"
    }
}
