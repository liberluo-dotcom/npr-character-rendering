# URP NPR Character Rendering

![URP NPR Character Rendering](docs/images/hero.png)

> A URP 14 character shading study: one character, four material domains — body, hair, face and eyes — sharing a BRDF library but using different stylization models.

<p>
  <img alt="Unity" src="https://img.shields.io/badge/Unity-2022.3-111827?style=flat-square">
  <img alt="URP" src="https://img.shields.io/badge/URP-14.2-0d766e?style=flat-square">
  <img alt="HLSL" src="https://img.shields.io/badge/HLSL-ShaderLab-2563eb?style=flat-square">
  <img alt="License" src="https://img.shields.io/badge/code-MIT-d97706?style=flat-square">
</p>

## 这个仓库是什么

这是一个从个人 URP 角色渲染练习中整理出来的 **NPR Shader 集合**，不是包含完整角色资产的游戏工程。

原始工程使用了一套受授权限制的角色模型与贴图；由于模型 readme 明确禁止二次上传，本仓库只保留 **Shader、HLSL 库、辅助脚本和架构图**。因此：

- ✅ 可以阅读、复用、改造 Shader
- ✅ 可以按 [接入指南](#如何接入自己的项目) 接到你自己的 URP 角色上
- ❌ 不能“克隆即运行”——需要自备合法授权的模型、Ramp、SDF、LUT、Matcap 等贴图

> README 中的图是 **材质架构图**，不是伪造的引擎截图。原始角色的效果图/视频建议在获得模型授权后自行录制，并参考 [docs/showcase.md](docs/showcase.md) 补充。

## 一套角色，四种光照模型

![One character, four lighting models](docs/images/material_matrix.png)

| 材质域 | Shader | 核心模型 | 主要美术参数 |
|---|---|---|---|
| 身体 | `d_n_rmo_aurora.shader` | GGX 直接光 + Ramp 漫反射 + Cubemap IBL + Fresnel + SSS 近似 | RMO、Ramp、SSS 颜色/范围、LUT、环境强度 |
| 头发 | `hair.shader` | 切线偏移各向异性高光 + 噪声扰动 + 双层 Ramp + Mask | MSO、Mask、Ramp HL、Noise HL、描边宽度 |
| 脸 | `face.shader` | SDF 面部阴影 + 前/右基向量 + 平滑度 + 嘴角高光 | SDF、Face Mask、Spec Mask、Shadow Smoothness |
| 眼睛 | `eye.shader` | Matcap + 角膜法线 + 高光偏移 + 附加光 | Matcap、角膜法线、Highlight Offset |
| 眼影/面影 | `eyeshadow.shader` / `shadow_face.shader` | 遮罩叠加 / 面部阴影补片 | Mask、颜色、透明度 |

所有 Shader 共享：

- `BRDF_library.hlsl`：GGX、Smith、Schlick、Ramp、LUT、SDF、描边辅助
- 自定义 `ShadowCaster`，保证角色投影与本体一致
- 反向外扩描边（`Cull Front` + 裁剪空间偏移 × `w`）
- 32×32 LUT 暗部调色
- URP Forward + 主光/附加光 Shadow

## 技术拆解

### 1. 头发：切线偏移的各向异性高光

头发不是简单 Blinn-Phong。先用 normal map 重建 `hnormalWS`，再重算 `hbitangentWS` / `htangentWS`，用噪声扰动 bitangent，计算 `H·B`，通过 `sinb = sqrt(1 − (H·B)²)` 映射到高光 Ramp：

```hlsl
float offset = SAMPLE_TEXTURE2D(noiseTex, sampler_noise, uv * 3).r * 2;
bitangent = normalize(bitangent + offset);

float hdotb = dot(bitangent, h);
float sinb = sqrt(max(1 - hdotb * hdotb, 0.001));
sinb = sinb * pow(sinb, lerp(256, 512, Roughness)) * ndotl;
float3 rampc = SAMPLE_TEXTURE2D(specColorTex, sampler_specColor, float2(sinb, 1)).rgb;
```

关键点：法线贴图改变法线后，**必须重算切线/副切线**；否则各向异性方向会错，头发高光会“飘”。

### 2. 脸：SDF 阴影 + 前/右基向量

面部阴影不用传统 N·L，而是一张左右对称的 SDF：采样 `uv` 与 `1−uv.x` 的镜像版本，再根据光源在“脸前方向”和“脸右方向”上的投影，插值左右 SDF，最后用 `smoothstep` 控制软硬：

```hlsl
float2 Front = normalize(TransformObjectToWorldDir(faceforward).xz);
float2 right = normalize(TransformObjectToWorldDir(faceright).xz);
float2 dirxz = normalize(lightdir.xz);

float ctrl = 1 - clamp(dot(Front, dirxz), 0.0, 1.0);
float rightness = saturate(dot(dirxz, right));
float ilm = lerp(r_sdf, sdf, rightness);
float shadow = 1 - smoothstep(ctrl - smoothness, ctrl + smoothness, ilm);
```

工程里 `face_dir.cs` 目前把 `_face_front` 固定为 `Vector3.forward`、`_face_right` 固定为 `Vector3.right`。这在固定展示场景够用；进游戏应从骨骼/朝向动态计算，或烘焙到顶点属性。

### 3. 描边：裁剪空间偏移 × w + 遮罩

```hlsl
float4 posCS = TransformObjectToHClip(IN.positionOS.xyz);
float3 normalWS = TransformObjectToWorldNormal(IN.normalOS);
float3 normalCS = mul((float3x3)UNITY_MATRIX_VP, normalWS);

float2 offset = normalCS.xy * width * posCS.w;
posCS.xy += offset;
```

- `Cull Front`：只画背面，正面被角色挡住，形成外轮廓
- 乘 `posCS.w`：让描边在透视下保持近似屏幕空间宽度
- Mask 控制发丝/五官宽度，避免边缘过粗
- 描边色不是纯黑，而是 albedo 转 HSV 后压暗，保留一点固有色

### 4. 眼睛：Matcap + 角膜法线

眼睛用 Matcap 提供基础反射；角膜区域把法线插值到 `(0,0,1)`，避免高光破碎；并支持高光偏移与附加光。卡通角色里眼睛不追求物理正确，而追求“有神”。

### 5. LUT 与 SSS：风格化的最后一公里

- **LUT**：32×32 色带纹理，`ApplyLUT` 手动做三线性插值；只在暗部通过 `luminance` 掩码生效，避免亮部被压脏。
- **SSS**：用 `NdotV` 做边缘染色，是廉价的“透光感”近似，不是真正的次表面散射。

## 文件结构

```text
.
├─ Assets/
│  ├─ Shaders/
│  │  ├─ BRDF_library.hlsl
│  │  ├─ d_n_rmo_aurora.shader   # body
│  │  ├─ hair.shader
│  │  ├─ face.shader
│  │  ├─ eye.shader
│  │  ├─ eyeshadow.shader
│  │  └─ shadow_face.shader
│  └─ Scripts/
│     ├─ face_dir.cs             # 固定 face basis，需替换为动态
│     └─ RenderCubemapWizard.cs  # 环境 cubemap 捕获
├─ Packages/manifest.json        # URP 14.2.0-t1 / Unity 2022.3
├─ ProjectSettings/ProjectVersion.txt
├─ docs/images/                  # README 架构图
└─ README.md
```

## 如何接入自己的项目

1. 新建 Unity 2022.3 / 团结 1.9.1 项目，安装 **URP 14.2.0-t1**。
2. 把 `Assets/Shaders/` 复制到你的 URP 项目。
3. 为角色创建材质，选择对应 Shader：
   - 身体：`Custom/d_n_rmo_aurora`
   - 头发：`Custom/hair`
   - 脸：`Custom/face`
   - 眼睛：`Custom/eye`
4. 准备贴图：
   - 身体：Albedo、Normal、RMO（R=Metallic, G=Global Mask, B=Occlusion, A=Roughness）
   - 头发：Albedo、Normal、MSO、Mask、Ramp HL、Noise HL
   - 脸：Albedo、SDF、Face Mask、Spec Mask、Ramp、LUT
   - 眼睛：Albedo、Matcap、角膜法线
5. 设置环境：给身体材质的 `_GlobalEnvCube` 指定一张 Cubemap（或改成全局纹理）。
6. 把 `face_dir.cs` 挂到角色上，并把材质拖到 `mat` 字段；生产环境请替换为动态 face basis。
7. 确认 URP Asset 开启 Main Light Shadows / Additional Light Shadows，并使用 Forward Renderer。

> `face.shader` 里使用了 `UsePass "Custom/d_n_rmo_aurora/SHADOWCASTER"`，所以身体 Shader 必须一起导入。

## 已知限制

- **没有 GPU Skinning 相关代码**：这是材质/Shader 仓库，动画由你的角色资产负责。
- **透明排序**：头发/眼睛的透明 Pass 仍是基础排序，复杂镜头可能需要 per-object sort。
- **面部朝向**：`face_dir.cs` 是固定方向，不是从骨骼动态推导。
- **性能未量化**：没有 shader variant 数、draw call、Overdraw、移动端帧时间；下一步补。
- **未做 ShaderGUI**：参数直接暴露在 Inspector；下一步做材质校验与预设。
- **没有角色资产**：模型/贴图因授权原因不入库。

## Roadmap

- [ ] ShaderGUI + 材质参数校验
- [ ] keyword 化 toggle，验证 SRP Batcher
- [ ] 动态 face basis（从骨骼/朝向计算）
- [ ] 头发/眼睛透明排序方案
- [ ] 移动端变体与性能基准
- [ ] 录制 3 分钟效果视频 + 补充 `docs/showcase.md`

## 原始工程

- 引擎：团结引擎 1.9.1（Unity 2022.3.62t9 分支）
- 管线：URP 14.2.0-t1
- 角色：Aurora（模型/贴图不随仓库分发）
- 相关项目：`PBR_URP_NRP`（IBL 预计算）与本仓库同属一个角色渲染学习路线

## License

Shader、HLSL 与脚本使用 MIT License，见 [LICENSE](LICENSE)。  
原始角色模型、贴图、SDF、LUT、Matcap 等资产版权归原作者所有，**不包含在本仓库中**，也不得从本仓库再分发。
