# Terrain studies

Each numbered file in [lib](lib) is a complete GLSL ES 3.00 fragment shader. The gallery groups the collection into [studies 01–10](../README.md#series-i), [11–20](../README.md#series-ii), [21–30](../README.md#series-iii--four-seasons), and [31–33](../README.md#series-iv--salt-marsh-topology-fixtures).

Draw a full-screen triangle in WebGL2 and set `uResolution` to the drawing-buffer size. Start with the remaining uniforms at zero. The shader supplies its reference camera and lighting.

| Uniform | Use |
| --- | --- |
| `uView` | Select the built-in hero (0), close (1), or reverse (2) camera. |
| `uEye`, `uTarget` | Set distinct positions for a custom camera. World coordinates use metres with +Y up. |
| `uSlide` | Translate the camera sideways in metres. |
| `uLight` | Select the default sun (0) or alternate illumination (1 or 2). |
| `uDebug` | Use 0 for the final image. Modes 1 and 2 expose study-specific diagnostics. |
| `uReference` | Enable finer traversal when checking intersections. |

Some water studies expose additional controls. For example, [tidal marsh](lib/08_tidal_marsh.glsl) and the connected salt-marsh topology fixtures ([creek fork](lib/31_marsh_creek_fork.glsl), [blocked levee](lib/32_marsh_blocked_levee.glsl), and [submerged bank](lib/33_marsh_submerged_bank.glsl)) accept both `uTide` (in `[-1, 1]`, with `0` at the `+0.18` m test tide) and `uTime`. Studies 31–33 share an exact C² analytic cross-section contract on `[-16, +16]²` m with zero-gradient boundary sockets (`inlet`, `outlet`, `mudbank`, `levee`, `open-water`) and interior-windowed breakup noise; `uDebug == 1` renders neutral grayscale geometry relief and `uDebug == 2` overlays tile rails, boundary-blend zones, socket flow markers, and dry-vs-submerged clearance bands.

Birch peat upland supports `uWindStrength` (0–1), `uTime` (seconds), and `uWindHeading` (world XZ direction). A gust front travels 48 metres in five seconds, sampled at each tree root. The trunk and main fork keep their original geometry. Outer branches, foliage intersections and the shadows cast by those crowns follow the gust.
