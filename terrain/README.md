# Terrain studies

Each numbered file in [lib](lib) is a complete GLSL ES 3.00 fragment shader. The gallery groups the collection into [studies 01–10](../README.md#series-i), [11–20](../README.md#series-ii), [21–30](../README.md#series-iii--four-seasons), and [31](../README.md#cutaway-studies).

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

[Tidal breach cutaway & sluice weir](lib/31_tidal_breach_cutaway.glsl) follows the standalone cutaway uniform contract: `uResolution`, `uTime` (3.0 s seamless loop; hero sampled at `t = 1.2`), `uOpen` (`0.0` = active tidal breach cutaway with open sluice, bore wave, meniscus waterline, phreatic saturation curve, scoured plunge pool, sediment plume, and foreset sandbar; `1.0` = closed-gate zero-state fixture matching exact `inletBed(p)` unmodified with static headwater and dry downstream channel), `uLightMode` (`0` = Hero, `1` = Neutral Grayscale strict `R == G == B`, `2` = Grazing, `3` = Backlit), `uCamMode` (`0` = Hero 3/4 cutaway, `1` = ~2.5x Macro close-up), plus optional `uTide` and `uDebug`.
