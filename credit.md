# Credits

Whose work each shader in this repository stands on.

## What this file can and cannot say

- **Checked against** `main` at `534f909` (the merged optimisation pass). Every file under `materials/lib/` and `sculpt/lib/` was searched for citations, for functions that follow a published snippet, and for named models.
- **Provenance in this repository.** The sculpt and material shader files first appear in commit [`9371b5e`](https://github.com/gokayfem/glsl-studies/commit/9371b5ef93e4b686ae6bb4f07c16c1de0ab9d7b8) ("Add procedural GLSL material and sculpt studies"), were refreshed in [`df8a1c6`](https://github.com/gokayfem/glsl-studies/commit/df8a1c6a63e86f4f7a6b215e9f787c6503d19104) and optimised in [`b0dd0b4`](https://github.com/gokayfem/glsl-studies/commit/b0dd0b474acf0d2da860b21696abb55196cf2259). The history and the files record no upstream shader that any study was ported from.
- **Authorship before that first commit is not verified here.** This audit found no third-party shader source for any study. It cannot prove there is none: the files were searched by citation, function name and recognisable structure, not compared line by line against outside shader collections.
- **Three kinds of credit are kept apart:** *code adapted* (a function that follows a published snippet closely), *method* (a published model implemented in the file's own code), and *look reference* (a tool, artwork or natural subject that is imitated; no code or data taken).
- **Reuse terms.** See [third-party shader notices](THIRD_PARTY_NOTICES.md) for the hash, tone-mapping, box and capped-cylinder implementations. Reuse terms for the other adapted snippets, including the other functions attributed to Inigo Quilez below, remain unverified in this audit.

## Code adapted from published snippets

| Function | File | Source |
|---|---|---|
| `hash11`, `hash12`, `hash13`, `hash22`, `hash32`, `hash33` | `*/lib/00_common.glsl` | Dave Hoskins, "Hash without Sine", [Shadertoy 4djSRW](https://www.shadertoy.com/view/4djSRW): same constants and structure |
| `voronoi2`, `voronoi3` (exact border distance) | `*/lib/00_common.glsl` | Inigo Quilez, ["Voronoi edges"](https://iquilezles.org/articles/voronoilines/) |
| `citrusVoronoi` | [`materials/lib/05_citrus.glsl`](materials/lib/05_citrus.glsl) | same |
| `noised` (value noise with analytic gradient) | `*/lib/00_common.glsl` | Inigo Quilez, ["Value noise derivatives"](https://iquilezles.org/articles/morenoise/) |
| `smin`, `smax` | `*/lib/00_common.glsl` | Inigo Quilez, ["Smooth minimum"](https://iquilezles.org/articles/smin/), quadratic form |
| `ropeCoil_smin`, `polish_smin`, `mudCrack_smin`, `mudCrack_smax`, `trimFacet_smax` | [`materials/lib/17_coiling.glsl`](materials/lib/17_coiling.glsl), [`sculpt/lib/02_polish.glsl`](sculpt/lib/02_polish.glsl), [`04_mudcrack.glsl`](sculpt/lib/04_mudcrack.glsl), [`14_trimfacet.glsl`](sculpt/lib/14_trimfacet.glsl) | same |
| `sdBox`, `sdCylinder` | `*/lib/00_common.glsl` | Inigo Quilez, ["Distance functions"](https://iquilezles.org/articles/distfunctions/) |
| `waxRunoffRoundCone` (exact round cone) | [`materials/lib/14_wax.glsl`](materials/lib/14_wax.glsl) | same; credited to "iq" in the file |
| `kelpEllipsoid` (ellipsoid bound), the 2D uneven capsule | [`materials/lib/12_kelp.glsl`](materials/lib/12_kelp.glsl) | Inigo Quilez, ["Ellipsoid SDF"](https://iquilezles.org/articles/ellipsoids/), ["2D distance functions"](https://iquilezles.org/articles/distfunctions2d/); credited to "iq" in the file |
| CIE 1931 colour-matching fit | [`materials/lib/06_thinfilm.glsl`](materials/lib/06_thinfilm.glsl), [`10_opal.glsl`](materials/lib/10_opal.glsl) | Chris Wyman, Peter-Pike Sloan, Peter Shirley, "Simple Analytic Approximations to the CIE XYZ Color Matching Functions", JCGT 2(2), 2013; cited in the files |

Related Hoskins hash variants also appear in every standalone terrain, leaf, fur and fibre shader. The terrain tone mapper uses Stephen Hill’s matrix-based fit. The fibre and leaf collections and fur 01–09 use Krzysztof Narkowicz’s five-coefficient curve. [Sources and notices](THIRD_PARTY_NOTICES.md)

The optimisation pass changed how `voronoi2` and `voronoi3` search their cells (inner shell first, pruned outer shell). The construction they compute is still the one credited above.

## Methods shared by several studies

| Method | Credit | File |
|---|---|---|
| `bias`, `gain` | Christophe Schlick, "Fast Alternatives to Perlin's Bias and Gain Functions", Graphics Gems IV, 1994 | `*/lib/00_common.glsl` |
| Value noise and fractal sum (`vnoise`, `fbm`) | Ken Perlin, 1985 and 2002 | `*/lib/00_common.glsl` |
| Cellular patterns | Georgy Voronoi, 1908; Steven Worley, "A Cellular Texture Basis Function", 1996 | several |
| Fibres as camera-facing ribbons over a supporting surface, never thinner than a pixel, lit at the curve's own points | Yuri Artiukh (akella), [Cocoon](https://akella.github.io/codevember-2026/20/), codevember 2026 day 20 ([notes](https://akella.github.io/codevember-2026/20/notes.html), [source](https://github.com/akella/codevember-2026/tree/main/20-cocoon)). Technique and look reference; cited in the files; no code, data or trained weights taken | `*/lib/00_fibre.glsl`, and the fibre parts of 01 feather, 02 brocade, 10 weave, 20 wrinkle |
| Single-fibre scattering lobes R, TT, TRT | Marschner, Jensen, Cammarano, Worley, Hanrahan, "Light Scattering from Human Hair Fibers", 2003 | `*/lib/00_fibre.glsl` |
| Pigment absorption from a target colour | Chiang, Bitterli, Tappan, Burley, "A Practical and Controllable Hair and Fur Model for Production Path Tracing", 2016 | `*/lib/00_fibre.glsl` |
| Curve interpolation | Edwin Catmull and Raphael Rom, 1974 | `*/lib/00_fibre.glsl`, `materials/lib/08_ferrofluid.glsl` |

## Material studies

"Shared layer" means `00_common.glsl` and, where the file uses it, `00_fibre.glsl`.

| Study | Method or model it implements | Look reference |
|---|---|---|
| [01 feather](materials/lib/01_feather.glsl) | Kajiya and Kay, "Rendering Fur with Three Dimensional Textures", 1989 (sheen); fibre layer after Cocoon (shared layer) | Cocoon and [Feather](https://akella.github.io/codevember-2026/12/real.html) by Yuri Artiukh; a jay covert |
| [02 brocade](materials/lib/02_brocade.glsl) | Schlick's Fresnel approximation, 1994 (gilt thread); fibre layer after Cocoon (shared layer) | Antique silk brocade |
| [04 jelly](materials/lib/04_jelly.glsl) | Beer–Lambert absorption; Fresnel reflectance; Henyey and Greenstein phase function, 1941 | A moulded jelly |
| [05 citrus](materials/lib/05_citrus.glsl) | Voronoi packing of juice sacs (see adapted code) | A cut grapefruit |
| [06 thinfilm](materials/lib/06_thinfilm.glsl) | Airy thin-film reflectance; Snell's law; Plateau's laws and the Young–Laplace relation for the bubble cluster; Wyman et al. colour fit | Soap bubbles |
| [07 endgrain](materials/lib/07_endgrain.glsl) | Kajiya–Kay lobe for the ray-cell sheen | Walnut end grain |
| [08 ferrofluid](materials/lib/08_ferrofluid.glsl) | The normal-field instability of Cowley and Rosensweig, 1967, as a pattern law, not a simulation; Catmull–Rom tables | A ferrofluid dish |
| [09 frost](materials/lib/09_frost.glsl) | Fresnel reflectance; nothing else found | Six-fold frost crystals |
| [10 opal](materials/lib/10_opal.glsl) | Bragg's law, first order; Snell and Fresnel; Wyman et al. colour fit; Voronoi domains | Precious opal |
| [11 honeycomb](materials/lib/11_honeycomb.glsl) | none found | Kraft-paper honeycomb |
| [12 kelp](materials/lib/12_kelp.glsl) | see adapted code | Bladderwrack |
| [13 coral](materials/lib/13_coral.glsl) | Golden-ratio spacing of corallites | Staghorn coral |
| [14 wax](materials/lib/14_wax.glsl) | see adapted code | A dipped candle |
| [15 leather](materials/lib/15_leather.glsl) | Voronoi grain; Kajiya–Kay style sheen | Saddle leather |
| [16 rosette](materials/lib/16_rosette.glsl) | Golden-angle phyllotaxis (Helmut Vogel, 1979) | Echeveria |
| [17 coiling](materials/lib/17_coiling.glsl) | Beer–Lambert absorption; see adapted code | Liquid rope coiling of syrup or honey |
| [18 dew](materials/lib/18_dew.glsl) | Young's contact angle; Young–Laplace drop profile, approximated; Fresnel | Droplets on a lotus leaf |
| [19 damascus](materials/lib/19_damascus.glsl) | none found | Twist Damascus steel |
| [20 gills](materials/lib/20_gills.glsl) | none found | An oyster mushroom cap |

## Sculpt studies

Several imitate a sculpting or procedural tool. The tool is a look reference only.

| Study | Method or model it implements | Look reference |
|---|---|---|
| [01 terrace](sculpt/lib/01_terrace.glsl) | none found | Houdini HeightField Terrace (SideFX); rice paddies |
| [02 polish](sculpt/lib/02_polish.glsl) | see adapted code | ZBrush hPolish and Flatten (Maxon); lapping |
| [03 crater](sculpt/lib/03_crater.glsl) | none found | Impact craters |
| [04 mudcrack](sculpt/lib/04_mudcrack.glsl) | Voronoi generations; see adapted code | Drying mud |
| [05 hammered](sculpt/lib/05_hammered.glsl) | none found | Planished sheet metal |
| [06 scales](sculpt/lib/06_scales.glsl) | none found | Reptile and fish scales |
| [07 knurl](sculpt/lib/07_knurl.glsl) | none found | Rolled knurling |
| [08 panels](sculpt/lib/08_panels.glsl) | none found | Hard-surface hull plating |
| [09 strata](sculpt/lib/09_strata.glsl) | none found | Sedimentary bedding |
| [10 weave](sculpt/lib/10_weave.glsl) | fibre layer after Cocoon (shared layer) | Raw denim |
| [11 claystrips](sculpt/lib/11_claystrips.glsl) | none found | ZBrush Clay Buildup (Maxon) |
| [12 facetnoise](sculpt/lib/12_facetnoise.glsl) | none found | Crumpled foil and paper |
| [13 chiseledge](sculpt/lib/13_chiseledge.glsl) | Hertzian cone fracture (Heinrich Hertz, 1881) as the shape of a spall | Tooled stone |
| [14 trimfacet](sculpt/lib/14_trimfacet.glsl) | Fibonacci sphere of cut directions; see adapted code | ZBrush Trim Dynamic (Maxon) |
| [15 fracture](sculpt/lib/15_fracture.glsl) | Voronoi cells | Houdini Voronoi Fracture (SideFX) |
| [16 damgroove](sculpt/lib/16_damgroove.glsl) | none found | ZBrush Dam Standard (Maxon) |
| [17 weldbead](sculpt/lib/17_weldbead.glsl) | none found | A fillet weld |
| [18 peellayer](sculpt/lib/18_peellayer.glsl) | none found | Paint failing over rust |
| [19 gyroidinfill](sculpt/lib/19_gyroidinfill.glsl) | The gyroid of Alan Schoen, 1970, in its usual trigonometric level-set approximation | FDM slicer output |
| [20 wrinkle](sculpt/lib/20_wrinkle.glsl) | fibre layer after Cocoon (shared layer) | Gathered satin |
| [21 selected-edge chamfer and fillet](sculpt/lib/21_edge_finish.glsl) | Two supporting planes and a tangent arc, with orthogonal three-face corner construction | Brass and steel gauge blocks |
| [22 local planar scrape](sculpt/lib/22_local_scrape.glsl) | Finite flat-ended cutter with a rounded shoulder | A dressed limestone blank |
| [23 profiled engraving](sculpt/lib/23_profile_engrave.glsl) | V-bit, ball-nose and flat-bottom cutter sweeps along a specified path | Engraved brass lettering |
| [24 outline emboss and deboss](sculpt/lib/24_outline_stamp.glsl) | Drafted signed-outline extrusion and subtraction on a supporting surface | A domed enamel seal |
| [25 stepped pocket and rebate](sculpt/lib/25_stepped_pocket.glsl) | Nested offset outlines and independently set cutting depths | A milled aluminium housing |
| [26 fitted inlay](sculpt/lib/26_fitted_inlay.glsl) | Matched cavity and insert with clearance, seating and material classification | Walnut and brass marquetry |
| [27 pinch and crease](sculpt/lib/27_pinch_crease.glsl) | Compact inverse coordinate warp with balanced transverse relief | Pinched modelling wax |
| [28 directional scallop gouge](sculpt/lib/28_scallop_gouge.glsl) | Circular tool nose and independent quintic entry and lift ramps | A gouged wooden tray |

The tool-study scenes are rendered from [the GLSL example](sculpt/examples/tool_studies.glsl). The example reuses the repository’s common noise and box distance helpers and study 16’s paths. Rounded corner and cutter sections in 21, 22 and 25 use the same box/cylinder distance construction credited to Inigo Quilez above. The closed-outline emboss was informed by the operation documented in the [Autodesk Fusion emboss reference](https://help.autodesk.com/cloudhelp/ENU/Fusion-Model/files/SLD-REF-EMBOSS.htm).

## Fur studies

All 10 standalone files under `fur/lib/` use Dave Hoskins' "Hash without Sine" ([Shadertoy 4djSRW](https://www.shadertoy.com/view/4djSRW)) for procedural hashing, Kajiya–Kay (1989) cylindrical diffuse/volumetric density concepts, Marschner et al. (2003) single-fibre R/TT/TRT lobes, and Chiang et al. (2016) pigment absorption mapping. Full citations and DOI links are in [fur/FUR_REPORT.md](fur/FUR_REPORT.md).

| Study | Method or model it implements | Look reference |
|---|---|---|
| [01 zebra flank](fur/lib/01_zebra_flank.glsl) | Continuous ray-stepped volumetric shell; follicle-root back-tracing; Marschner/Chiang lobes | Plains zebra (*Equus quagga*) mid-flank (Cobb & Cobb 2019; Caro 2016) |
| [02 rex rabbit flank](fur/lib/02_rex_rabbit_flank.glsl) | Upright plush volumetric pile; Worley/FBM micro-tuft sheen breakup | Rex rabbit (*Oryctolagus cuniculus*, *LIPH* coat; Diribarne et al. 2011, 2012) |
| [03 merino sheep fleece](fur/lib/03_merino_sheep_fleece.glsl) | 3D Voronoi polygonal staple columns; helical crimp micro-relief | Merino sheep (*Ovis aries*) mid-side fleece (Goldsworthy & Lang 1954; Chapman & Jackson 1972) |
| [04 red fox brush](fur/lib/04_red_fox_brush.glsl) | Dual-layer spine-aligned volumetric underfur + guard-hair envelope | Red fox (*Vulpes vulpes*) tail brush (Larivière & Pasitschniak-Arts 1996) |
| [05 lion mane](fur/lib/05_lion_mane.glsl) | Open-perimeter 3D curved tapered locks with gravity droop | African lion (*Panthera leo*) mane (West & Packer 2002) |
| [06 musk ox skirt](fur/lib/06_musk_ox_skirt.glsl) | Bimodal qiviut under-dome + vertically hanging guard-hair curtain | Musk ox (*Ovibos moschatus*) flank skirt (Flood et al. 1989) |
| [07 wild boar shoulder](fur/lib/07_wild_boar_shoulder.glsl) | Hybrid skin SDF + analytic curved tapered bristle capsules in follicular triads | Wild boar (*Sus scrofa*) shoulder coat |
| [08 sea otter coat](fur/lib/08_sea_otter_coat.glsl) | Continuous ultra-dense pelage with independent wetted clumping and surface wetness | California sea otter (*Enhydra lutris*) pelage (Williams et al. 1992; Kenyon 1969) |
| [09 polar bear coat](fur/lib/09_polar_bear_coat.glsl) | Layered volumetric coat + Yan et al. (2015) medullated scattering approximation | Polar bear (*Ursus maritimus*) coat (Koon 1998; Cui et al. 2018) |
| [10 porcupine quills & fur](fur/lib/10_porcupine_quills_fur.glsl) | Exact depth-sorted analytic tapered quill shafts + volumetric wool/guard-hair bed | North American porcupine (*Erethizon dorsatum*; Woods 1973; Cho et al. 2012) |

## Fibre studies

All 10 standalone files under `fibres/lib/` use Dave Hoskins' "Hash without Sine" ([Shadertoy 4djSRW](https://www.shadertoy.com/view/4djSRW)) for hashing. They implement Marschner et al. (2003) R/TT/TRT single-fibre lobes (with Chiang et al. 2016 roughness conventions) or Kajiya–Kay (1989) anisotropic highlights, plus ACES filmic tone mapping (Narkowicz fit). Two techniques come from Yuri Artiukh's [Cocoon](https://akella.github.io/codevember-2026/20/) ([notes](https://akella.github.io/codevember-2026/20/notes.html)): fibres never drawn thinner than a pixel, with opacity scaled instead, and outside and inside light kept separate until composited. Cocoon is a technique and look reference only; no code, data or trained weights were taken. Approximations, QA and limitations are in [fibres/README.md](fibres/README.md).

| Study | Method or model it implements | Look or physical reference |
|---|---|---|
| [01 milkweed seed](fibres/lib/01_milkweed_seed.glsl) | Tapered Bézier filaments in phyllotaxis; R/TT/TRT with boosted TT for the hollow lumen | Milkweed (*Asclepias syriaca*) coma; Yan et al. 2015 (medullated fibre scattering); Cummins et al. 2018 (pappus flight) |
| [02 spider web dew](fibres/lib/02_spider_web_dew.glsl) | Catenary capture spiral; ray–ellipsoid droplets with Snell/Fresnel and an analytic caustic lobe | Orb-weaver web; Zheng et al. 2010; Vollrath & Porter 2006; Hecht, *Optics* |
| [03 silk membrane](fibres/lib/03_silk_membrane.glsl) | Crossed strand fields with Beer–Lambert optical depth and a Henyey–Greenstein forward lobe | Henyey & Greenstein 1941; Aliaga et al. 2017; Khungurn et al. 2015 |
| [04 torn paper edge](fibres/lib/04_torn_paper_edge.glsl) | Two-ply torn bevel SDF; thickness-driven warm transmission; rooted cellulose fibrils | Kubelka & Munk 1931; Donner & Jensen 2005; Niskanen, *Paper Physics* |
| [05 glass-fibre bundle](fibres/lib/05_glass_fibre_bundle.glsl) | Cubic-Bézier fibres; analytic TIR end light, curvature-scaled bend leakage, NA-shaped exit | Snyder & Love, *Optical Waveguide Theory* 1983; Hecht, *Optics* |
| [06 copper wire wool](fibres/lib/06_copper_wire_wool.glsl) | Rotated curled wire shells; conductor Fresnel with anisotropic GGX | Johnson & Christy 1972 (Cu optical constants); Gulbrandsen 2014; Walter et al. 2007 |
| [07 carbon-fibre tow](fibres/lib/07_carbon_fibre_tow.glsl) | Twisted, splayed sub-bundle ribbon SDF; longitudinal Gaussian sheen | Kajiya & Kay 1989; Aliaga et al. 2017; Palik, *Handbook of Optical Constants* (graphite) |
| [08 dry grass awns](fibres/lib/08_dry_grass_awns.glsl) | Geniculate awn curves rooted in spikelet lemmas; waxy cuticle R + TT | Elbaum et al. 2007 (wheat awns) |
| [09 hemp rope end](fibres/lib/09_hemp_rope_end.glsl) | 3-level strand/yarn/fibre helices with C2 twist relaxation | Costello, *Theory of Wire Rope* 1997; Hearle, Grosberg & Backer 1969; Sadeghi et al. 2013 |
| [10 hyphal mat](fibres/lib/10_hyphal_mat.glsl) | Smooth-min capsule network in strata; brightfield Beer–Lambert transmission | Fricker et al. 2017 (mycelial networks); Bartnicki-Garcia 2002 (hyphal tip); Inigo Quilez, ["Smooth minimum"](https://iquilezles.org/articles/smin/) |

## Leaf studies

The ten previews are renders of the linked shaders, not photographs. The shaders use Dave Hoskins’ [Hash without Sine](https://www.shadertoy.com/view/4djSRW) for procedural variation and Krzysztof Narkowicz’s [ACES filmic fit](https://knarkowicz.wordpress.com/2016/01/06/aces-filmic-tone-mapping-curve/) for display. Shared lighting methods include GGX highlights, Schlick’s Fresnel approximation and Beer–Lambert attenuation through an estimated blade thickness.

| Study | Botanical reference | Structure represented |
|---|---|---|
| [Ginkgo](leaves/lib/01_ginkgo.glsl) | *Ginkgo biloba* | Split fan with repeatedly forked veins |
| [Japanese maple](leaves/lib/02_japanese_maple.glsl) | *Acer palmatum* | Seven serrated lobes radiating from a basal hub |
| [English oak](leaves/lib/03_english_oak.glsl) | *Quercus robur* | Rounded lobes supplied by lateral veins |
| [Monstera](leaves/lib/04_monstera.glsl) | *Monstera deliciosa* | Enclosed windows and open marginal splits |
| [Lotus](leaves/lib/05_lotus.glsl) | *Nelumbo nucifera* | Waxy shield with radial ribs and a central stalk |
| [Southern magnolia](leaves/lib/06_southern_magnolia.glsl) | *Magnolia grandiflora* | Glossy upper blade and rusty matte underside |
| [Fern frond](leaves/lib/07_fern_frond.glsl) | *Polystichum* and *Dryopteris* frond forms | Staggered pinnae along a tapering rachis |
| [Olive](leaves/lib/08_olive.glsl) | *Olea europaea* | Rolled margins and a pale underside |
| [Pine fascicle](leaves/lib/09_pine_fascicle.glsl) | Five-needle pines (*Pinus*) | Five tapered needles emerging from one sheath |
| [Grass blade](leaves/lib/10_grass_blade.glsl) | Grass family (Poaceae) | Folded keel, parallel veins and a split tip |

The ginkgo wind study draws on wind-tunnel studies by Tadrist and colleagues and broad-leaf drag measurements by Steven Vogel. The GLSL deformation and timing were developed for this study. [Research references and implementation details](leaves/GINKGO_WIND.md)

Corrections are welcome: open an issue naming the file and the source.

## Terrain studies

### Field references for Series I and II

The development notes identify seven studies whose landforms or vegetation patterns draw on the following field references. All render geometry is procedural.

| Study | Feature informed by the source | Field reference |
| --- | --- | --- |
| [01 glacial trough](terrain/lib/01_glacial_trough.glsl) | Separate profiles for the main trough and hanging tributary | [NPS glacial-valley account](https://www.nps.gov/articles/ushapedvalleysfjordshangingvalleys.htm) |
| [02 dune sea](terrain/lib/02_dune_sea.glsl) | Asymmetric dune cross-section | [NPS geological glossary](https://www.nps.gov/subjects/geology/gri-glossary-of-geologic-terms.htm) |
| [08 tidal marsh](terrain/lib/08_tidal_marsh.glsl) | Vegetation zones set by flooding elevation | [NOAA salt-marsh and tidal-creek guide](https://repository.library.noaa.gov/view/noaa/42007/noaa_42007_DS1.pdf) |
| [10 polygon tundra](terrain/lib/10_polygon_tundra.glsl) | Raised polygon rim around a ponded centre | [NSIDC low-centre polygon description](https://nsidc.org/learn/cryosphere-glossary/low-center-polygon) |
| [13 scoria breach](terrain/lib/13_scoria_breach.glsl) | Cinder-cone slope and breached rim | [NPS cinder-cone description](https://www.nps.gov/articles/000/cinder-cones.htm) |
| [14 reef pass](terrain/lib/14_reef_pass.glsl) | Atoll ring, lagoon and shelf | [reef types](https://oceanservice.noaa.gov/education/tutorial_corals/coral04_reefs.html) |
| [18 sulfide vents](terrain/lib/18_sulfide_vents.glsl) | Mineral chimneys and particle-bearing discharge | [hydrothermal vent overview](https://oceanservice.noaa.gov/facts/vents.html) |

The original development session also consulted the National Park Service’s [Yellowstone hydrothermal features](https://www.nps.gov/yell/learn/nature/hydrothermal-features.htm) when checking the depositional setting for [17 sinter steps](terrain/lib/17_sinter_steps.glsl). Its glacial-trough research also cited the NPS [Yosemite geology overview](https://www.nps.gov/yose/learn/nature/geology.htm).

For 11 (impact crater) and 20 (avalanche runout), the session attempted to retrieve a NASA Meteor Crater article and a USGS fact sheet. Those requests returned a general landing page and an empty response, respectively. A specific field source could not be established for those two studies or for 03–07, 09, 12, 15–16 and 19.

### Photographic references for Series III

The seasonal terrain studies used these photographs for visual comparison. Each link opens the original file record and its attribution details.

| Study | Photographic reference | Credited creator or organization |
| --- | --- | --- |
| [21 chalk coombes](terrain/lib/21_chalk_coombes.glsl) | [Devil's Dyke, view towards Newtimber Hill](https://commons.wikimedia.org/wiki/File:Devil%27s_Dyke%2C_view_towards_Newtimber_Hill.jpg) | AndyScott |
| [22 prairie potholes](terrain/lib/22_prairie_potholes.glsl) | [Prairie Pothole Landscape South Dakota - 53106527617](https://commons.wikimedia.org/wiki/File:Prairie_Pothole_Landscape_South_Dakota_-_53106527617.jpg) | USFWS Mountain-Prairie |
| [23 redwood ravine](terrain/lib/23_redwood_ravine.glsl) | [US 199 Redwood Highway](https://commons.wikimedia.org/wiki/File:US_199_Redwood_Highway.jpg) | Acroterion |
| [24 tepui cloud forest](terrain/lib/24_tepui_cloud_forest.glsl) | [Roraima3 (79)](https://commons.wikimedia.org/wiki/File:Roraima3_%2879%29.JPG) | Paolo Costa Baldi |
| [25 lateritic savanna](terrain/lib/25_lateritic_savanna.glsl) | [Serengeti-Landscape-2012](https://commons.wikimedia.org/wiki/File:Serengeti-Landscape-2012.JPG) | Bjørn Christian Tørrissen |
| [26 autumn drumlins](terrain/lib/26_autumn_drumlins.glsl) | [Puerto Williams, Chili](https://commons.wikimedia.org/wiki/File:Puerto_Williams%2C_Chili.JPG) | M.P. Tillema |
| [27 birch peat upland](terrain/lib/27_birch_peat_upland.glsl) | [Peatcuttingulsta](https://commons.wikimedia.org/wiki/File:Peatcuttingulsta.jpg) | Mike Pennington |
| [28 corniced ridge](terrain/lib/28_corniced_ridge.glsl) | [Mount Windsor Cornice2](https://commons.wikimedia.org/wiki/File:Mount_Windsor_Cornice2.jpg) | Tim Gage |
| [29 spruce ice lake](terrain/lib/29_spruce_ice_lake.glsl) | [Aebnistettenflue entlebuch 03](https://commons.wikimedia.org/wiki/File:Aebnistettenflue_entlebuch_03.JPG) | Simon Koopmann |
| [30 pressure ice](terrain/lib/30_pressure_ice.glsl) | [Ridge MOSAiC](https://commons.wikimedia.org/wiki/File:Ridge_MOSAiC.jpg) | Evgenii Salganik |

The series also used three photographs to compare tree stands and foliage.

- Markus Säynevirta, [autumn foliage in Heinola](https://commons.wikimedia.org/wiki/File:Autumn_colours_in_Heinola%2C_Finland_%28October_2018%29.jpg).
- Ximonic, Simo Räsänen, [boreal lake and snowy relief](https://commons.wikimedia.org/wiki/File:Skjomtinden_%26_Kongsbakktinden_from_Bogen%2C_2010_September.JPG).
- kallerna, [mountain birch at Saana](https://commons.wikimedia.org/wiki/File:Betula_pubescens_subsp._tortuosa_Saana.jpg).

The moving ginkgo droplet reuses the profile and Fresnel functions from this repository’s [sessile dew study](materials/lib/18_dew.glsl). The hemp and birch integrations use the existing [wind model and its references](leaves/GINKGO_WIND.md). The cylindrical chart, coating operator and verification specimens were developed for this repository.

## Volume and interface studies

The procedural scenes, boundary queries, density fields, lighting setups and GPU programs were written for this collection. The transport equations follow Pharr, Jakob and Humphreys. The two-pass caustic estimator draws on Henrik Wann Jensen’s photon-density estimation work. The wetting profile uses the linearized wall-meniscus model described by John W. M. Bush. Scene previews were rendered from the GLSL. [Volume research](volumes/README.md) · [Interface research](interfaces/README.md)

Studies 11–20 extend the volume collection with RGB extinction, emission and a bounded second scattering integral. The shared glass renderer follows the first reflected branch at each split using the same dielectric transport references.

Volume experiments 21–40 use newly written scenes and rendered previews. The water-droplet phase tables were generated with Scott Prahl’s miepython 3.0.2. The milk study implements the dipole approximation of Jensen, Marschner, Levoy and Hanrahan. [Methods, parameters and observational credits](volumes/README.md#models-source-data-and-checks)

## Mechanical parts, construction, textiles and wear

The study subjects came from the first 50 rows of the project’s `glsl-study-union.csv`. The 50 fragment shaders use original procedural geometry, patterns and shading. The gallery images are WebGL2 renders of those shaders with only `uResolution` set. The [subject references](README.md#references) provide further reading on the physical features depicted.

## Liquid behavior, snow and ice, plant and animal structures, and additional wear studies

Rows 51–100 of the same list supplied seven more wear studies, 15 liquid studies, 11 snow and ice studies, 15 plant studies and two animal surface studies. Each uses original procedural geometry and shading. The previews show the default WebGL2 frame, with time and any optional controls at zero. The README's [subject references](README.md#references) include field observations and research on the forms depicted.

## Study reference index

The following sources informed the forms, construction details, material appearance and motion of studies 1–100. The shaders generate their geometry, surface patterns and previews procedurally.

### Mechanical parts

| Study | Visual and technical references |
| --- | --- |
| [Mating screw threads](mechanical/lib/01_mating_screw_threads.glsl) | [Thomson lead screws](https://www.thomsonlinear.com/downloads/screws/Lead_Screws_cten.pdf) |
| [Involute gear pair](mechanical/lib/02_involute_gear_pair.glsl) | [KHK gear fundamentals](https://khkgears.net/wp-content/uploads/2015/10/gearabc_a1.pdf) |
| [Ratchet and pawl](mechanical/lib/03_ratchet_and_pawl.glsl) | [507 Mechanical Movements, movement 225](https://507movements.com/mm_225.html) |
| [Roller-chain links](mechanical/lib/04_roller_chain_links.glsl) | [Tsubaki roller-chain guide](https://tsubaki.eu/assets/Installation%20and%20Maintenance%20Guide_ENG%20logo.pdf) |
| [Toothed timing belt](mechanical/lib/05_toothed_timing_belt.glsl) | [Gates PowerGrip drive design manual](https://www.gates.com/content/dam/documents-library/catalogs/powergrip-gt3-drive-design-manual-en.pdf) |
| [Closed-end compression spring](mechanical/lib/06_closed_end_compression_spring.glsl) | [Lee Spring heavy-duty series](https://www.leespring.com/learn-about-heavy-duty-springs) · [end grinding](https://www.leespring.com/squareness-parallelism-grinding) |
| [Caged ball bearing](mechanical/lib/07_caged_ball_bearing.glsl) | [NSK deep-groove bearings](https://www.nsk.com/content/dam/nsk/am/en_us/documents/bearings-americas/Deep-Groove-Ball-Bearings.pdf) · [SKF riveted cages](https://cdn.skfmediahub.skf.com/api/public/0901d196802809de/pdf_preview_medium/0901d196802809de_pdf_preview_medium.pdf) |
| [Universal joint](mechanical/lib/08_universal_joint.glsl) | [Spicer U-joint identification drawings](https://spicerparts.com/resources/measuring-u-joints) |
| [Telescoping tube with collar](mechanical/lib/09_telescoping_tube_with_collar.glsl) | [DragonPlate telescoping collet](https://dragonplate.com/telescoping-collet-set-connects-10-id-to-1125-id) |
| [Cam and follower](mechanical/lib/10_cam_and_follower.glsl) | [THK cam followers](https://www.thk.com/us/en/products/other_rotary_guides/cam_follower/) |
| [Interleaved hinge knuckles](mechanical/lib/11_interleaved_hinge_knuckles.glsl) | [Hinge fittings](https://www.simonswerk.com/en/service/technical-information/fitting-features) |

### Construction, joinery and masonry

| Study | Visual and technical references |
| --- | --- |
| [Dovetail joint](construction/lib/01_dovetail_joint.glsl) | [Center for Furniture Craftsmanship demonstration](https://www.rockler.com/learn/how-to-hand-cut-through-dovetails-video-by-cfc) |
| [Mortise and tenon](construction/lib/02_mortise_and_tenon.glsl) | [Mortise and tenon](https://woodworkersinstitute.com/mortise-and-tenon-joint/) · [Drawboring](https://woodworkersinstitute.com/drawbore-mortise-and-tenons/) |
| [Scarf joint](construction/lib/03_scarf_joint.glsl) | [Stop-splayed tabled scarf](https://timberframehq.com/stop-splayed-tabled-scarf/) |
| [Tongue-and-groove boards](construction/lib/04_tongue_and_groove_boards.glsl) | [Tongue-and-groove joint](https://woodworkersinstitute.com/tongue-and-groove-joint/) |
| [Exposed plywood plies](construction/lib/05_exposed_plywood_plies.glsl) | [Artek bent plywood](https://www.artek.fi/en/products/armchair-42) · [Cross-grain construction](https://woodworkersinstitute.com/the-mechanics-of-joinery-part-one/) |
| [Lapped corrugated sheet](construction/lib/06_lapped_corrugated_sheet.glsl) | [CUSTOM ORB installation guide](https://cdn.dcs.lysaght.com/download/custom-orb-and-custom-blue-orb-brochure) |
| [Standing-seam metal fold](construction/lib/07_standing_seam_metal_fold.glsl) | [Double lock on a nail base](https://www.vmzinc.com/en-us/standing-seam-on-a-nail-base) · [Technical drawings](https://www.vmzinc.com/en-us/technical-support/technical-drawings) |
| [Brick bond with recessed mortar, including Flemish bond](construction/lib/08_flemish_brick_bond.glsl) | [Bonds and Patterns in Brickwork](https://www.gobrick.com/media/file/30-bonds-and-patterns-in-brickwork.pdf) |
| [Wedge-shaped arch stones](construction/lib/09_wedge_shaped_arch_stones.glsl) | [Masonry arches](https://www.gobrick.com/media/file/31-brick-masonry-arches.pdf) |
| [Overlapping slate shingles](construction/lib/10_overlapping_slate_shingles.glsl) | [CUPA PIZARRAS](https://www.cupapizarras.com/int/natural-slate-roofing/slates/cupa2/) |
| [Lead strips joining stained glass](construction/lib/11_lead_strips_joining_stained_glass.glsl) | [Victoria and Albert Museum](https://www.vam.ac.uk/articles/stained-glass-an-introduction) |
| [Dry-stone wall](construction/lib/12_dry_stone_wall.glsl) | [The Stone Trust](https://thestonetrust.org/resource-information/how-to/) |
| [Clay roof tiles](construction/lib/13_clay_roof_tiles.glsl) | [Ludowici installation manual](https://ludowici.com/wp-content/uploads/LRT-435-Ludowici-Barrel-Tile-Installation-Manual.pdf) |
| [Cobblestones](construction/lib/14_cobblestones.glsl) | [CED Stone](https://www.cedstone.co.uk/landscape/product-range/setts-italian-porphyry) |
| [Glass curtain wall](construction/lib/15_glass_curtain_wall.glsl) | [Kawneer 1600 SS](https://www.kawneer.com/products/curtain-wall/1600-ss-curtain-wall-system/) |

### Textiles

| Study | Visual and technical references |
| --- | --- |
| [Stockinette knit loops](textiles/lib/01_stockinette_knit_loops.glsl) | [Craft Yarn Council](https://www.craftyarncouncil.com/files/DiscoverPDFs/017_KStSt.pdf) |
| [Cable-knit crossings](textiles/lib/02_cable_knit_crossings.glsl) | [Knit Picks](https://blog.knitpicks.com/podcast-283-cable-couture/) |
| [Crochet chain](textiles/lib/03_crochet_chain.glsl) | [MIT Center for Bits and Atoms](https://akaspar.pages.cba.mit.edu/textiles-recitation/background.html) |
| [Bobbin-lace junctions](textiles/lib/04_bobbin_lace_junctions.glsl) | [Metropolitan Museum of Art](https://www.metmuseum.org/perspectives/gertrude-whiting-bobbin-lace-sampler) |
| [Terry-cloth loop pile](textiles/lib/05_terry_cloth_loop_pile.glsl) | [CottonWorks](https://cottonworks.com/encyclopedia-item/pile-fabric/) |
| [Satin-stitch embroidery following a contour](textiles/lib/06_satin_stitch_embroidery_following_a_contour.glsl) | [Royal School of Needlework](https://rsnstitchbank.org/stitch/turned-satin-stitch) |
| [Zipper teeth and slider](textiles/lib/07_zipper_teeth_and_slider.glsl) | [YKK’s construction diagrams](https://www.ykk.com/english/ykk/tech/01.html) |
| [Two-thread lockstitch seam](textiles/lib/08_two_thread_lockstitch_seam.glsl) | [American & Efird’s seam guide](https://www.amefird.com/wp-content/uploads/2010/01/seam_quality_defects.pdf) |
| [Quilted batting between stitches](textiles/lib/09_quilted_batting_between_stitches.glsl) | [The Quilters’ Guild](https://www.quiltersguild.org.uk/pages/quilt-making-faq/layering-your-quilt) |
| [Woven selvedge](textiles/lib/10_woven_selvedge.glsl) | [Canadian Conservation Institute’s illustrated textile guide](https://www.canada.ca/en/conservation-institute/services/preventive-conservation-guidelines-collections/textiles-costumes.html) |
| [Unraveling knit with a dropped stitch](textiles/lib/11_unraveling_knit_with_a_dropped_stitch.glsl) | [Brooklyn Tweed’s dropped-stitch demonstration](https://brooklyntweed.com/pages/how-to-knit-dropped-stitch-video-tutorial) |
| [Velvet](textiles/lib/12_velvet.glsl) | [Kvadrat’s velours handling notes](https://www.kvadrat.dk/en/products/upholstery/8076-byram) |
| [Corduroy](textiles/lib/13_corduroy.glsl) | [CottonWorks](https://cottonworks.com/encyclopedia-item/corduroy/) |
| [Chainmail](textiles/lib/14_chainmail.glsl) | [Metropolitan Museum’s Mamluk or Ottoman mail shirt](https://resources.metmuseum.org/resources/metpublications/pdf/Islamic_Arms_and_Armor_in_The_Metropolitan_Museum_of_Art.pdf) |
| [Sequins](textiles/lib/15_sequins.glsl) | [Royal School of Needlework](https://rsnstitchbank.org/ajax/modal_stitchbasic/spangles-held-on-with-purls-goldwork) |

### Wear, deposits and ageing

| Study | Visual and technical references |
| --- | --- |
| [Directional scuff scratches](wear/lib/01_directional_scuff_scratches.glsl) | [Single-grit SEM and cross sections](https://scienceofsharp.com/2019/10/02/grit-scratches-and-sub-surface-damage-part-1/) |
| [Contact wear on handled high spots](wear/lib/02_contact_wear_on_handled_high_spots.glsl) | [Canadian Conservation Institute](https://www.canada.ca/en/conservation-institute/services/conservation-preservation-publications/canadian-conservation-institute-notes/care--brass-copper.html) |
| [Fretting marks around a joint](wear/lib/03_fretting_marks_around_a_joint.glsl) | [SKF bearing failure guide, pp. 71–72](https://cdn.skfmediahub.skf.com/api/public/093168a92d25cc46/pdf_preview_medium/14219_3_EN_-_Bearing_failures_LOW_pdf_preview_medium.pdf) |
| [Pitting corrosion](wear/lib/04_pitting_corrosion.glsl) | [AMPP’s description of localized cavities](https://www.ampp.org/technical-research/impact/corrosion-basics/group-1/eight-forms-of-corrosion) |
| [Copper verdigris runoff](wear/lib/05_copper_verdigris_runoff.glsl) | [Copper Development Association](https://archive.copper.org/applications/architecture/water_runoff_overview.php) |
| [Salt efflorescence on masonry](wear/lib/06_salt_efflorescence_on_masonry.glsl) | [Brick Industry Association Technical Note 23A](https://www.gobrick.com/media/file/23a-tn23a.pdf) |
| [Hard-water rings](wear/lib/07_hard_water_rings.glsl) | [Experimental tap-water deposits](https://pubs.rsc.org/en/content/articlehtml/2020/an/c9an01624d) |
| [Greasy fingerprint ridges](wear/lib/08_greasy_fingerprint_ridges.glsl) | [NIST friction-ridge feature guidance](https://nvlpubs.nist.gov/nistpubs/specialpublications/nist.sp.1151.pdf) |
| [Rain-cleaned tracks through dust](wear/lib/09_rain_cleaned_tracks_through_dust.glsl) | [Rolling-drop dust-removal experiments](https://pmc.ncbi.nlm.nih.gov/articles/PMC9060284/) |
| [Soot spreading above a vent](wear/lib/10_soot_spreading_above_a_vent.glsl) | [Building Science Corporation, *Up in Smoke*](https://buildingscience.com/sites/default/files/document/bsi-114_up_in_smoke_c.pdf) |
| [Lint trapped along a seam](wear/lib/11_lint_trapped_along_a_seam.glsl) | [CottonWorks, *Understanding and Overcoming Pilling*](https://cottonworks.com/wp-content/uploads/2021/08/Fabric-Defects-101-Understanding-Overcoming-Pilling.pdf) |
| [Rust spread](wear/lib/12_rust_spread.glsl) | [Canadian Conservation Institute, *Caring for metal objects*](https://www.canada.ca/en/conservation-institute/services/preventive-conservation/guidelines/metal-objects.html) |
| [Lichen growth](wear/lib/13_lichen_growth.glsl) | [New Zealand Plant Conservation Network field photographs and species account](https://www.nzpcn.org.nz/site/assets/files/0/57/703/rhizocarpon-geographicum-subsp-geographicum.pdf) |
| [Melting](wear/lib/14_melting.glsl) | [Oregon State University’s ice experiments](https://news.oregonstate.edu/news/bursting-air-bubbles-may-play-key-role-how-glacier-ice-melts-oregon-state-research-suggests) |
| [Charring front](wear/lib/15_charring_front.glsl) | [USDA Forest Products Laboratory, chapter 5](https://www.fpl.fs.usda.gov/documnts/fplgtr/fpl_gtr299.pdf) |
| [Water staining](wear/lib/16_water_staining.glsl) | [Hillingdon’s damp fact sheet](https://www.hillingdon.gov.uk/media/11849/Mould-and-moisture-factfile/pdf/1214265_Condensation_and_damp_leaflet_WEB.pdf) |

### Liquid behavior and water surfaces

| Study | Visual and technical references |
| --- | --- |
| [Impact splash crown](liquids/lib/01_impact_splash_crown.glsl) | [APS Gallery of Fluid Motion, *Anatomy of a Crown Splash*](https://assets.gfm.aps.org/64ff2e12199e4c1bbe72580c/poster/original/GFM_2023.pdf) |
| [Expanding capillary-wave packet](liquids/lib/02_expanding_capillary_wave_packet.glsl) | [Bacot et al., water-bath experiment](https://blog.espci.fr/aeddi/files/2014/06/1510.01277.pdf) |
| [Coalescing droplet neck](liquids/lib/03_coalescing_droplet_neck.glsl) | [Hernández-Sánchez et al., side-view experiments](https://ris.utwente.nl/ws/files/6663069/PRL109_2012_e184502.pdf) |
| [Rivulet splitting around an obstacle](liquids/lib/04_rivulet_splitting_around_an_obstacle.glsl) | [Daerr’s wetting experiments](https://labo.msc.u-paris.fr/~daerr/research/wetting.html) |
| [Pinned drop slipping down a surface](liquids/lib/05_pinned_drop_slipping_down_a_surface.glsl) | [Daerr’s drop and leaf photographs](https://labo.msc.u-paris.fr/~daerr/research/wetting.html) · [Sliding-drop measurements](https://www.cambridge.org/core/journals/journal-of-fluid-mechanics/article/abs/shape-and-motion-of-drops-sliding-down-an-inclined-plane/7AEF7AF42BC3311BB42A193FE6F44FE5) |
| [Capillary bridge between solids](liquids/lib/06_capillary_bridge_between_solids.glsl) | [Boston University Fluid Lab, figure 1](https://www.bu.edu/fluidlab/files/2016/01/Asymmetric-capillary-bridges-between-contacting-spheres.pdf) |
| [Kelvin ship wake behind a moving point](liquids/lib/07_kelvin_ship_wake_behind_a_moving_point.glsl) | [NUS Centre for Remote Imaging](https://crisp.nus.edu.sg/~research/shipwakes/shipwakes.htm) |
| [Shoreline swash and retreat](liquids/lib/08_shoreline_swash_and_retreat.glsl) | [USGS Sand Key CoastCam](https://www.usgs.gov/data/usgs-coastcam-sand-key-florida-timestack-imagery-and-coordinate-data) |
| [Circular hydraulic jump](liquids/lib/09_circular_hydraulic_jump.glsl) | [APS hydraulic-jump experiment](https://engage.aps.org/dfd/resources/virtual-pressroom/2010-pressroom/2010-image-gallery/image-descriptions-2010) |
| [Liquid sheet breaking into ligaments](liquids/lib/10_liquid_sheet_breaking_into_ligaments.glsl) | [APS impinging-jet imagery](https://engage.aps.org/dfd/resources/virtual-pressroom/2014-pressroom/2014-image-gallery/image-descriptions-2014) · [NASA impingement diagram](https://ntrs.nasa.gov/api/citations/19950017225/downloads/19950017225.pdf) |
| [Draining vortex funnel](liquids/lib/11_draining_vortex_funnel.glsl) | [DTU vortex experiments](https://physics.dtu.dk/research/sections/fluids/research-groups/complex-motion-in-fluids/research/instabilities) |
| [Deep-water swell](liquids/lib/12_deep_water_swell.glsl) | [Woods Hole Oceanographic Institution](https://www.whoi.edu/ocean-learning-hub/ocean-facts/what-causes-ocean-waves/) |
| [Shore break](liquids/lib/13_shore_break.glsl) | [Duncan’s breaker profiles](https://gfm.aps.org/meetings/dfd-2023/6511c170199e4c13335f635a) · [Plunging-breaker sequence](https://www.cambridge.org/core/journals/journal-of-fluid-mechanics/article/plunging-breakers-part-2-droplet-generation/81DF5A0E35A738127B5F4FB7413F126C) |
| [Rain rings on a pond](liquids/lib/14_rain_rings_on_a_pond.glsl) | [Liu et al., figures 5–6](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1002/2015JC010975) |
| [River riffle over cobbles](liquids/lib/15_river_riffle_over_cobbles.glsl) | [River Habitat Survey field manual, section C](https://www.riverhabitatsurvey.org/RHSfiles/RHSmanual/SectionCRifflesPoolsPointBars.html) |

### Snow and ice formations

| Study | Visual and technical references |
| --- | --- |
| [Ribbed icicle growth](ice/lib/01_ribbed_icicle_growth.glsl) | [Chen and Morris, figure 1](https://www.physics.utoronto.ca/nonlinear/preprints/CM13.pdf) · [University of Toronto Icicle Atlas](https://www.physics.utoronto.ca/Icicle_Atlas/) |
| [Windward rime accretion](ice/lib/02_windward_rime_accretion.glsl) | [Podolskiy et al., figure 1](https://doi.org/10.1029/2011JD017042) |
| [Clear glaze around a wire](ice/lib/03_clear_glaze_around_a_wire.glsl) | [NASA, figure 8](https://ntrs.nasa.gov/api/citations/19840012422/downloads/19840012422.pdf) |
| [Needle ice lifting soil](ice/lib/04_needle_ice_lifting_soil.glsl) | [HopsonRoad, original field photograph](https://commons.wikimedia.org/wiki/File:Anatomy_of_a_Frost_Heave-Numbered.jpg) |
| [Buried ice lenses](ice/lib/05_buried_ice_lenses.glsl) | [Rempel, Wettlaufer and Worster, figure 2](https://pages.uoregon.edu/rempel/jfm04re.pdf) |
| [Pancake ice with raised rims](ice/lib/06_pancake_ice_with_raised_rims.glsl) | [Mario Hoppmann, EGU Imaggeo](https://imaggeo.egu.eu/view/3991/) |
| [Snowmelt sun cups](ice/lib/07_snowmelt_sun_cups.glsl) | [Betterton, figure 2 and discussion of surface dirt](https://arxiv.org/abs/physics/0007099) |
| [Penitente spikes](ice/lib/08_penitente_spikes.glsl) | [Babak Tafreshi, ESO](https://www.hq.eso.org/public/images/uhd_01_aec_166/) |
| [Refrozen granular crust](ice/lib/09_refrozen_granular_crust.glsl) | [Avalanche.org melt-freeze crust field examples](https://avalanche.org/avalanche-encyclopedia/snowpack/snow-metamorphism/melt-freeze-processes/melt-freeze-crust/) |
| [Compressed footprint with displaced snow](ice/lib/10_compressed_footprint_with_displaced_snow.glsl) | [Floyer and Jamieson’s snow penetration experiments](https://arc.lib.montana.edu/snow-science/objects/issw-2006-555-561.pdf) |
| [Meltwater channels incised into ice](ice/lib/11_meltwater_channels_incised_into_ice.glsl) | [Gleason et al.’s Greenland field measurements](https://pubs.usgs.gov/publication/70170667) |

### Plant structures

| Study | Visual and technical references |
| --- | --- |
| [Bark lenticels](plants/lib/01_bark_lenticels.glsl) | [University of Florida IFAS field guide](https://ask.ifas.ufl.edu/publication/FR296/pdf) |
| [Overlapping bud scales](plants/lib/02_overlapping_bud_scales.glsl) | [Virginia Tech horsechestnut field sheet](https://web.uri.edu/wp-content/uploads/sites/2078/Aesculus-hippocastanum.pdf) |
| [Pine cone opening with scale angle](plants/lib/03_pine_cone_opening_with_scale_angle.glsl) | [Eger et al., especially Figure 1](https://advanced.onlinelibrary.wiley.com/doi/10.1002/advs.202200458) |
| [Tendril coiling around a support](plants/lib/04_tendril_coiling_around_a_support.glsl) | [Harvard’s cucumber tendril observations](https://seas.harvard.edu/news/uncoiling-cucumbers-enigma) |
| [Buttress-root flare](plants/lib/05_buttress_root_flare.glsl) | [rainforest buttress loading experiments](https://www.cambridge.org/core/books/abs/wind-and-trees/development-of-buttresses-in-rainforest-trees-the-influence-of-mechanical-stress/50E17983E112D32506417F67776CC4F1) |
| [Hanging aerial roots](plants/lib/06_hanging_aerial_roots.glsl) | [CMC Vellore’s photographed banyan](https://www.cmch-vellore.edu/wp-content/uploads/2023/11/Banyan.pdf) |
| [Recurved stem prickles](plants/lib/07_recurved_stem_prickles.glsl) | [the Rosa arvensis mechanical and morphological study](https://pmc.ncbi.nlm.nih.gov/articles/PMC4667892/) |
| [Winged samara seed](plants/lib/08_winged_samara_seed.glsl) | [Arnold Arboretum specimen](https://arboretum.harvard.edu/stories/samaras-in-the-sun/) · [Maple drawing](https://lmpublicsearch.lm.doe.gov/lmsites/112377.pdf) |
| [Packed pomegranate arils](plants/lib/09_packed_pomegranate_arils.glsl) | [UPOV cross-section photographs, attributes 25 and 29](https://www.upov.int/edocs/mdocs/upov/en/tc_edc_jan13/tg_pgran_proj_4.pdf) |
| [Seed pod splitting along a seam](plants/lib/10_seed_pod_splitting_along_a_seam.glsl) | [Colorado State University fruit key](https://cmg.extension.colostate.edu/wp-content/uploads/sites/59/2020/01/GN-170-Identifying-Trees-and-Shrubs.pdf) |
| [Sunflower seed-head packing](plants/lib/11_sunflower_seed_head_packing.glsl) | [Saint John’s University flower dissection](https://faculty.csbsju.edu/SSAUPE/biol308/Lecture/flower_lab.htm) |
| [Birch bark](plants/lib/12_birch_bark.glsl) | [WSU Extension bark photographs](https://s3.wp.wsu.edu/uploads/sites/2073/2020/09/Learn-to-Identify-Trees-by-Their-Bark.pdf) |
| [Pine bark plates](plants/lib/13_pine_bark_plates.glsl) | [WSU Extension bark identification](https://s3.wp.wsu.edu/uploads/sites/2073/2020/09/Learn-to-Identify-Trees-by-Their-Bark.pdf) |
| [Rose petals](plants/lib/14_rose_petals.glsl) | [Rose petal mechanics](https://pubmed.ncbi.nlm.nih.gov/40310914/) · [Petal reflectance microscopy](https://pubmed.ncbi.nlm.nih.gov/25912473/) |
| [Strawberry](plants/lib/15_strawberry.glsl) | [Cal Poly Strawberry Center specimen](https://strawberry.calpoly.edu/news/test-your-strawberry-anatomy-skills-part-2) |

### Animal surface structures

| Study | Visual and technical references |
| --- | --- |
| [Human iris fibres responding to pupil dilation](animal/lib/01_human_iris_fibres_responding_to_pupil_dilation.glsl) | [AAO Color Atlas of Gonioscopy, iris anatomy and slit-lamp photograph](https://www.aao.org/Assets/9f280c06-1725-428e-a633-8417000b112d/636451561934030000/gonioscopy-2008-01p001-114-final-pdf) |
| [Compound-eye facets](animal/lib/02_compound_eye_facets.glsl) | [AFM study of Drosophila corneal surfaces](https://pmc.ncbi.nlm.nih.gov/articles/PMC3141020/) · [Fly anatomy atlas](https://academic.oup.com/genetics/article/228/2/iyae129/7750380) |
