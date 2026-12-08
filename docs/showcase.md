# Showcase / capture guide

This repository does not ship the original character model or textures, so there are no in-engine character screenshots here. The README uses architecture diagrams instead of fabricated renders.

If you have the rights to use a character asset, use this checklist to add a real showcase.

## Recommended shots

| # | Shot | What it proves |
|---|---|---|
| 1 | Full-body front, neutral light | Overall silhouette, outline width, material readability |
| 2 | Hair close-up, rim light | Anisotropic highlight direction and mask control |
| 3 | Face close-up, light rotating | SDF shadow slides across the face, no hard shadow artifacts |
| 4 | Eye close-up | Matcap, cornea flattening, highlight offset |
| 5 | Same frame, body shader only vs full material | Contribution of each domain |
| 6 | Frame Debugger / RenderDoc capture | Pass order, draw calls, shader variants |

## Recording script (60–90 s)

1. 0–10 s: full-body turn, neutral background.
2. 10–25 s: hair close-up with light rotating.
3. 25–40 s: face close-up, key light from left to right.
4. 40–55 s: toggle outline / LUT / SSS on and off.
5. 55–75 s: show Frame Debugger or RenderDoc pass list.
6. 75–90 s: state limitations and next step.

## Rules

- Do not upload the original model/texture files; the model license forbids redistribution.
- Verify that screenshots/videos are permitted by the asset license before publishing.
- Label the engine version and whether the capture is from the editor or a build.
- Do not present architecture diagrams as engine screenshots.
