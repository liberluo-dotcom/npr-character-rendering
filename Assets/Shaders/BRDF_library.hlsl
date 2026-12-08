

float DistributionGGX(float3 NdotH, float roughness)
{
    float a = roughness * roughness;
    float a2 = a * a;
    float NdotH2 = NdotH * NdotH;
    float nom = a2;
    float denom = (NdotH2 * (a2 - 1.0) + 1.0);
    denom = PI * denom * denom;
    return nom / denom;
}

float GeometrySchlickGGX(float cosTheta, float k)
{
    float nom = cosTheta;
    float denom = cosTheta * (1.0 - k) + k;
    return nom / (denom + 1e-5f);
}

float GeometrySmith(float NdotV, float NdotL, float roughness)
{
    float r = (roughness + 1.0);
    float k = (r * r) / 8.0;
    float ggx2 = GeometrySchlickGGX(NdotV, k);
    float ggx1 = GeometrySchlickGGX(NdotL, k);
    return ggx1 * ggx2;
}

float3 FresnelTerm(float3 F0, float cosA)
{
    half t = pow(1 - cosA, 5.0);
    return F0 + (1 - F0) * t;
}

float3 DirectPBR(float nl, float nv, float nh, float hv, float3 albedo, float metalness, float roughness, float3 f0, float3 lightColor)
{
    float dTerm = DistributionGGX(nh, roughness);
    float gTerm = GeometrySmith(nl, nv, roughness);
    float3 fTerm = FresnelTerm(f0, hv);
    float3 specular = dTerm * gTerm * fTerm / (4.0 * max(nv * nl, 0.001));
    float3 kS = fTerm;
    float3 kD = (1.0 - kS);
    kD *= 1.0 - metalness;
    float3 diffuse = kD * albedo ; // *INV_PI;
    float3 result = (diffuse + specular) * nl * lightColor;
    return (result);
}


half3 Lighting(half3 lightColor, half3 lightDir, half3 normal, half3 viewDir, half3 albedo, float metalness, float roughness)
{
    float3 h = normalize(viewDir + lightDir);
    float nl = max(dot(normal, lightDir), 0.0);
    float hv = max(dot(h, viewDir), 0.0);
    float nv = max(dot(normal, viewDir), 0.0);
    float nh = max(dot(normal, h), 0.0);
    float3 f0 = lerp(0.04, albedo.rgb, metalness);
    float3 directLighting = DirectPBR(nl, nv, nh, hv, albedo, metalness, roughness, f0, lightColor);
    return directLighting;
}

half3 Light_direct(half3 normal, half3 viewDir, half3 albedo, float metalness, float Roughness, float3 positionWS)
{
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(positionWS));
    half3 color = Lighting(mainLight.color * mainLight.shadowAttenuation, mainLight.direction, normal, viewDir, albedo, metalness, Roughness);
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS, float4(1,1,1,1));
                    color += Lighting(light.color * light.distanceAttenuation * light.shadowAttenuation, light.direction, normal, viewDir, albedo, metalness, Roughness);
                }
#endif
    return color;
}

half3 RAMPLighting(half3 lightColor, half3 lightDir, half3 normal, half3 viewDir, half3 albedo, float metalness, float roughness, Texture2D tex, sampler sampler_tex, float rampIntensity)
{
    float3 h = normalize(viewDir + lightDir);
    float nl = max(dot(normal, lightDir), 0.0);
    float hv = max(dot(h, viewDir), 0.0);
    float nv = max(dot(normal, viewDir), 0.0);
    float nh = max(dot(normal, h), 0.0);
    float3 f0 = lerp(0.04, albedo.rgb, metalness);
    float3 ramp = SAMPLE_TEXTURE2D(tex, sampler_tex, float2(nl,nl));
    float dTerm = DistributionGGX(nh, roughness);
    float gTerm = GeometrySmith(nl, nv, roughness);
    float3 fTerm = FresnelTerm(f0, hv);
    float3 specular = dTerm * gTerm * fTerm * nl / (4.0 * max(nv * nl, 0.001));
    float3 kS = fTerm;
    float3 kD = (1.0 - kS) * (1.0 - metalness);
    float3 diffuse = kD * albedo;; 
    diffuse = lerp(diffuse * nl, diffuse * ramp, rampIntensity);
    return (diffuse + specular) * lightColor;
}

half3 RAMPLight_direct(half3 normal, half3 viewDir, half3 albedo, float metalness, float Roughness, float3 positionWS, Texture2D tex, sampler sampler_tex, float rampIntensity)
{
    Roughness = Roughness < 0.1 ? 0.1 : Roughness;
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(positionWS));
    half3 color = RAMPLighting(mainLight.color * mainLight.shadowAttenuation, mainLight.direction, normal, viewDir, albedo, metalness, Roughness, tex, sampler_tex, rampIntensity);
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS, float4(1,1,1,1));
                    color += RAMPLighting(light.color * light.distanceAttenuation * light.shadowAttenuation, light.direction, normal, viewDir, albedo, metalness, Roughness, tex, sampler_tex, rampIntensity);
                }
#endif
    return color;
}

half3 SPECRAMPLighting(half3 lightColor, half3 lightDir, half3 normal, half3 viewDir, half3 albedo, float metalness, float roughness, Texture2D tex, sampler sampler_tex, float rampIntensity)
{  
    float3 h = normalize(viewDir + lightDir);
    float nh = max(dot(normal, h), 0.0);
    nh = pow(nh,8);
    float3 ramp = SAMPLE_TEXTURE2D(tex, sampler_tex, float2(nh,nh));
    return (nh) * ramp.rgb * rampIntensity *lightColor;
}

half3 SPECRAMPLight_direct(half3 normal, half3 viewDir, half3 albedo, float metalness, float Roughness, float3 positionWS, Texture2D tex, sampler sampler_tex, float rampIntensity)
{
    Roughness = Roughness < 0.1 ? 0.1 : Roughness;
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(positionWS));
    half3 color = SPECRAMPLighting(mainLight.color * mainLight.shadowAttenuation, mainLight.direction, normal, viewDir, albedo, metalness, Roughness, tex, sampler_tex, rampIntensity);
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS, float4(1,1,1,1));
                    color += SPECRAMPLighting(light.color * light.distanceAttenuation * light.shadowAttenuation, light.direction, normal, viewDir, albedo, metalness, Roughness, tex, sampler_tex, rampIntensity);
                }
#endif
    return color;
}


half3 RGBToHSV(half3 c)
{
    half4 K = half4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    half4 p = lerp(half4(c.bg, K.wz), half4(c.gb, K.xy), step(c.b, c.g));
    half4 q = lerp(half4(p.xyw, c.r), half4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return half3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

half3 HSVToRGB(half3 c)
{
    half4 K = half4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    half3 p = abs(frac(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * lerp(K.xxx, saturate(p - K.xxx), c.y);
}

float3 ApplyLUT(float3 color, float lutSize, texture2D tex,sampler sampler_tex)
{
    color = saturate(color);
    float3 scale = (lutSize - 1.0) / lutSize;
    float3 offset = 0.5 / lutSize;
    float3 uvw = color * scale + offset;
    float blue = color.b * (lutSize - 1.0);
    float slice0 = floor(blue);
    float slice1 = min(slice0 + 1.0, lutSize - 1.0);
    float factor = blue - slice0;
    float2 uv0;
    float2 uv1;
    uv0.x = (slice0 + uvw.x) / lutSize;
    uv0.y = uvw.y;
    uv1.x = (slice1 + uvw.x) / lutSize;
    uv1.y = uvw.y;
    float3 color0 = SAMPLE_TEXTURE2D(tex, sampler_tex, uv0).rgb;
    float3 color1 = SAMPLE_TEXTURE2D(tex, sampler_tex, uv1).rgb;
    return lerp(color0, color1, factor);
}

float singlelightsdf(float3 color, float3 faceforward, float3 faceright, float3 lightdir, float sdf, float r_sdf, float ShadowSmoothness)
{
    if(distance(float3(0,0,0),color)<0.01)    return 1;
    float2 Front = normalize(TransformObjectToWorldDir(faceforward).xz);
    float2 right = normalize(TransformObjectToWorldDir(faceright).xz);
    float2 dirxz = normalize(lightdir.xz);  
    float ctrl = 1 - clamp(dot(Front, dirxz), 0.0, 1.0);
    float rightness = saturate(dot(dirxz, right));
    float ilm = lerp(r_sdf, sdf, rightness);
    float shadow = 1 - smoothstep(ctrl - ShadowSmoothness, ctrl + ShadowSmoothness, ilm);
    return shadow;
}

float lightsdf(float3 faceforward, float3 faceright, float sdf, float r_sdf, float3 positionWS, float ShadowSmoothness)
{
    half color = 0;
    Light mainlight = GetMainLight();
    color = singlelightsdf(mainlight.color , faceforward, faceright, mainlight.direction, sdf, r_sdf, ShadowSmoothness);
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS);
                    color = min(color,singlelightsdf(light.color * light.distanceAttenuation, faceforward, faceright, light.direction, sdf, r_sdf, ShadowSmoothness));
                }
#endif
    return color;
}

float2 GetMatcapUV(float3 normalWS)
{   
            float3 normalVS = TransformWorldToViewDir(normalize(normalWS),true);
            float2 uv = normalVS.xy * 0.5 + 0.5;
            return uv;
}

float3 addlighton(float3 positionWS)
{
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(positionWS));
    half3 color = mainLight.color * mainLight.shadowAttenuation;
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS, float4(1,1,1,1));
                    color += light.color * light.distanceAttenuation * light.shadowAttenuation;
                }
#endif
    return color;
}

half3 RAMPLightingkk(half2 uv,half3 lightColor, half3 lightDir,half3 tangent, half3 normal,half3 bitangent, half3 viewDir, half Roughness,Texture2D specColorTex, sampler sampler_specColor,Texture2D noiseTex, sampler sampler_noise)
{  
    float offset = SAMPLE_TEXTURE2D(noiseTex, sampler_noise, uv * 3).r;
    offset = offset * 2 ;
    bitangent = normalize(bitangent + offset);
    float3 h = normalize(viewDir + lightDir);
    float hdotb = dot(bitangent,h);
    float ndotl = max(0,dot(normal,lightDir));
    float ndotv = max(0,dot(viewDir,normal));
    float sinb = sqrt(max(1 - hdotb * hdotb,0.001));
    float specpower = lerp(256,512,Roughness);
    sinb = sinb * pow(sinb,specpower) * ndotl;
    float3 rampc = SAMPLE_TEXTURE2D(specColorTex, sampler_specColor, float2(sinb , 1));
    rampc = pow(rampc,4);
    return rampc * 2 *lightColor;
}

half3 RAMPLight_direct_kk(half2 uv,half3 tangent,half3 normal,half3 bitangent, half3 viewDir, float Roughness, float3 positionWS,Texture2D specColorTex, sampler sampler_specColor,Texture2D noiseTex, sampler sampler_noise)
{
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(positionWS));
    half3 color = RAMPLightingkk(uv,mainLight.color * mainLight.shadowAttenuation, mainLight.direction, tangent,normal,bitangent, viewDir, Roughness,specColorTex,sampler_specColor,noiseTex,sampler_noise);
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, positionWS, float4(1,1,1,1));
                    color += RAMPLightingkk(uv,light.color * light.distanceAttenuation * light.shadowAttenuation, light.direction, tangent,normal,bitangent, viewDir, Roughness,specColorTex,sampler_specColor,noiseTex,sampler_noise);
                }
#endif
    return color;
}

half3 shadow_offset(float3 pos)
{
    Light mainLight = GetMainLight(TransformWorldToShadowCoord(pos));
    half3 dir = mainLight.direction; 
#ifdef _ADDITIONAL_LIGHTS
                uint pixelLightCount = GetAdditionalLightsCount();
                for (uint lightIndex = 0; lightIndex < pixelLightCount; lightIndex++)
                {
                    Light light = GetAdditionalLight(lightIndex, pos, float4(1,1,1,1));
                    dir += light.direction;
                }
#endif
    return dir;
}