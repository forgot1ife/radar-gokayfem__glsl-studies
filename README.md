# GLSL Studies

307 procedural graphics studies for GLSL ES 3.00 and WebGL2.

| Collection | Studies | Integration |
| --- | ---: | --- |
| [Sculpt](#sculpt-studies) | 28 | Function modules |
| [Materials](#material-studies) | 19 | Function modules |
| [Fur](#fur-studies) | 10 | Standalone fragment shaders |
| [Fibres](#fibre-rendering-and-relighting-studies) | 10 | Standalone fragment shaders |
| [Leaves](#leaf-studies) | 10 | Standalone fragment shaders |
| [Terrain](#procedural-terrain-studies) | 30 | Standalone fragment shaders |
| [Volumes](#volume-studies) | 40 | Participating media, transient transport and angular optics |
| [Interfaces](#interface-studies) | 10 | Scene modules with camera and caustic passes |
| [Mechanical parts](#mechanical-parts) | 11 | Standalone fragment shaders |
| [Construction, joinery and masonry](#construction-joinery-and-masonry) | 15 | Standalone fragment shaders |
| [Textiles](#textiles) | 15 | Standalone fragment shaders |
| [Wear, deposits and ageing](#wear-deposits-and-ageing) | 16 | Standalone fragment shaders |
| [Liquid behavior and water surfaces](#liquid-behavior-and-water-surfaces) | 15 | Standalone fragment shaders |
| [Snow and ice formations](#snow-and-ice-formations) | 11 | Standalone fragment shaders |
| [Plant structures](#plant-structures) | 15 | Standalone fragment shaders |
| [Animal surface structures](#animal-surface-structures) | 13 | Standalone fragment shaders |
| [Minerals and crystals](#minerals-and-crystals) | 14 | Standalone fragment shaders |
| [Paper, pigment, and print](#paper-pigment-and-print) | 11 | Standalone fragment shaders |
| [Optical components](#optical-components) | 11 | Standalone fragment shaders |
| [Local deformation](#local-deformation) | 3 | Standalone fragment shaders |

## Running a study

**Standalone shaders.** Draw a full-screen triangle with a WebGL2 vertex shader and use the selected file as the fragment shader. Set `uResolution` to the drawing buffer width and height in pixels. The mechanical, construction, textile, wear, liquid, ice, plant, animal, mineral, print, optics and deformation collections render a complete frame with this uniform alone. For studies with an optional `uTime`, supply elapsed seconds to animate the scene. In the new studies that declare `uOpen`, compare 0 and 1 to see the alternate state or view. See the shader header for study-specific controls. For a first render, choose a leaf or terrain with its default camera. Fibres need `uLightMask = 7` for all lights. Use the [fibre camera table](fibres/README.md#using-the-shaders), [fur controls](fur/FUR_REPORT.md), or [terrain guide](terrain/README.md) for collection-specific setup.

**Function modules.** Start with `#version 300 es` and high-precision float and int declarations. Append the collection’s `00_common.glsl`, then `00_fibre.glsl` for strand functions, then the numbered module. For sculpt 13 and 18, insert `12_facetnoise.glsl` before the selected module. Supply the fragment output and `main()`. For example, after appending sculpt’s common layer and `01_terrace.glsl`, this fragment entry point displays the terrace height field.

```glsl
uniform vec2 uResolution;
out vec4 fragColor;

void main() {
    vec2 uv = gl_FragCoord.xy / uResolution;
    Terrace surface = terrace(uv.y, uv, terraceSpec());
    fragColor = vec4(vec3(surface.h), 1.0);
}
```

The [curved engraving and enamel specimens](sculpt/TOOLS.md#cylinder-engraving-and-chipped-enamel) include a plate-to-cylinder comparison and coating cutaway. The [GLSL geometry check](common/checks/README.md) verifies dimensions, material IDs and wind transforms on the GPU.

## Compiler compatibility

Clay Strips exposes `ClayStripsSpec.length` by default. For glslang 16.6.0, define `CLAY_STRIPS_LENGTH_FIELD` as `stripLength` before assembling the module and use `s.stripLength` in that host.

## Adding a study

Keep existing IDs stable. Use `<collection>/lib/NN_name.glsl` and `previews/<collection>/NN_name.jpg` with the same stem. Add a gallery cell and update the counts above. Document dependencies or host controls in the shader header. Check that the gallery links open the matching shader and preview.

## Sculpt studies

<table>
  <tr>
    <td><a href="sculpt/lib/01_terrace.glsl"><img src="previews/sculpt/01_terrace.jpg" alt="Terraced terrain render" width="300"><br>Terraced terrain</a></td>
    <td><a href="sculpt/lib/02_polish.glsl"><img src="previews/sculpt/02_polish.jpg" alt="Polished terrazzo render" width="300"><br>Polished terrazzo</a></td>
    <td><a href="sculpt/lib/03_crater.glsl"><img src="previews/sculpt/03_crater.jpg" alt="Impact crater render" width="300"><br>Impact crater</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/04_mudcrack.glsl"><img src="previews/sculpt/04_mudcrack.jpg" alt="Mud cracks render" width="300"><br>Mud cracks</a></td>
    <td><a href="sculpt/lib/05_hammered.glsl"><img src="previews/sculpt/05_hammered.jpg" alt="Hammered copper render" width="300"><br>Hammered copper</a></td>
    <td><a href="sculpt/lib/06_scales.glsl"><img src="previews/sculpt/06_scales.jpg" alt="Overlapping scales render" width="300"><br>Overlapping scales</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/07_knurl.glsl"><img src="previews/sculpt/07_knurl.jpg" alt="Diamond knurling render" width="300"><br>Diamond knurling</a></td>
    <td><a href="sculpt/lib/08_panels.glsl"><img src="previews/sculpt/08_panels.jpg" alt="Panel seams render" width="300"><br>Panel seams</a></td>
    <td><a href="sculpt/lib/09_strata.glsl"><img src="previews/sculpt/09_strata.jpg" alt="Layered stone render" width="300"><br>Layered stone</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/10_weave.glsl"><img src="previews/sculpt/10_weave.jpg" alt="Woven denim render" width="300"><br>Woven denim</a></td>
    <td><a href="sculpt/lib/11_claystrips.glsl"><img src="previews/sculpt/11_claystrips.jpg" alt="Clay strips render" width="300"><br>Clay strips</a></td>
    <td><a href="sculpt/lib/12_facetnoise.glsl"><img src="previews/sculpt/12_facetnoise.jpg" alt="Faceted gold render" width="300"><br>Faceted gold</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/13_chiseledge.glsl"><img src="previews/sculpt/13_chiseledge.jpg" alt="Chiseled edges render" width="300"><br>Chiseled edges</a></td>
    <td><a href="sculpt/lib/14_trimfacet.glsl"><img src="previews/sculpt/14_trimfacet.jpg" alt="Trimmed facets render" width="300"><br>Trimmed facets</a></td>
    <td><a href="sculpt/lib/15_fracture.glsl"><img src="previews/sculpt/15_fracture.jpg" alt="Fracture render" width="300"><br>Fracture</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/16_damgroove.glsl"><img src="previews/sculpt/16_damgroove.jpg" alt="Engraved grooves render" width="300"><br>Engraved grooves</a></td>
    <td><a href="sculpt/lib/17_weldbead.glsl"><img src="previews/sculpt/17_weldbead.jpg" alt="Weld bead render" width="300"><br>Weld bead</a></td>
    <td><a href="sculpt/lib/18_peellayer.glsl"><img src="previews/sculpt/18_peellayer.jpg" alt="Peeling paint render" width="300"><br>Peeling paint</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/19_gyroidinfill.glsl"><img src="previews/sculpt/19_gyroidinfill.jpg" alt="Gyroid infill render" width="300"><br>Gyroid infill</a></td>
    <td><a href="sculpt/lib/20_wrinkle.glsl"><img src="previews/sculpt/20_wrinkle.jpg" alt="Gathered satin render" width="300"><br>Gathered satin</a></td>
    <td></td>
  </tr>
</table>

## Material studies

<table>
  <tr>
    <td><a href="materials/lib/01_feather.glsl"><img src="previews/materials/01_feather.jpg" alt="Jay feather render" width="300"><br>Jay feather</a></td>
    <td><a href="materials/lib/02_brocade.glsl"><img src="previews/materials/02_brocade.jpg" alt="Silk brocade render" width="300"><br>Silk brocade</a></td>
    <td><a href="materials/lib/04_jelly.glsl"><img src="previews/materials/04_jelly.jpg" alt="Gelatin mould render" width="300"><br>Gelatin mould</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/05_citrus.glsl"><img src="previews/materials/05_citrus.jpg" alt="Ruby grapefruit render" width="300"><br>Ruby grapefruit</a></td>
    <td><a href="materials/lib/06_thinfilm.glsl"><img src="previews/materials/06_thinfilm.jpg" alt="Soap film render" width="300"><br>Soap film</a></td>
    <td><a href="materials/lib/07_endgrain.glsl"><img src="previews/materials/07_endgrain.jpg" alt="Wood end grain render" width="300"><br>Wood end grain</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/08_ferrofluid.glsl"><img src="previews/materials/08_ferrofluid.jpg" alt="Ferrofluid render" width="300"><br>Ferrofluid</a></td>
    <td><a href="materials/lib/09_frost.glsl"><img src="previews/materials/09_frost.jpg" alt="Frost dendrite render" width="300"><br>Frost dendrite</a></td>
    <td><a href="materials/lib/10_opal.glsl"><img src="previews/materials/10_opal.jpg" alt="Opal render" width="300"><br>Opal</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/11_honeycomb.glsl"><img src="previews/materials/11_honeycomb.jpg" alt="Paper honeycomb render" width="300"><br>Paper honeycomb</a></td>
    <td><a href="materials/lib/12_kelp.glsl"><img src="previews/materials/12_kelp.jpg" alt="Kelp ribbon render" width="300"><br>Kelp ribbon</a></td>
    <td><a href="materials/lib/13_coral.glsl"><img src="previews/materials/13_coral.jpg" alt="Staghorn coral render" width="300"><br>Staghorn coral</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/14_wax.glsl"><img src="previews/materials/14_wax.jpg" alt="Candle wax render" width="300"><br>Candle wax</a></td>
    <td><a href="materials/lib/15_leather.glsl"><img src="previews/materials/15_leather.jpg" alt="Tooled leather render" width="300"><br>Tooled leather</a></td>
    <td><a href="materials/lib/16_rosette.glsl"><img src="previews/materials/16_rosette.jpg" alt="Succulent rosette render" width="300"><br>Succulent rosette</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/17_coiling.glsl"><img src="previews/materials/17_coiling.jpg" alt="Amber syrup coil render" width="300"><br>Amber syrup coil</a></td>
    <td><a href="materials/lib/18_dew.glsl"><img src="previews/materials/18_dew.jpg" alt="Dew on lotus render" width="300"><br>Dew on lotus</a></td>
    <td><a href="materials/lib/19_damascus.glsl"><img src="previews/materials/19_damascus.jpg" alt="Damascus steel render" width="300"><br>Damascus steel</a></td>
  </tr>
  <tr>
    <td><a href="materials/lib/20_gills.glsl"><img src="previews/materials/20_gills.jpg" alt="Mushroom gills render" width="300"><br>Mushroom gills</a></td>
    <td></td>
    <td></td>
  </tr>
</table>

## Local sculpt tools

[Using sculpt tools 21–28](sculpt/TOOLS.md)

<table>
  <tr>
    <td><a href="sculpt/lib/21_edge_finish.glsl"><img src="previews/sculpt/21_edge_finish.jpg" alt="Selected-edge chamfer and fillet render" width="300"><br>Selected-edge chamfer and fillet</a></td>
    <td><a href="sculpt/lib/22_local_scrape.glsl"><img src="previews/sculpt/22_local_scrape.jpg" alt="Local planar scrape render" width="300"><br>Local planar scrape</a></td>
    <td><a href="sculpt/lib/23_profile_engrave.glsl"><img src="previews/sculpt/23_profile_engrave.jpg" alt="Profiled engraving render" width="300"><br>Profiled engraving</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/24_outline_stamp.glsl"><img src="previews/sculpt/24_outline_stamp.jpg" alt="Outline emboss and deboss render" width="300"><br>Outline emboss and deboss</a></td>
    <td><a href="sculpt/lib/25_stepped_pocket.glsl"><img src="previews/sculpt/25_stepped_pocket.jpg" alt="Stepped pocket and rebate render" width="300"><br>Stepped pocket and rebate</a></td>
    <td><a href="sculpt/lib/26_fitted_inlay.glsl"><img src="previews/sculpt/26_fitted_inlay.jpg" alt="Fitted inlay render" width="300"><br>Fitted inlay</a></td>
  </tr>
  <tr>
    <td><a href="sculpt/lib/27_pinch_crease.glsl"><img src="previews/sculpt/27_pinch_crease.jpg" alt="Pinch and crease render" width="300"><br>Pinch and crease</a></td>
    <td><a href="sculpt/lib/28_scallop_gouge.glsl"><img src="previews/sculpt/28_scallop_gouge.jpg" alt="Directional scallop gouge render" width="300"><br>Directional scallop gouge</a></td>
    <td></td>
  </tr>
</table>

## Fur studies

10 procedural animal-fur studies grounded in anatomical coat research and primary fibre-scattering literature. See [fur/FUR_REPORT.md](fur/FUR_REPORT.md) for the source-and-technique matrix, comparative QA sheets, and known limitations.

<table>
  <tr>
    <td><a href="fur/lib/01_zebra_flank.glsl"><img src="previews/fur/01_zebra_flank.jpg" alt="Zebra flank render" width="300"><br>Zebra flank</a></td>
    <td><a href="fur/lib/02_rex_rabbit_flank.glsl"><img src="previews/fur/02_rex_rabbit_flank.jpg" alt="Rex rabbit flank render" width="300"><br>Rex rabbit flank</a></td>
    <td><a href="fur/lib/03_merino_sheep_fleece.glsl"><img src="previews/fur/03_merino_sheep_fleece.jpg" alt="Merino sheep fleece render" width="300"><br>Merino sheep fleece</a></td>
  </tr>
  <tr>
    <td><a href="fur/lib/04_red_fox_brush.glsl"><img src="previews/fur/04_red_fox_brush.jpg" alt="Red fox brush render" width="300"><br>Red fox brush</a></td>
    <td><a href="fur/lib/05_lion_mane.glsl"><img src="previews/fur/05_lion_mane.jpg" alt="Lion mane render" width="300"><br>Lion mane</a></td>
    <td><a href="fur/lib/06_musk_ox_skirt.glsl"><img src="previews/fur/06_musk_ox_skirt.jpg" alt="Musk ox skirt render" width="300"><br>Musk ox skirt</a></td>
  </tr>
  <tr>
    <td><a href="fur/lib/07_wild_boar_shoulder.glsl"><img src="previews/fur/07_wild_boar_shoulder.jpg" alt="Wild boar shoulder render" width="300"><br>Wild boar shoulder</a></td>
    <td><a href="fur/lib/08_sea_otter_coat.glsl"><img src="previews/fur/08_sea_otter_coat.jpg" alt="Sea otter coat render" width="300"><br>Sea otter coat</a></td>
    <td><a href="fur/lib/09_polar_bear_coat.glsl"><img src="previews/fur/09_polar_bear_coat.jpg" alt="Polar bear coat render" width="300"><br>Polar bear coat</a></td>
  </tr>
  <tr>
    <td><a href="fur/lib/10_porcupine_quills_fur.glsl"><img src="previews/fur/10_porcupine_quills_fur.jpg" alt="North American porcupine render" width="300"><br>North American porcupine</a></td>
    <td></td>
    <td></td>
  </tr>
</table>

## Fibre rendering and relighting studies

Ten fibre architectures with analytic fibre shading and matched-camera relighting presets, each one standalone GLSL ES 3.00 fragment shader. Uniforms, reference cameras, approximations, QA record and limitations are in [fibres/README.md](fibres/README.md). For matched-camera lighting comparisons, see [fibres/review/relighting_comparison.png](fibres/review/relighting_comparison.png).

<table>
  <tr>
    <td><a href="fibres/lib/01_milkweed_seed.glsl"><img src="previews/fibres/01_milkweed_seed.jpg" alt="Milkweed seed tuft render" width="300"><br>Milkweed seed tuft</a></td>
    <td><a href="fibres/lib/02_spider_web_dew.glsl"><img src="previews/fibres/02_spider_web_dew.jpg" alt="Dew on spider web render" width="300"><br>Dew on spider web</a></td>
    <td><a href="fibres/lib/03_silk_membrane.glsl"><img src="previews/fibres/03_silk_membrane.jpg" alt="Translucent silk membrane render" width="300"><br>Translucent silk membrane</a></td>
  </tr>
  <tr>
    <td><a href="fibres/lib/04_torn_paper_edge.glsl"><img src="previews/fibres/04_torn_paper_edge.jpg" alt="Torn paper edge render" width="300"><br>Torn paper edge</a></td>
    <td><a href="fibres/lib/05_glass_fibre_bundle.glsl"><img src="previews/fibres/05_glass_fibre_bundle.jpg" alt="Bent glass-fibre bundle render" width="300"><br>Bent glass-fibre bundle</a></td>
    <td><a href="fibres/lib/06_copper_wire_wool.glsl"><img src="previews/fibres/06_copper_wire_wool.jpg" alt="Copper wire wool render" width="300"><br>Copper wire wool</a></td>
  </tr>
  <tr>
    <td><a href="fibres/lib/07_carbon_fibre_tow.glsl"><img src="previews/fibres/07_carbon_fibre_tow.jpg" alt="Splayed carbon-fibre tow render" width="300"><br>Splayed carbon-fibre tow</a></td>
    <td><a href="fibres/lib/08_dry_grass_awns.glsl"><img src="previews/fibres/08_dry_grass_awns.jpg" alt="Dry grass awns render" width="300"><br>Dry grass awns</a></td>
    <td><a href="fibres/lib/09_hemp_rope_end.glsl"><img src="previews/fibres/09_hemp_rope_end.jpg" alt="Frayed hemp rope end render" width="300"><br>Frayed hemp rope end</a></td>
  </tr>
  <tr>
    <td><a href="fibres/lib/10_hyphal_mat.glsl"><img src="previews/fibres/10_hyphal_mat.jpg" alt="Hyphal mat render" width="300"><br>Hyphal mat</a></td>
    <td></td>
    <td></td>
  </tr>
</table>

## Shared wind deformation

The [wind functions](common/wind.glsl) provide a shared world-space velocity field, passive particle advection and anchored deformation in any object-space coordinate system. Supply an attachment, axis, flexible length and wind direction. Mesh vertices use the forward map. Procedural surfaces, volumes and material lookups can use the inverse map. [Integration examples and marching bounds](common/WIND.md)

## Leaf studies

Standalone fragment shaders; no texture or mesh inputs. Set `uResolution` to the drawing-buffer size. The default camera and light reproduce the hero; `uLightPreset` 1–3 selects backlight, raking light or underside lighting. Move `uCamPos` below the blade to see its underside.

Ginkgo supports a five-second wind loop. Set `uWindStrength` between 0 and 1 and pass seconds to `uTime`. For a fixed camera while changing strength, set `uCamFov` to 46 degrees. [Model and validation](leaves/GINKGO_WIND.md)

The grass blade accepts the same wind-strength and time controls. Its three-gust cycle lasts 15 seconds. For a patch, pass each blade’s planted world position to `uWindAnchorWorld`, assign a stable unsigned `uWindID`, and use one shared `uWindWaveVector` (downwind unit vector divided by gust wavelength). Set `uWindDirection` in blade-local coordinates when rotating instances. The basal sheath stays fixed. [Grass shader](leaves/lib/10_grass_blade.glsl) · [Wind field and units](common/WIND.md)

The fern uses the grass wind controls and 15-second cycle. The central stalk carries all leaflet attachments through the bend. Each leaflet adds a smaller flex that grows toward its free end. Leave `uWindStrength` at zero for the original still frond. [Fern shader](leaves/lib/07_fern_frond.glsl)

<table>
  <tr>
    <td><a href="leaves/lib/01_ginkgo.glsl"><img src="previews/leaves/01_ginkgo.jpg" alt="Ginkgo render" width="300"><br>Ginkgo</a></td>
    <td><a href="leaves/lib/02_japanese_maple.glsl"><img src="previews/leaves/02_japanese_maple.jpg" alt="Japanese maple render" width="300"><br>Japanese maple</a></td>
    <td><a href="leaves/lib/03_english_oak.glsl"><img src="previews/leaves/03_english_oak.jpg" alt="English oak render" width="300"><br>English oak</a></td>
  </tr>
  <tr>
    <td><a href="leaves/lib/04_monstera.glsl"><img src="previews/leaves/04_monstera.jpg" alt="Mature Monstera render" width="300"><br>Mature Monstera</a></td>
    <td><a href="leaves/lib/05_lotus.glsl"><img src="previews/leaves/05_lotus.jpg" alt="Lotus render" width="300"><br>Lotus</a></td>
    <td><a href="leaves/lib/06_southern_magnolia.glsl"><img src="previews/leaves/06_southern_magnolia.jpg" alt="Southern magnolia render" width="300"><br>Southern magnolia</a></td>
  </tr>
  <tr>
    <td><a href="leaves/lib/07_fern_frond.glsl"><img src="previews/leaves/07_fern_frond.jpg" alt="Fern frond render" width="300"><br>Fern frond</a></td>
    <td><a href="leaves/lib/08_olive.glsl"><img src="previews/leaves/08_olive.jpg" alt="Olive render" width="300"><br>Olive</a></td>
    <td><a href="leaves/lib/09_pine_fascicle.glsl"><img src="previews/leaves/09_pine_fascicle.jpg" alt="Pine needle fascicle render" width="300"><br>Pine needle fascicle</a></td>
  </tr>
  <tr>
    <td><a href="leaves/lib/10_grass_blade.glsl"><img src="previews/leaves/10_grass_blade.jpg" alt="Grass blade render" width="300"><br>Grass blade</a></td>
    <td></td>
    <td></td>
  </tr>
</table>

## Procedural terrain studies

Thirty standalone WebGL2 fragment shaders across three series. See the [terrain guide](terrain/README.md) for controls.

### Series I

<table>
  <tr>
    <td><a href="terrain/lib/01_glacial_trough.glsl"><img src="previews/terrain/01_glacial_trough.jpg" alt="Glaciated alpine trough" width="300"><br>Glaciated alpine valley</a></td>
    <td><a href="terrain/lib/02_dune_sea.glsl"><img src="previews/terrain/02_dune_sea.jpg" alt="Transverse dunes" width="300"><br>Wind-shaped dune sea</a></td>
    <td><a href="terrain/lib/03_bedded_canyon.glsl"><img src="previews/terrain/03_bedded_canyon.jpg" alt="Incised sandstone beds" width="300"><br>Layered sandstone canyon</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/04_clay_badlands.glsl"><img src="previews/terrain/04_clay_badlands.jpg" alt="Clay rills and divides" width="300"><br>Clay badlands</a></td>
    <td><a href="terrain/lib/05_basalt_headland.glsl"><img src="previews/terrain/05_basalt_headland.jpg" alt="Jointed basalt shore" width="300"><br>Volcanic basalt coast</a></td>
    <td><a href="terrain/lib/06_tower_karst.glsl"><img src="previews/terrain/06_tower_karst.jpg" alt="Isolated limestone towers" width="300"><br>Tropical tower karst</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/07_braided_outwash.glsl"><img src="previews/terrain/07_braided_outwash.jpg" alt="Shallow braided outwash channels" width="300"><br>Braided glacial outwash</a></td>
    <td><a href="terrain/lib/08_tidal_marsh.glsl"><img src="previews/terrain/08_tidal_marsh.jpg" alt="Tidal creek network" width="300"><br>Tidal salt marsh</a></td>
    <td><a href="terrain/lib/09_granite_tarn.glsl"><img src="previews/terrain/09_granite_tarn.jpg" alt="Granite slabs enclosing a tarn" width="300"><br>Deglaciated granite slab and tarn</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/10_polygon_tundra.glsl"><img src="previews/terrain/10_polygon_tundra.jpg" alt="Polygon rims and thaw ponds" width="300"><br>Periglacial tundra</a></td>
  </tr>
</table>

### Series II

<table>
  <tr>
    <td><a href="terrain/lib/11_impact_crater.glsl"><img src="previews/terrain/11_impact_crater.jpg" alt="Meteorite impact crater" width="300"><br>Meteorite impact crater</a></td>
    <td><a href="terrain/lib/12_folded_hogbacks.glsl"><img src="previews/terrain/12_folded_hogbacks.jpg" alt="Folded sedimentary hogbacks" width="300"><br>Folded sedimentary hogbacks</a></td>
    <td><a href="terrain/lib/13_scoria_breach.glsl"><img src="previews/terrain/13_scoria_breach.jpg" alt="Breached cinder cone and lava field" width="300"><br>Breached cinder cone and lava field</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/14_reef_pass.glsl"><img src="previews/terrain/14_reef_pass.jpg" alt="Tropical coral atoll" width="300"><br>Tropical coral atoll</a></td>
    <td><a href="terrain/lib/15_evaporite_salar.glsl"><img src="previews/terrain/15_evaporite_salar.jpg" alt="Evaporite salar" width="300"><br>Evaporite salar</a></td>
    <td><a href="terrain/lib/16_yardang_corridor.glsl"><img src="previews/terrain/16_yardang_corridor.jpg" alt="Wind-eroded yardangs" width="300"><br>Wind-eroded yardangs</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/17_sinter_steps.glsl"><img src="previews/terrain/17_sinter_steps.jpg" alt="Geothermal sinter terraces" width="300"><br>Geothermal sinter terraces</a></td>
    <td><a href="terrain/lib/18_sulfide_vents.glsl"><img src="previews/terrain/18_sulfide_vents.jpg" alt="Submarine hydrothermal vents" width="300"><br>Submarine hydrothermal vents</a></td>
    <td><a href="terrain/lib/19_rift_front.glsl"><img src="previews/terrain/19_rift_front.jpg" alt="Faulted rift escarpment" width="300"><br>Faulted rift escarpment</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/20_avalanche_runout.glsl"><img src="previews/terrain/20_avalanche_runout.jpg" alt="Rock-avalanche runout" width="300"><br>Rock-avalanche runout</a></td>
  </tr>
</table>

### Series III — Four seasons

<table>
  <tr>
    <td><a href="terrain/lib/21_chalk_coombes.glsl"><img src="previews/terrain/21_chalk_coombes.jpg" alt="Spring chalk downs" width="300"><br>Spring chalk downs</a></td>
    <td><a href="terrain/lib/22_prairie_potholes.glsl"><img src="previews/terrain/22_prairie_potholes.jpg" alt="Spring prairie potholes" width="300"><br>Spring prairie potholes</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/23_redwood_ravine.glsl"><img src="previews/terrain/23_redwood_ravine.jpg" alt="Summer coastal redwood ravine" width="300"><br>Summer coastal redwood ravine</a></td>
    <td><a href="terrain/lib/24_tepui_cloud_forest.glsl"><img src="previews/terrain/24_tepui_cloud_forest.jpg" alt="Summer tepui cloud forest" width="300"><br>Summer tepui cloud forest</a></td>
    <td><a href="terrain/lib/25_lateritic_savanna.glsl"><img src="previews/terrain/25_lateritic_savanna.jpg" alt="Summer lateritic savanna" width="300"><br>Summer lateritic savanna</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/26_autumn_drumlins.glsl"><img src="previews/terrain/26_autumn_drumlins.jpg" alt="Autumn drumlin country" width="300"><br>Autumn drumlin country</a></td>
    <td><a href="terrain/lib/27_birch_peat_upland.glsl"><img src="previews/terrain/27_birch_peat_upland.jpg" alt="Autumn birch and peat upland" width="300"><br>Autumn birch and peat upland</a></td>
  </tr>
  <tr>
    <td><a href="terrain/lib/28_corniced_ridge.glsl"><img src="previews/terrain/28_corniced_ridge.jpg" alt="Winter corniced ridge" width="300"><br>Winter corniced ridge</a></td>
    <td><a href="terrain/lib/29_spruce_ice_lake.glsl"><img src="previews/terrain/29_spruce_ice_lake.jpg" alt="Winter spruce basin and frozen lake" width="300"><br>Winter spruce basin and frozen lake</a></td>
    <td><a href="terrain/lib/30_pressure_ice.glsl"><img src="previews/terrain/30_pressure_ice.jpg" alt="Winter sea-ice pressure ridge" width="300"><br>Winter sea-ice pressure ridge</a></td>
  </tr>
</table>

## Volume studies

[Running the collection, research and validation](volumes/README.md)

<table>
  <tr>
    <td><a href="volumes/lib/01_backlit_cumulus.glsl"><img src="previews/volumes/01_backlit_cumulus.jpg" alt="Backlit cumulus render" width="300"><br>Backlit cumulus</a></td>
    <td><a href="volumes/lib/02_self_shadowed_plume.glsl"><img src="previews/volumes/02_self_shadowed_plume.jpg" alt="Self shadowed plume render" width="300"><br>Self shadowed plume</a></td>
    <td><a href="volumes/lib/03_moving_oculus.glsl"><img src="previews/volumes/03_moving_oculus.jpg" alt="Moving oculus render" width="300"><br>Moving oculus</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/04_valley_inversion.glsl"><img src="previews/volumes/04_valley_inversion.jpg" alt="Valley inversion render" width="300"><br>Valley inversion</a></td>
    <td><a href="volumes/lib/05_vortex_ring.glsl"><img src="previews/volumes/05_vortex_ring.jpg" alt="Vortex ring render" width="300"><br>Vortex ring</a></td>
    <td><a href="volumes/lib/06_slatted_window.glsl"><img src="previews/volumes/06_slatted_window.jpg" alt="Slatted window render" width="300"><br>Slatted window</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/07_sweeping_searchlight.glsl"><img src="previews/volumes/07_sweeping_searchlight.jpg" alt="Sweeping searchlight render" width="300"><br>Sweeping searchlight</a></td>
    <td><a href="volumes/lib/08_dust_devil.glsl"><img src="previews/volumes/08_dust_devil.jpg" alt="Dust devil render" width="300"><br>Dust devil</a></td>
    <td><a href="volumes/lib/09_underwater_shimmer.glsl"><img src="previews/volumes/09_underwater_shimmer.jpg" alt="Underwater shimmer render" width="300"><br>Underwater shimmer</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/10_eclipse_shadow.glsl"><img src="previews/volumes/10_eclipse_shadow.jpg" alt="Eclipse shadow render" width="300"><br>Eclipse shadow</a></td>
    <td><a href="volumes/lib/11_crossed_aerosol_beams.glsl"><img src="previews/volumes/11_crossed_aerosol_beams.jpg" alt="Crossed aerosol beams render" width="300"><br>Crossed aerosol beams</a></td>
    <td><a href="volumes/lib/12_chromatic_extinction_cells.glsl"><img src="previews/volumes/12_chromatic_extinction_cells.jpg" alt="Chromatic extinction cells render" width="300"><br>Chromatic extinction cells</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/13_auroral_curtain.glsl"><img src="previews/volumes/13_auroral_curtain.jpg" alt="Auroral curtain render" width="300"><br>Auroral curtain</a></td>
    <td><a href="volumes/lib/14_soot_flame.glsl"><img src="previews/volumes/14_soot_flame.jpg" alt="Soot flame render" width="300"><br>Soot flame</a></td>
    <td><a href="volumes/lib/15_twilight_limb.glsl"><img src="previews/volumes/15_twilight_limb.jpg" alt="Twilight limb render" width="300"><br>Twilight limb</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/16_laser_sheet_billows.glsl"><img src="previews/volumes/16_laser_sheet_billows.jpg" alt="Laser sheet billows render" width="300"><br>Laser sheet billows</a></td>
    <td><a href="volumes/lib/17_embedded_lantern.glsl"><img src="previews/volumes/17_embedded_lantern.jpg" alt="Embedded lantern render" width="300"><br>Embedded lantern</a></td>
    <td><a href="volumes/lib/18_mist_against_backdrop.glsl"><img src="previews/volumes/18_mist_against_backdrop.jpg" alt="Mist against backdrop render" width="300"><br>Mist against backdrop</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/19_shock_cells.glsl"><img src="previews/volumes/19_shock_cells.jpg" alt="Shock cells render" width="300"><br>Shock cells</a></td>
    <td><a href="volumes/lib/20_second_scatter_cloud.glsl"><img src="previews/volumes/20_second_scatter_cloud.jpg" alt="Second scatter cloud render" width="300"><br>Second scatter cloud</a></td>
    <td><a href="volumes/lib/21_dust_sheet_echo.glsl"><img src="previews/volumes/21_dust_sheet_echo.jpg" alt="Dust sheet echo render" width="300"><br>Dust sheet echo</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/22_two_deck_lidar.glsl"><img src="previews/volumes/22_two_deck_lidar.jpg" alt="Two deck lidar render" width="300"><br>Two deck lidar</a></td>
    <td><a href="volumes/lib/23_range_gated_fog.glsl"><img src="previews/volumes/23_range_gated_fog.jpg" alt="Range gated fog render" width="300"><br>Range gated fog</a></td>
    <td><a href="volumes/lib/24_pulsating_dust_cavity.glsl"><img src="previews/volumes/24_pulsating_dust_cavity.jpg" alt="Pulsating dust cavity render" width="300"><br>Pulsating dust cavity</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/25_fluorescent_dye.glsl"><img src="previews/volumes/25_fluorescent_dye.jpg" alt="Fluorescent dye render" width="300"><br>Fluorescent dye</a></td>
    <td><a href="volumes/lib/26_bioluminescent_wake.glsl"><img src="previews/volumes/26_bioluminescent_wake.jpg" alt="Bioluminescent wake render" width="300"><br>Bioluminescent wake</a></td>
    <td><a href="volumes/lib/27_diver_colour_chart.glsl"><img src="previews/volumes/27_diver_colour_chart.jpg" alt="Diver colour chart render" width="300"><br>Diver colour chart</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/28_off_axis_strobe.glsl"><img src="previews/volumes/28_off_axis_strobe.jpg" alt="Off axis strobe render" width="300"><br>Off axis strobe</a></td>
    <td><a href="volumes/lib/29_cirrus_ice_halo.glsl"><img src="previews/volumes/29_cirrus_ice_halo.jpg" alt="Cirrus ice halo render" width="300"><br>Cirrus ice halo</a></td>
    <td><a href="volumes/lib/30_plate_crystal_sundogs.glsl"><img src="previews/volumes/30_plate_crystal_sundogs.jpg" alt="Plate crystal sundogs render" width="300"><br>Plate crystal sundogs</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/31_ice_plate_light_pillar.glsl"><img src="previews/volumes/31_ice_plate_light_pillar.jpg" alt="Ice plate light pillar render" width="300"><br>Ice plate light pillar</a></td>
    <td><a href="volumes/lib/32_lunar_corona.glsl"><img src="previews/volumes/32_lunar_corona.jpg" alt="Lunar corona render" width="300"><br>Lunar corona</a></td>
    <td><a href="volumes/lib/33_aircraft_glory.glsl"><img src="previews/volumes/33_aircraft_glory.jpg" alt="Aircraft glory render" width="300"><br>Aircraft glory</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/34_fogbow_to_rainbow.glsl"><img src="previews/volumes/34_fogbow_to_rainbow.jpg" alt="Fogbow to rainbow render" width="300"><br>Fogbow to rainbow</a></td>
    <td><a href="volumes/lib/35_polarized_skylight.glsl"><img src="previews/volumes/35_polarized_skylight.jpg" alt="Polarized skylight render" width="300"><br>Polarized skylight</a></td>
    <td><a href="volumes/lib/36_milk_pencil_beam.glsl"><img src="previews/volumes/36_milk_pencil_beam.jpg" alt="Milk pencil beam render" width="300"><br>Milk pencil beam</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/37_marble_relief.glsl"><img src="previews/volumes/37_marble_relief.jpg" alt="Marble relief render" width="300"><br>Marble relief</a></td>
    <td><a href="volumes/lib/38_nebula_pair.glsl"><img src="previews/volumes/38_nebula_pair.jpg" alt="Nebula pair render" width="300"><br>Nebula pair</a></td>
    <td><a href="volumes/lib/39_zodiacal_dust_disk.glsl"><img src="previews/volumes/39_zodiacal_dust_disk.jpg" alt="Zodiacal dust disk render" width="300"><br>Zodiacal dust disk</a></td>
  </tr>
  <tr>
    <td><a href="volumes/lib/40_night_limb_airglow.glsl"><img src="previews/volumes/40_night_limb_airglow.jpg" alt="Night limb airglow render" width="300"><br>Night limb airglow</a></td>
  </tr>
</table>

## Interface studies

[Running the collection, research and validation](interfaces/README.md)

<table>
  <tr>
    <td><a href="interfaces/lib/01_half_filled_tumbler.glsl"><img src="previews/interfaces/01_half_filled_tumbler.jpg" alt="Half filled tumbler render" width="300"><br>Half filled tumbler</a></td>
    <td><a href="interfaces/lib/02_oil_over_water.glsl"><img src="previews/interfaces/02_oil_over_water.jpg" alt="Oil over water render" width="300"><br>Oil over water</a></td>
    <td><a href="interfaces/lib/03_entrained_bubbles.glsl"><img src="previews/interfaces/03_entrained_bubbles.jpg" alt="Entrained bubbles render" width="300"><br>Entrained bubbles</a></td>
  </tr>
  <tr>
    <td><a href="interfaces/lib/04_fluted_crystal.glsl"><img src="previews/interfaces/04_fluted_crystal.jpg" alt="Fluted crystal render" width="300"><br>Fluted crystal</a></td>
    <td><a href="interfaces/lib/05_submerged_lens.glsl"><img src="previews/interfaces/05_submerged_lens.jpg" alt="Submerged lens render" width="300"><br>Submerged lens</a></td>
    <td><a href="interfaces/lib/06_inverted_air_bell.glsl"><img src="previews/interfaces/06_inverted_air_bell.jpg" alt="Inverted air bell render" width="300"><br>Inverted air bell</a></td>
  </tr>
  <tr>
    <td><a href="interfaces/lib/07_dye_cuvette.glsl"><img src="previews/interfaces/07_dye_cuvette.jpg" alt="Dye cuvette render" width="300"><br>Dye cuvette</a></td>
    <td><a href="interfaces/lib/08_ripple_dish.glsl"><img src="previews/interfaces/08_ripple_dish.jpg" alt="Ripple dish render" width="300"><br>Ripple dish</a></td>
    <td><a href="interfaces/lib/09_pendant_drop.glsl"><img src="previews/interfaces/09_pendant_drop.jpg" alt="Pendant drop render" width="300"><br>Pendant drop</a></td>
  </tr>
  <tr>
    <td><a href="interfaces/lib/10_dispersive_prism.glsl"><img src="previews/interfaces/10_dispersive_prism.jpg" alt="Dispersive prism render" width="300"><br>Dispersive prism</a></td>
  </tr>
</table>

## Mechanical parts

<table>
  <tr>
    <td><a href="mechanical/lib/01_mating_screw_threads.glsl"><img src="previews/mechanical/01_mating_screw_threads.jpg" alt="Mating screw threads render" width="300"><br>Mating screw threads</a></td>
    <td><a href="mechanical/lib/02_involute_gear_pair.glsl"><img src="previews/mechanical/02_involute_gear_pair.jpg" alt="Involute gear pair render" width="300"><br>Involute gear pair</a></td>
    <td><a href="mechanical/lib/03_ratchet_and_pawl.glsl"><img src="previews/mechanical/03_ratchet_and_pawl.jpg" alt="Ratchet and pawl render" width="300"><br>Ratchet and pawl</a></td>
  </tr>
  <tr>
    <td><a href="mechanical/lib/04_roller_chain_links.glsl"><img src="previews/mechanical/04_roller_chain_links.jpg" alt="Roller-chain links render" width="300"><br>Roller-chain links</a></td>
    <td><a href="mechanical/lib/05_toothed_timing_belt.glsl"><img src="previews/mechanical/05_toothed_timing_belt.jpg" alt="Toothed timing belt render" width="300"><br>Toothed timing belt</a></td>
    <td><a href="mechanical/lib/06_closed_end_compression_spring.glsl"><img src="previews/mechanical/06_closed_end_compression_spring.jpg" alt="Closed-end compression spring render" width="300"><br>Closed-end compression spring</a></td>
  </tr>
  <tr>
    <td><a href="mechanical/lib/07_caged_ball_bearing.glsl"><img src="previews/mechanical/07_caged_ball_bearing.jpg" alt="Caged ball bearing render" width="300"><br>Caged ball bearing</a></td>
    <td><a href="mechanical/lib/08_universal_joint.glsl"><img src="previews/mechanical/08_universal_joint.jpg" alt="Universal joint render" width="300"><br>Universal joint</a></td>
    <td><a href="mechanical/lib/09_telescoping_tube_with_collar.glsl"><img src="previews/mechanical/09_telescoping_tube_with_collar.jpg" alt="Telescoping tube with collar render" width="300"><br>Telescoping tube with collar</a></td>
  </tr>
  <tr>
    <td><a href="mechanical/lib/10_cam_and_follower.glsl"><img src="previews/mechanical/10_cam_and_follower.jpg" alt="Cam and follower render" width="300"><br>Cam and follower</a></td>
    <td><a href="mechanical/lib/11_interleaved_hinge_knuckles.glsl"><img src="previews/mechanical/11_interleaved_hinge_knuckles.jpg" alt="Interleaved hinge knuckles render" width="300"><br>Interleaved hinge knuckles</a></td>
  </tr>
</table>

## Construction, joinery and masonry

<table>
  <tr>
    <td><a href="construction/lib/01_dovetail_joint.glsl"><img src="previews/construction/01_dovetail_joint.jpg" alt="Dovetail joint render" width="300"><br>Dovetail joint</a></td>
    <td><a href="construction/lib/02_mortise_and_tenon.glsl"><img src="previews/construction/02_mortise_and_tenon.jpg" alt="Mortise and tenon render" width="300"><br>Mortise and tenon</a></td>
    <td><a href="construction/lib/03_scarf_joint.glsl"><img src="previews/construction/03_scarf_joint.jpg" alt="Scarf joint render" width="300"><br>Scarf joint</a></td>
  </tr>
  <tr>
    <td><a href="construction/lib/04_tongue_and_groove_boards.glsl"><img src="previews/construction/04_tongue_and_groove_boards.jpg" alt="Tongue-and-groove boards render" width="300"><br>Tongue-and-groove boards</a></td>
    <td><a href="construction/lib/05_exposed_plywood_plies.glsl"><img src="previews/construction/05_exposed_plywood_plies.jpg" alt="Exposed plywood plies render" width="300"><br>Exposed plywood plies</a></td>
    <td><a href="construction/lib/06_lapped_corrugated_sheet.glsl"><img src="previews/construction/06_lapped_corrugated_sheet.jpg" alt="Lapped corrugated sheet render" width="300"><br>Lapped corrugated sheet</a></td>
  </tr>
  <tr>
    <td><a href="construction/lib/07_standing_seam_metal_fold.glsl"><img src="previews/construction/07_standing_seam_metal_fold.jpg" alt="Standing-seam metal fold render" width="300"><br>Standing-seam metal fold</a></td>
    <td><a href="construction/lib/08_flemish_brick_bond.glsl"><img src="previews/construction/08_flemish_brick_bond.jpg" alt="Brick bond with recessed mortar, including Flemish bond render" width="300"><br>Brick bond with recessed mortar, including Flemish bond</a></td>
    <td><a href="construction/lib/09_wedge_shaped_arch_stones.glsl"><img src="previews/construction/09_wedge_shaped_arch_stones.jpg" alt="Wedge-shaped arch stones render" width="300"><br>Wedge-shaped arch stones</a></td>
  </tr>
  <tr>
    <td><a href="construction/lib/10_overlapping_slate_shingles.glsl"><img src="previews/construction/10_overlapping_slate_shingles.jpg" alt="Overlapping slate shingles render" width="300"><br>Overlapping slate shingles</a></td>
    <td><a href="construction/lib/11_lead_strips_joining_stained_glass.glsl"><img src="previews/construction/11_lead_strips_joining_stained_glass.jpg" alt="Lead strips joining stained glass render" width="300"><br>Lead strips joining stained glass</a></td>
    <td><a href="construction/lib/12_dry_stone_wall.glsl"><img src="previews/construction/12_dry_stone_wall.jpg" alt="Dry-stone wall render" width="300"><br>Dry-stone wall</a></td>
  </tr>
  <tr>
    <td><a href="construction/lib/13_clay_roof_tiles.glsl"><img src="previews/construction/13_clay_roof_tiles.jpg" alt="Clay roof tiles render" width="300"><br>Clay roof tiles</a></td>
    <td><a href="construction/lib/14_cobblestones.glsl"><img src="previews/construction/14_cobblestones.jpg" alt="Cobblestones render" width="300"><br>Cobblestones</a></td>
    <td><a href="construction/lib/15_glass_curtain_wall.glsl"><img src="previews/construction/15_glass_curtain_wall.jpg" alt="Glass curtain wall render" width="300"><br>Glass curtain wall</a></td>
  </tr>
</table>

## Textiles

<table>
  <tr>
    <td><a href="textiles/lib/01_stockinette_knit_loops.glsl"><img src="previews/textiles/01_stockinette_knit_loops.jpg" alt="Stockinette knit loops render" width="300"><br>Stockinette knit loops</a></td>
    <td><a href="textiles/lib/02_cable_knit_crossings.glsl"><img src="previews/textiles/02_cable_knit_crossings.jpg" alt="Cable-knit crossings render" width="300"><br>Cable-knit crossings</a></td>
    <td><a href="textiles/lib/03_crochet_chain.glsl"><img src="previews/textiles/03_crochet_chain.jpg" alt="Crochet chain render" width="300"><br>Crochet chain</a></td>
  </tr>
  <tr>
    <td><a href="textiles/lib/04_bobbin_lace_junctions.glsl"><img src="previews/textiles/04_bobbin_lace_junctions.jpg" alt="Bobbin-lace junctions render" width="300"><br>Bobbin-lace junctions</a></td>
    <td><a href="textiles/lib/05_terry_cloth_loop_pile.glsl"><img src="previews/textiles/05_terry_cloth_loop_pile.jpg" alt="Terry-cloth loop pile render" width="300"><br>Terry-cloth loop pile</a></td>
    <td><a href="textiles/lib/06_satin_stitch_embroidery_following_a_contour.glsl"><img src="previews/textiles/06_satin_stitch_embroidery_following_a_contour.jpg" alt="Satin-stitch embroidery following a contour render" width="300"><br>Satin-stitch embroidery following a contour</a></td>
  </tr>
  <tr>
    <td><a href="textiles/lib/07_zipper_teeth_and_slider.glsl"><img src="previews/textiles/07_zipper_teeth_and_slider.jpg" alt="Zipper teeth and slider render" width="300"><br>Zipper teeth and slider</a></td>
    <td><a href="textiles/lib/08_two_thread_lockstitch_seam.glsl"><img src="previews/textiles/08_two_thread_lockstitch_seam.jpg" alt="Two-thread lockstitch seam render" width="300"><br>Two-thread lockstitch seam</a></td>
    <td><a href="textiles/lib/09_quilted_batting_between_stitches.glsl"><img src="previews/textiles/09_quilted_batting_between_stitches.jpg" alt="Quilted batting between stitches render" width="300"><br>Quilted batting between stitches</a></td>
  </tr>
  <tr>
    <td><a href="textiles/lib/10_woven_selvedge.glsl"><img src="previews/textiles/10_woven_selvedge.jpg" alt="Woven selvedge render" width="300"><br>Woven selvedge</a></td>
    <td><a href="textiles/lib/11_unraveling_knit_with_a_dropped_stitch.glsl"><img src="previews/textiles/11_unraveling_knit_with_a_dropped_stitch.jpg" alt="Unraveling knit with a dropped stitch render" width="300"><br>Unraveling knit with a dropped stitch</a></td>
    <td><a href="textiles/lib/12_velvet.glsl"><img src="previews/textiles/12_velvet.jpg" alt="Velvet render" width="300"><br>Velvet</a></td>
  </tr>
  <tr>
    <td><a href="textiles/lib/13_corduroy.glsl"><img src="previews/textiles/13_corduroy.jpg" alt="Corduroy render" width="300"><br>Corduroy</a></td>
    <td><a href="textiles/lib/14_chainmail.glsl"><img src="previews/textiles/14_chainmail.jpg" alt="Chainmail render" width="300"><br>Chainmail</a></td>
    <td><a href="textiles/lib/15_sequins.glsl"><img src="previews/textiles/15_sequins.jpg" alt="Sequins render" width="300"><br>Sequins</a></td>
  </tr>
</table>

## Wear, deposits and ageing

<table>
  <tr>
    <td><a href="wear/lib/01_directional_scuff_scratches.glsl"><img src="previews/wear/01_directional_scuff_scratches.jpg" alt="Directional scuff scratches render" width="300"><br>Directional scuff scratches</a></td>
    <td><a href="wear/lib/02_contact_wear_on_handled_high_spots.glsl"><img src="previews/wear/02_contact_wear_on_handled_high_spots.jpg" alt="Contact wear on handled high spots render" width="300"><br>Contact wear on handled high spots</a></td>
    <td><a href="wear/lib/03_fretting_marks_around_a_joint.glsl"><img src="previews/wear/03_fretting_marks_around_a_joint.jpg" alt="Fretting marks around a joint render" width="300"><br>Fretting marks around a joint</a></td>
  </tr>
  <tr>
    <td><a href="wear/lib/04_pitting_corrosion.glsl"><img src="previews/wear/04_pitting_corrosion.jpg" alt="Pitting corrosion render" width="300"><br>Pitting corrosion</a></td>
    <td><a href="wear/lib/05_copper_verdigris_runoff.glsl"><img src="previews/wear/05_copper_verdigris_runoff.jpg" alt="Copper verdigris runoff render" width="300"><br>Copper verdigris runoff</a></td>
    <td><a href="wear/lib/06_salt_efflorescence_on_masonry.glsl"><img src="previews/wear/06_salt_efflorescence_on_masonry.jpg" alt="Salt efflorescence on masonry render" width="300"><br>Salt efflorescence on masonry</a></td>
  </tr>
  <tr>
    <td><a href="wear/lib/07_hard_water_rings.glsl"><img src="previews/wear/07_hard_water_rings.jpg" alt="Hard-water rings render" width="300"><br>Hard-water rings</a></td>
    <td><a href="wear/lib/08_greasy_fingerprint_ridges.glsl"><img src="previews/wear/08_greasy_fingerprint_ridges.jpg" alt="Greasy fingerprint ridges render" width="300"><br>Greasy fingerprint ridges</a></td>
    <td><a href="wear/lib/09_rain_cleaned_tracks_through_dust.glsl"><img src="previews/wear/09_rain_cleaned_tracks_through_dust.jpg" alt="Rain-cleaned tracks through dust render" width="300"><br>Rain-cleaned tracks through dust</a></td>
  </tr>
  <tr>
    <td><a href="wear/lib/10_soot_spreading_above_a_vent.glsl"><img src="previews/wear/10_soot_spreading_above_a_vent.jpg" alt="Soot spreading above a vent render" width="300"><br>Soot spreading above a vent</a></td>
    <td><a href="wear/lib/11_lint_trapped_along_a_seam.glsl"><img src="previews/wear/11_lint_trapped_along_a_seam.jpg" alt="Lint trapped along a seam render" width="300"><br>Lint trapped along a seam</a></td>
    <td><a href="wear/lib/12_rust_spread.glsl"><img src="previews/wear/12_rust_spread.jpg" alt="Rust spread render" width="300"><br>Rust spread</a></td>
  </tr>
  <tr>
    <td><a href="wear/lib/13_lichen_growth.glsl"><img src="previews/wear/13_lichen_growth.jpg" alt="Lichen growth render" width="300"><br>Lichen growth</a></td>
    <td><a href="wear/lib/14_melting.glsl"><img src="previews/wear/14_melting.jpg" alt="Melting render" width="300"><br>Melting</a></td>
    <td><a href="wear/lib/15_charring_front.glsl"><img src="previews/wear/15_charring_front.jpg" alt="Charring front render" width="300"><br>Charring front</a></td>
  </tr>
  <tr>
    <td><a href="wear/lib/16_water_staining.glsl"><img src="previews/wear/16_water_staining.jpg" alt="Water staining render" width="300"><br>Water staining</a></td>
  </tr>
</table>

## Liquid behavior and water surfaces

Set `uTime` to elapsed seconds to see the splash crown develop, the Kelvin wake travel and the shoreline advance and retreat. At zero, each shader shows a representative phase of the motion.

<table>
  <tr>
    <td><a href="liquids/lib/01_impact_splash_crown.glsl"><img src="previews/liquids/01_impact_splash_crown.jpg" alt="Impact splash crown render" width="300"><br>Impact splash crown</a></td>
    <td><a href="liquids/lib/02_expanding_capillary_wave_packet.glsl"><img src="previews/liquids/02_expanding_capillary_wave_packet.jpg" alt="Expanding capillary-wave packet render" width="300"><br>Expanding capillary-wave packet</a></td>
    <td><a href="liquids/lib/03_coalescing_droplet_neck.glsl"><img src="previews/liquids/03_coalescing_droplet_neck.jpg" alt="Coalescing droplet neck render" width="300"><br>Coalescing droplet neck</a></td>
  </tr>
  <tr>
    <td><a href="liquids/lib/04_rivulet_splitting_around_an_obstacle.glsl"><img src="previews/liquids/04_rivulet_splitting_around_an_obstacle.jpg" alt="Rivulet splitting around an obstacle render" width="300"><br>Rivulet splitting around an obstacle</a></td>
    <td><a href="liquids/lib/05_pinned_drop_slipping_down_a_surface.glsl"><img src="previews/liquids/05_pinned_drop_slipping_down_a_surface.jpg" alt="Pinned drop slipping down a surface render" width="300"><br>Pinned drop slipping down a surface</a></td>
    <td><a href="liquids/lib/06_capillary_bridge_between_solids.glsl"><img src="previews/liquids/06_capillary_bridge_between_solids.jpg" alt="Capillary bridge between solids render" width="300"><br>Capillary bridge between solids</a></td>
  </tr>
  <tr>
    <td><a href="liquids/lib/07_kelvin_ship_wake_behind_a_moving_point.glsl"><img src="previews/liquids/07_kelvin_ship_wake_behind_a_moving_point.jpg" alt="Kelvin ship wake behind a moving point render" width="300"><br>Kelvin ship wake behind a moving point</a></td>
    <td><a href="liquids/lib/08_shoreline_swash_and_retreat.glsl"><img src="previews/liquids/08_shoreline_swash_and_retreat.jpg" alt="Shoreline swash and retreat render" width="300"><br>Shoreline swash and retreat</a></td>
    <td><a href="liquids/lib/09_circular_hydraulic_jump.glsl"><img src="previews/liquids/09_circular_hydraulic_jump.jpg" alt="Circular hydraulic jump render" width="300"><br>Circular hydraulic jump</a></td>
  </tr>
  <tr>
    <td><a href="liquids/lib/10_liquid_sheet_breaking_into_ligaments.glsl"><img src="previews/liquids/10_liquid_sheet_breaking_into_ligaments.jpg" alt="Liquid sheet breaking into ligaments render" width="300"><br>Liquid sheet breaking into ligaments</a></td>
    <td><a href="liquids/lib/11_draining_vortex_funnel.glsl"><img src="previews/liquids/11_draining_vortex_funnel.jpg" alt="Draining vortex funnel render" width="300"><br>Draining vortex funnel</a></td>
    <td><a href="liquids/lib/12_deep_water_swell.glsl"><img src="previews/liquids/12_deep_water_swell.jpg" alt="Deep-water swell render" width="300"><br>Deep-water swell</a></td>
  </tr>
  <tr>
    <td><a href="liquids/lib/13_shore_break.glsl"><img src="previews/liquids/13_shore_break.jpg" alt="Shore break render" width="300"><br>Shore break</a></td>
    <td><a href="liquids/lib/14_rain_rings_on_a_pond.glsl"><img src="previews/liquids/14_rain_rings_on_a_pond.jpg" alt="Rain rings on a pond render" width="300"><br>Rain rings on a pond</a></td>
    <td><a href="liquids/lib/15_river_riffle_over_cobbles.glsl"><img src="previews/liquids/15_river_riffle_over_cobbles.jpg" alt="River riffle over cobbles render" width="300"><br>River riffle over cobbles</a></td>
  </tr>
</table>

## Snow and ice formations

The footprint shader accepts `uPressure` from −1 (untouched snow) to +1 (full compression). Zero shows a partly compressed print.

<table>
  <tr>
    <td><a href="ice/lib/01_ribbed_icicle_growth.glsl"><img src="previews/ice/01_ribbed_icicle_growth.jpg" alt="Ribbed icicle growth render" width="300"><br>Ribbed icicle growth</a></td>
    <td><a href="ice/lib/02_windward_rime_accretion.glsl"><img src="previews/ice/02_windward_rime_accretion.jpg" alt="Windward rime accretion render" width="300"><br>Windward rime accretion</a></td>
    <td><a href="ice/lib/03_clear_glaze_around_a_wire.glsl"><img src="previews/ice/03_clear_glaze_around_a_wire.jpg" alt="Clear glaze around a wire render" width="300"><br>Clear glaze around a wire</a></td>
  </tr>
  <tr>
    <td><a href="ice/lib/04_needle_ice_lifting_soil.glsl"><img src="previews/ice/04_needle_ice_lifting_soil.jpg" alt="Needle ice lifting soil render" width="300"><br>Needle ice lifting soil</a></td>
    <td><a href="ice/lib/05_buried_ice_lenses.glsl"><img src="previews/ice/05_buried_ice_lenses.jpg" alt="Buried ice lenses render" width="300"><br>Buried ice lenses</a></td>
    <td><a href="ice/lib/06_pancake_ice_with_raised_rims.glsl"><img src="previews/ice/06_pancake_ice_with_raised_rims.jpg" alt="Pancake ice with raised rims render" width="300"><br>Pancake ice with raised rims</a></td>
  </tr>
  <tr>
    <td><a href="ice/lib/07_snowmelt_sun_cups.glsl"><img src="previews/ice/07_snowmelt_sun_cups.jpg" alt="Snowmelt sun cups render" width="300"><br>Snowmelt sun cups</a></td>
    <td><a href="ice/lib/08_penitente_spikes.glsl"><img src="previews/ice/08_penitente_spikes.jpg" alt="Penitente spikes render" width="300"><br>Penitente spikes</a></td>
    <td><a href="ice/lib/09_refrozen_granular_crust.glsl"><img src="previews/ice/09_refrozen_granular_crust.jpg" alt="Refrozen granular crust render" width="300"><br>Refrozen granular crust</a></td>
  </tr>
  <tr>
    <td><a href="ice/lib/10_compressed_footprint_with_displaced_snow.glsl"><img src="previews/ice/10_compressed_footprint_with_displaced_snow.jpg" alt="Compressed footprint with displaced snow render" width="300"><br>Compressed footprint with displaced snow</a></td>
    <td><a href="ice/lib/11_meltwater_channels_incised_into_ice.glsl"><img src="previews/ice/11_meltwater_channels_incised_into_ice.jpg" alt="Meltwater channels incised into ice render" width="300"><br>Meltwater channels incised into ice</a></td>
  </tr>
</table>

## Plant structures

The pine cone opens as `uOpen` moves from −1 to +1. Its default value of zero shows the scales partway open.

<table>
  <tr>
    <td><a href="plants/lib/01_bark_lenticels.glsl"><img src="previews/plants/01_bark_lenticels.jpg" alt="Bark lenticels render" width="300"><br>Bark lenticels</a></td>
    <td><a href="plants/lib/02_overlapping_bud_scales.glsl"><img src="previews/plants/02_overlapping_bud_scales.jpg" alt="Overlapping bud scales render" width="300"><br>Overlapping bud scales</a></td>
    <td><a href="plants/lib/03_pine_cone_opening_with_scale_angle.glsl"><img src="previews/plants/03_pine_cone_opening_with_scale_angle.jpg" alt="Pine cone opening with scale angle render" width="300"><br>Pine cone opening with scale angle</a></td>
  </tr>
  <tr>
    <td><a href="plants/lib/04_tendril_coiling_around_a_support.glsl"><img src="previews/plants/04_tendril_coiling_around_a_support.jpg" alt="Tendril coiling around a support render" width="300"><br>Tendril coiling around a support</a></td>
    <td><a href="plants/lib/05_buttress_root_flare.glsl"><img src="previews/plants/05_buttress_root_flare.jpg" alt="Buttress-root flare render" width="300"><br>Buttress-root flare</a></td>
    <td><a href="plants/lib/06_hanging_aerial_roots.glsl"><img src="previews/plants/06_hanging_aerial_roots.jpg" alt="Hanging aerial roots render" width="300"><br>Hanging aerial roots</a></td>
  </tr>
  <tr>
    <td><a href="plants/lib/07_recurved_stem_prickles.glsl"><img src="previews/plants/07_recurved_stem_prickles.jpg" alt="Recurved stem prickles render" width="300"><br>Recurved stem prickles</a></td>
    <td><a href="plants/lib/08_winged_samara_seed.glsl"><img src="previews/plants/08_winged_samara_seed.jpg" alt="Winged samara seed render" width="300"><br>Winged samara seed</a></td>
    <td><a href="plants/lib/09_packed_pomegranate_arils.glsl"><img src="previews/plants/09_packed_pomegranate_arils.jpg" alt="Packed pomegranate arils render" width="300"><br>Packed pomegranate arils</a></td>
  </tr>
  <tr>
    <td><a href="plants/lib/10_seed_pod_splitting_along_a_seam.glsl"><img src="previews/plants/10_seed_pod_splitting_along_a_seam.jpg" alt="Seed pod splitting along a seam render" width="300"><br>Seed pod splitting along a seam</a></td>
    <td><a href="plants/lib/11_sunflower_seed_head_packing.glsl"><img src="previews/plants/11_sunflower_seed_head_packing.jpg" alt="Sunflower seed-head packing render" width="300"><br>Sunflower seed-head packing</a></td>
    <td><a href="plants/lib/12_birch_bark.glsl"><img src="previews/plants/12_birch_bark.jpg" alt="Birch bark render" width="300"><br>Birch bark</a></td>
  </tr>
  <tr>
    <td><a href="plants/lib/13_pine_bark_plates.glsl"><img src="previews/plants/13_pine_bark_plates.jpg" alt="Pine bark plates render" width="300"><br>Pine bark plates</a></td>
    <td><a href="plants/lib/14_rose_petals.glsl"><img src="previews/plants/14_rose_petals.jpg" alt="Rose petals render" width="300"><br>Rose petals</a></td>
    <td><a href="plants/lib/15_strawberry.glsl"><img src="previews/plants/15_strawberry.jpg" alt="Strawberry render" width="300"><br>Strawberry</a></td>
  </tr>
</table>

## Animal surface structures

In the iris study, vary `uDilation` from 0 to 1 to widen the pupil and compress the surrounding fibres while the outer iris stays fixed.

<table>
  <tr>
    <td><a href="animal/lib/01_human_iris_fibres_responding_to_pupil_dilation.glsl"><img src="previews/animal/01_human_iris_fibres_responding_to_pupil_dilation.jpg" alt="Human iris fibres responding to pupil dilation render" width="300"><br>Human iris fibres responding to pupil dilation</a></td>
    <td><a href="animal/lib/02_compound_eye_facets.glsl"><img src="previews/animal/02_compound_eye_facets.jpg" alt="Compound-eye facets render" width="300"><br>Compound-eye facets</a></td>
    <td><a href="animal/lib/03_gecko_toe_pad_lamellae.glsl"><img src="previews/animal/03_gecko_toe_pad_lamellae.jpg" alt="Gecko toe-pad lamellae render" width="300"><br>Gecko toe-pad lamellae</a></td>
  </tr>
  <tr>
    <td><a href="animal/lib/04_ridged_butterfly_wing_scales.glsl"><img src="previews/animal/04_ridged_butterfly_wing_scales.jpg" alt="Ridged butterfly wing scales render" width="300"><br>Ridged butterfly wing scales</a></td>
    <td><a href="animal/lib/05_radial_limpet_shell_ribs.glsl"><img src="previews/animal/05_radial_limpet_shell_ribs.jpg" alt="Radial limpet-shell ribs render" width="300"><br>Radial limpet-shell ribs</a></td>
    <td><a href="animal/lib/06_chambered_nautilus_spiral.glsl"><img src="previews/animal/06_chambered_nautilus_spiral.jpg" alt="Chambered nautilus spiral render" width="300"><br>Chambered nautilus spiral</a></td>
  </tr>
  <tr>
    <td><a href="animal/lib/07_hinged_bivalve_shell_with_growth_lines.glsl"><img src="previews/animal/07_hinged_bivalve_shell_with_growth_lines.jpg" alt="Hinged bivalve shell with growth lines render" width="300"><br>Hinged bivalve shell with growth lines</a></td>
    <td><a href="animal/lib/08_sea_urchin_spine_sockets.glsl"><img src="previews/animal/08_sea_urchin_spine_sockets.jpg" alt="Sea-urchin spine sockets render" width="300"><br>Sea-urchin spine sockets</a></td>
    <td><a href="animal/lib/09_beetle_wing_cases_opening_along_a_seam.glsl"><img src="previews/animal/09_beetle_wing_cases_opening_along_a_seam.jpg" alt="Beetle wing cases opening along a seam render" width="300"><br>Beetle wing cases opening along a seam</a></td>
  </tr>
  <tr>
    <td><a href="animal/lib/10_suction_cup_with_a_deformable_sealing_rim.glsl"><img src="previews/animal/10_suction_cup_with_a_deformable_sealing_rim.jpg" alt="Suction cup with a deformable sealing rim render" width="300"><br>Suction cup with a deformable sealing rim</a></td>
    <td><a href="animal/lib/11_jointed_insect_antenna.glsl"><img src="previews/animal/11_jointed_insect_antenna.jpg" alt="Jointed insect antenna render" width="300"><br>Jointed insect antenna</a></td>
    <td><a href="animal/lib/12_snake_scales.glsl"><img src="previews/animal/12_snake_scales.jpg" alt="Snake scales render" width="300"><br>Snake scales</a></td>
  </tr>
  <tr>
    <td><a href="animal/lib/13_fish_scales.glsl"><img src="previews/animal/13_fish_scales.jpg" alt="Fish scales render" width="300"><br>Fish scales</a></td>
  </tr>
</table>

## Minerals and crystals

<table>
  <tr>
    <td><a href="minerals/lib/01_agate_slice_with_bands_growing_inward_from_a_cavity.glsl"><img src="previews/minerals/01_agate_slice_with_bands_growing_inward_from_a_cavity.jpg" alt="Agate slice with bands growing inward from a cavity render" width="300"><br>Agate slice with bands growing inward from a cavity</a></td>
    <td><a href="minerals/lib/02_quartz_points_lining_a_geode.glsl"><img src="previews/minerals/02_quartz_points_lining_a_geode.jpg" alt="Quartz points lining a geode render" width="300"><br>Quartz points lining a geode</a></td>
    <td><a href="minerals/lib/03_splitting_mica_sheets.glsl"><img src="previews/minerals/03_splitting_mica_sheets.jpg" alt="Splitting mica sheets render" width="300"><br>Splitting mica sheets</a></td>
  </tr>
  <tr>
    <td><a href="minerals/lib/04_intergrown_pyrite_cubes.glsl"><img src="previews/minerals/04_intergrown_pyrite_cubes.jpg" alt="Intergrown pyrite cubes render" width="300"><br>Intergrown pyrite cubes</a></td>
    <td><a href="minerals/lib/05_porous_travertine.glsl"><img src="previews/minerals/05_porous_travertine.jpg" alt="Porous travertine render" width="300"><br>Porous travertine</a></td>
    <td><a href="minerals/lib/06_interlocking_granite_grains.glsl"><img src="previews/minerals/06_interlocking_granite_grains.jpg" alt="Interlocking granite grains render" width="300"><br>Interlocking granite grains</a></td>
  </tr>
  <tr>
    <td><a href="minerals/lib/07_garnet_crystals_embedded_in_schist.glsl"><img src="previews/minerals/07_garnet_crystals_embedded_in_schist.jpg" alt="Garnet crystals embedded in schist render" width="300"><br>Garnet crystals embedded in schist</a></td>
    <td><a href="minerals/lib/08_fossil_fragments_in_a_limestone_cut.glsl"><img src="previews/minerals/08_fossil_fragments_in_a_limestone_cut.jpg" alt="Fossil fragments in a limestone cut render" width="300"><br>Fossil fragments in a limestone cut</a></td>
    <td><a href="minerals/lib/09_crossed_metal_bands_in_an_etched_meteorite.glsl"><img src="previews/minerals/09_crossed_metal_bands_in_an_etched_meteorite.jpg" alt="Crossed metal bands in an etched meteorite render" width="300"><br>Crossed metal bands in an etched meteorite</a></td>
  </tr>
  <tr>
    <td><a href="minerals/lib/10_branching_manganese_stains.glsl"><img src="previews/minerals/10_branching_manganese_stains.jpg" alt="Branching manganese stains render" width="300"><br>Branching manganese stains</a></td>
    <td><a href="minerals/lib/11_oriented_inclusions_producing_a_star_sapphire.glsl"><img src="previews/minerals/11_oriented_inclusions_producing_a_star_sapphire.jpg" alt="Oriented inclusions producing a star sapphire render" width="300"><br>Oriented inclusions producing a star sapphire</a></td>
    <td><a href="minerals/lib/12_quartz_cluster.glsl"><img src="previews/minerals/12_quartz_cluster.jpg" alt="Quartz cluster render" width="300"><br>Quartz cluster</a></td>
  </tr>
  <tr>
    <td><a href="minerals/lib/13_bismuth_hopper_crystal.glsl"><img src="previews/minerals/13_bismuth_hopper_crystal.jpg" alt="Bismuth hopper crystal render" width="300"><br>Bismuth hopper crystal</a></td>
    <td><a href="minerals/lib/14_labradorite.glsl"><img src="previews/minerals/14_labradorite.jpg" alt="Labradorite render" width="300"><br>Labradorite</a></td>
  </tr>
</table>

## Paper, pigment, and print

<table>
  <tr>
    <td><a href="print/lib/01_folded_paper_crease_with_sheet_thickness.glsl"><img src="previews/print/01_folded_paper_crease_with_sheet_thickness.jpg" alt="Folded paper crease with sheet thickness render" width="300"><br>Folded paper crease with sheet thickness</a></td>
    <td><a href="print/lib/02_corrugated_cardboard_cutaway.glsl"><img src="previews/print/02_corrugated_cardboard_cutaway.jpg" alt="Corrugated cardboard cutaway render" width="300"><br>Corrugated cardboard cutaway</a></td>
    <td><a href="print/lib/03_translucent_watermark.glsl"><img src="previews/print/03_translucent_watermark.jpg" alt="Translucent watermark render" width="300"><br>Translucent watermark</a></td>
  </tr>
  <tr>
    <td><a href="print/lib/04_letterpress_impression_with_ink_squeeze.glsl"><img src="previews/print/04_letterpress_impression_with_ink_squeeze.jpg" alt="Letterpress impression with ink squeeze render" width="300"><br>Letterpress impression with ink squeeze</a></td>
    <td><a href="print/lib/05_offset_halftone_rosette.glsl"><img src="previews/print/05_offset_halftone_rosette.jpg" alt="Offset halftone rosette render" width="300"><br>Offset halftone rosette</a></td>
    <td><a href="print/lib/06_misregistered_colour_separations.glsl"><img src="previews/print/06_misregistered_colour_separations.jpg" alt="Misregistered colour separations render" width="300"><br>Misregistered colour separations</a></td>
  </tr>
  <tr>
    <td><a href="print/lib/07_watercolor_pigment_gathering_at_a_drying_edge.glsl"><img src="previews/print/07_watercolor_pigment_gathering_at_a_drying_edge.jpg" alt="Watercolor pigment gathering at a drying edge render" width="300"><br>Watercolor pigment gathering at a drying edge</a></td>
    <td><a href="print/lib/08_watercolor_backrun_bloom.glsl"><img src="previews/print/08_watercolor_backrun_bloom.jpg" alt="Watercolor backrun bloom render" width="300"><br>Watercolor backrun bloom</a></td>
    <td><a href="print/lib/09_graphite_catching_on_paper_tooth.glsl"><img src="previews/print/09_graphite_catching_on_paper_tooth.jpg" alt="Graphite catching on paper tooth render" width="300"><br>Graphite catching on paper tooth</a></td>
  </tr>
  <tr>
    <td><a href="print/lib/10_dry_brush_bristle_skips.glsl"><img src="previews/print/10_dry_brush_bristle_skips.jpg" alt="Dry-brush bristle skips render" width="300"><br>Dry-brush bristle skips</a></td>
    <td><a href="print/lib/11_combed_marbling_bands.glsl"><img src="previews/print/11_combed_marbling_bands.jpg" alt="Combed marbling bands render" width="300"><br>Combed marbling bands</a></td>
  </tr>
</table>

## Optical components

<table>
  <tr>
    <td><a href="optics/lib/01_fresnel_lens_grooves.glsl"><img src="previews/optics/01_fresnel_lens_grooves.jpg" alt="Fresnel lens grooves render" width="300"><br>Fresnel lens grooves</a></td>
    <td><a href="optics/lib/02_lenticular_view_selector_sheet.glsl"><img src="previews/optics/02_lenticular_view_selector_sheet.jpg" alt="Lenticular view-selector sheet render" width="300"><br>Lenticular view-selector sheet</a></td>
    <td><a href="optics/lib/03_ruled_diffraction_grating.glsl"><img src="previews/optics/03_ruled_diffraction_grating.jpg" alt="Ruled diffraction grating render" width="300"><br>Ruled diffraction grating</a></td>
  </tr>
  <tr>
    <td><a href="optics/lib/04_corner_cube_retroreflector.glsl"><img src="previews/optics/04_corner_cube_retroreflector.jpg" alt="Corner-cube retroreflector render" width="300"><br>Corner-cube retroreflector</a></td>
    <td><a href="optics/lib/05_frosted_transmissive_diffuser.glsl"><img src="previews/optics/05_frosted_transmissive_diffuser.jpg" alt="Frosted transmissive diffuser render" width="300"><br>Frosted transmissive diffuser</a></td>
    <td><a href="optics/lib/06_stress_fringes_between_crossed_polarizers.glsl"><img src="previews/optics/06_stress_fringes_between_crossed_polarizers.jpg" alt="Stress fringes between crossed polarizers render" width="300"><br>Stress fringes between crossed polarizers</a></td>
  </tr>
  <tr>
    <td><a href="optics/lib/07_calcite_double_imaging.glsl"><img src="previews/optics/07_calcite_double_imaging.jpg" alt="Calcite double imaging render" width="300"><br>Calcite double imaging</a></td>
    <td><a href="optics/lib/08_graded_index_rod_lens.glsl"><img src="previews/optics/08_graded_index_rod_lens.jpg" alt="Graded-index rod lens render" width="300"><br>Graded-index rod lens</a></td>
    <td><a href="optics/lib/09_privacy_microlouver_film.glsl"><img src="previews/optics/09_privacy_microlouver_film.jpg" alt="Privacy microlouver film render" width="300"><br>Privacy microlouver film</a></td>
  </tr>
  <tr>
    <td><a href="optics/lib/10_cylindrical_anamorphic_lens.glsl"><img src="previews/optics/10_cylindrical_anamorphic_lens.jpg" alt="Cylindrical anamorphic lens render" width="300"><br>Cylindrical anamorphic lens</a></td>
    <td><a href="optics/lib/11_overlapping_blades_of_a_variable_iris.glsl"><img src="previews/optics/11_overlapping_blades_of_a_variable_iris.jpg" alt="Overlapping blades of a variable iris render" width="300"><br>Overlapping blades of a variable iris</a></td>
  </tr>
</table>

## Local deformation

<table>
  <tr>
    <td><a href="deformation/lib/01_hose_kink_with_a_collapsing_bore.glsl"><img src="previews/deformation/01_hose_kink_with_a_collapsing_bore.jpg" alt="Hose kink with a collapsing bore render" width="300"><br>Hose kink with a collapsing bore</a></td>
    <td><a href="deformation/lib/02_folding_bellows.glsl"><img src="previews/deformation/02_folding_bellows.jpg" alt="Folding bellows render" width="300"><br>Folding bellows</a></td>
    <td><a href="deformation/lib/03_soft_contact_flattening.glsl"><img src="previews/deformation/03_soft_contact_flattening.jpg" alt="Soft contact flattening render" width="300"><br>Soft contact flattening</a></td>
  </tr>
</table>

[Shader credits](credit.md)
