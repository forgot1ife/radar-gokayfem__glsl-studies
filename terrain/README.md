# Terrain studies

Each numbered file in [lib](lib) is a complete GLSL ES 3.00 fragment shader. The gallery groups the collection into [studies 01–10](../README.md#series-i), [11–20](../README.md#series-ii), [21–30](../README.md#series-iii--four-seasons), and [31–32](../README.md#series-iv--temporal-and-lod-reference-studies).

Draw a full-screen triangle in WebGL2 and set `uResolution` to the drawing-buffer size. Start with the remaining uniforms at zero. The shader supplies its reference camera and lighting.

| Uniform | Use |
| --- | --- |
| `uView` | Select the built-in hero (0), close (1), or reverse (2) camera. |
| `uEye`, `uTarget` | Set distinct positions for a custom camera. World coordinates use metres with +Y up. |
| `uSlide` | Translate the camera sideways in metres. |
| `uLight` | Select the default sun (0) or alternate illumination (1 or 2). |
| `uDebug` | Use 0 for the final image. Modes 1 and 2 expose study-specific diagnostics. |
| `uReference` | Enable finer traversal when checking intersections. |

Some water studies expose additional controls. For example, [tidal marsh](lib/08_tidal_marsh.glsl) accepts both `uTide` and `uTime`.

Birch peat upland supports `uWindStrength` (0–1), `uTime` (seconds), and `uWindHeading` (world XZ direction). A gust front travels 48 metres in five seconds, sampled at each tree root. The trunk and main fork keep their original geometry. Outer branches, foliage intersections and the shadows cast by those crowns follow the gust.

### Reference studies 31–32

Both studies render standalone when only `uResolution` is set (all other uniforms default to `0`), support `uWindStrength`, `uWindHeading`, `uTime`, `uLightMode == 1` (aliases `uLight == 3`, strict `R == G == B` neutral grayscale), and `uCamMode == 1` (macro close-up when `uView == 0`).

- **[Backlit tree stand](lib/31_backlit_tree_stand.glsl)**: Sparse stand of three wind-sculpted upland trees with visible sky gaps and low golden backlight. `uView`: `0` hero (gentle uphill orbit when `uTime > 0`), `1` close-up, `2` reverse uphill look-back, `3` wind-only static hero. `uLight`: `0` low golden backlight, `1` high daylight, `2` grazing side light, `3` neutral grayscale (`R == G == B`). `uDebug`: `0` beauty, `1` reference silhouette/coverage + sky-gap mask, `2` world normals, `3` tree instance/part IDs, `4` neutral grayscale (`R == G == B`).
- **[Wet slate reed bank](lib/32_wet_slate_reed_bank.glsl)**: Wet dark cleaved slate bank beside reflective water showing a bright sky break with wind-swaying reeds crossing the reflection. `uView` presets: `0` static hero, `1` strafe, `2` wind-only, `3` disocclusion sweep, `4` cut. `uDebug`: `0` raw beauty, `1` world normals, `2` linear depth + reflection virtual hit depth, `3` feature IDs (sky / slate / water-sky reflection / water-geom reflection / reed), `4` foliage rest-vs-deformed correspondence offset, `5` neutral grayscale (`R == G == B`).
