# URP NPR Character Rendering

A URP 14 NPR character shading study. The images below are actual captures from the Unity Game view.

## 技术栈

- **引擎 / 管线**：团结引擎 1.9.1（Unity 2022.3.62t9）· URP 14.2.0-t1 · Forward Renderer
- **语言**：HLSL / ShaderLab
- **身体**：GGX 直接光 · Ramp 漫反射 · Cubemap IBL · Fresnel · SSS 近似 · 32×32 LUT 调色
- **头发**：切线偏移各向异性高光 · 噪声扰动副切线 · 双层 Ramp · Mask 控制描边宽度
- **面部**：SDF 面部阴影 · 前/右基向量投影 · 阴影平滑度 · 嘴角高光
- **眼睛**：Matcap · 角膜法线压平 · 高光偏移 · 附加光
- **通用**：自定义 ShadowCaster · 反向外扩描边（Cull Front）· 主光/附加光 Shadow

## 实机渲染

### 整体

![Overall](docs/images/showcase_overall.png)

### 上半身 / 材质与描边

![Upper body](docs/images/showcase_mid.png)

### 面部与头发细节

![Face and hair detail](docs/images/showcase_detail.png)

### 光照环绕（GIF）

![Light orbit](docs/images/npr_light_orbit.gif)

## 说明

- 截图来自 Unity Game 视图实机运行画面；局部/细节图为同一帧的裁切，用于检查材质与描边。
- 角色模型与贴图仅用于非商业作品展示，数据不包含在本仓库中；版权归原作者所有。
