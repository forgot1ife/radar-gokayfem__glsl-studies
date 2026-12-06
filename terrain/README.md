# Terrain studies

Each numbered file in [lib](lib) is a complete GLSL ES 3.00 fragment shader. See the [terrain gallery](../README.md#procedural-terrain-studies) for previews.

Draw a full-screen triangle in WebGL2 and set `uResolution` to the drawing-buffer size. Start with the remaining uniforms at zero. The shader supplies its reference camera and lighting.

| Uniform | Use |
| --- | --- |
| `uView` | Select the built-in hero (0), close (1), or reverse (2) camera. |
| `uEye`, `uTarget` | Set distinct positions for a custom camera. World coordinates use metres with +Y up. |
| `uSlide` | Translate the camera sideways in metres. |
| `uLight` | Select the default sun (0) or alternate illumination (1 or 2). |
| `uDebug` | Use 0 for the final image. Modes 1 and 2 expose study-specific diagnostics. |
| `uReference` | Enable finer traversal when checking intersections. |

Some water studies expose additional controls. For example, [tidal marsh](lib/08_tidal_marsh.glsl) and the connected salt-marsh topology fixtures ([creek fork](lib/35_marsh_creek_fork.glsl), [blocked levee](lib/36_marsh_blocked_levee.glsl), and [submerged bank](lib/37_marsh_submerged_bank.glsl)) accept both `uTide` (in `[-1, 1]`, with `0` at the `+0.18` m test tide) and `uTime`. Studies 31–33 share an exact C² analytic cross-section contract on `[-16, +16]²` m with zero-gradient boundary sockets (`inlet`, `outlet`, `mudbank`, `levee`, `open-water`) and interior-windowed breakup noise; `uDebug == 1` renders neutral grayscale geometry relief and `uDebug == 2` overlays tile rails, boundary-blend zones, socket flow markers, and dry-vs-submerged clearance bands.

Birch peat upland supports `uWindStrength` (0–1), `uTime` (seconds), and `uWindHeading` (world XZ direction). A gust front travels 48 metres in five seconds, sampled at each tree root. The trunk and main fork keep their original geometry. Outer branches, foliage intersections and the shadows cast by those crowns follow the gust.

[Tidal breach cutaway & sluice weir](lib/31_tidal_breach_cutaway.glsl) follows the standalone cutaway uniform contract: `uResolution`, `uTime` (3.0 s seamless loop; hero sampled at `t = 1.2`), `uOpen` (`0.0` = active tidal breach cutaway with open sluice, bore wave, meniscus waterline, phreatic saturation curve, scoured plunge pool, sediment plume, and foreset sandbar; `1.0` = closed-gate zero-state fixture matching exact `inletBed(p)` unmodified with static headwater and dry downstream channel), `uLightMode` (`0` = Hero, `1` = Neutral Grayscale strict `R == G == B`, `2` = Grazing, `3` = Backlit), `uCamMode` (`0` = Hero 3/4 cutaway, `1` = ~2.5x Macro close-up), plus optional `uTide` and `uDebug`.

### Reference studies 32–33

Both studies render standalone when only `uResolution` is set (all other uniforms default to `0`), support `uWindStrength`, `uWindHeading`, `uTime`, `uLightMode == 1` (aliases `uLight == 3`, strict `R == G == B` neutral grayscale), and `uCamMode == 1` (macro close-up when `uView == 0`).

- **[Backlit tree stand](lib/32_backlit_tree_stand.glsl)**: Sparse stand of three wind-sculpted upland trees with visible sky gaps and low golden backlight. `uView`: `0` hero (gentle uphill orbit when `uTime > 0`), `1` close-up, `2` reverse uphill look-back, `3` wind-only static hero. `uLight`: `0` low golden backlight, `1` high daylight, `2` grazing side light, `3` neutral grayscale (`R == G == B`). `uDebug`: `0` beauty, `1` reference silhouette/coverage + sky-gap mask, `2` world normals, `3` tree instance/part IDs, `4` neutral grayscale (`R == G == B`).
- **[Wet slate reed bank](lib/33_wet_slate_reed_bank.glsl)**: Wet dark cleaved slate bank beside reflective water showing a bright sky break with wind-swaying reeds crossing the reflection. `uView` presets: `0` static hero, `1` strafe, `2` wind-only, `3` disocclusion sweep, `4` cut. `uDebug`: `0` raw beauty, `1` world normals, `2` linear depth + reflection virtual hit depth, `3` feature IDs (sky / slate / water-sky reflection / water-geom reflection / reed), `4` foliage rest-vs-deformed correspondence offset, `5` neutral grayscale (`R == G == B`).

Snow ridge crossing a patch boundary ([`34_snow_ridge_patch_boundary.glsl`](lib/34_snow_ridge_patch_boundary.glsl)) also honors the standalone study uniforms `uTime` (3.0 s seamless traveling grazing light loop; hero sampled at `1.2`), `uOpen` (`0.0` pristine ridge; `> 0.5` overlays the `z = 0` patch boundary, 2:1 edge-stitching mesh wireframe, and elevation contours), `uLightMode` (`0` Hero, `1` Neutral Grayscale, `2` Grazing, `3` Backlit), and `uCamMode` (`0` Hero, `1` Macro close-up along the ridge/boundary seam).
