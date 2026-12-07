#version 300 es
// Study 41: Junipers on a Limestone Shelf — Procedural Directional Octahedral Impostor Synthesis
// Hash functions adapted from David Hoskins, Hash without Sine (MIT): https://www.shadertoy.com/view/4djSRW
// ACES fitted transform by Stephen Hill, Baking Lab (MIT): https://github.com/TheRealMJP/BakingLab
// Hemi-octahedral unit-vector encoding adapted from Cigolle et al. (2014), JCGT: https://jcgt.org/published/0003/02/01/
// Voronoi distance formulation adapted from Inigo Quilez, Voronoi Edges (MIT): https://iquilezles.org/articles/voronoilines/
// Procedural shader-time analog of hemi-octahedral impostors (after Ryan Brucks, 2018); no baked atlas textures or hardware instancing.
precision highp float;
precision highp int;

// World coordinates in metres; +Y up.
// Uniforms:
//   uResolution : viewport pixels (standalone hero renders when only uResolution is set)
//   uTime       : seconds; seamless 3.0s periodic wind/cloud loop (hero at t=1.2)
//   uOpen       : >0.5 splits screen left=octahedral impostor / right=volumetric reference
//   uView       : 0=hero shelf escarpment, 1=close-up gnarled juniper & karst rock, 2=reverse shelf view
//   uCamMode    : 1=close-up when uView==0
//   uLight      : 0=warm late-afternoon golden sun, 1=high daylight, 2=low grazing sun
//   uLightMode  : 0=default, 1=strict neutral grayscale (R==G==B), 2=grazing, 3=backlit
//   uDebug      : 0=beauty,
//                 1=octahedral mechanism (barycentric RGB weights + cell tint + parallax rim; ivory=volumetric ref),
//                 2=placement & landform (karst shelf/cliff/canyon strata, DDA grid, root rings, volumetric-vs-octahedral LOD)
//   uSlide      : lateral camera translation in metres
//   uReference  : !=0 forces full volumetric reference trees & finer terrain traversal
//   uEye,uTarget: custom world-space camera when length(uEye - uTarget) > 0.001
uniform vec2 uResolution;
uniform float uTime;
uniform float uOpen;
uniform int uView, uLight, uDebug, uLightMode, uCamMode, uReference;
uniform float uSlide;
uniform vec3 uEye, uTarget;
out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float FAR = 680.0;
const float SLOPE = 2.8;
const float HAZE = 390.0;
const float CELL = 7.4;
const float REF_DIST = 18.0;
const int OCT_GRID = 6; // 6x6 hemi-octahedral directional view lattice

const vec3 EYE = vec3(-2.6, 2.55, -3.2);
const vec3 LOOK = vec3(5.6, 1.05, 29.0);
const vec3 CLOSE_EYE = vec3(-1.4, 1.85, 4.9);
const vec3 CLOSE_LOOK = vec3(-5.8, 2.35, 11.4);
const vec3 REV_EYE = vec3(4.5, 3.6, 54.0);
const vec3 REV_LOOK = vec3(-3.5, 1.5, 10.0);

const vec3 SUN_HERO = vec3(-0.76, 0.34, 0.55);

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }

// David Hoskins, Hash without Sine (MIT)
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.xx + p3.yz) * p3.zy);
}
float hash13(vec3 p3) {
  p3 = fract(p3 * 0.1031);
  p3 += dot(p3, p3.zyx + 31.32);
  return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
  vec2 i = floor(p), f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
             mix(hash12(i + vec2(0.0, 1.0)), hash12(i + 1.0), f.x), f.y);
}
float vnoise3(vec3 p) {
  vec3 i = floor(p), f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  float n000 = hash13(i);
  float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
  float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
  float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
  float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
  float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
  float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
  float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
  float nx00 = mix(n000, n100, f.x);
  float nx10 = mix(n010, n110, f.x);
  float nx01 = mix(n001, n101, f.x);
  float nx11 = mix(n011, n111, f.x);
  return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

const mat2 ROT2 = mat2(0.8, 0.6, -0.6, 0.8);
float fbm(vec2 p) {
  float s = 0.52 * vnoise(p);
  p = ROT2 * p * 2.03 + 17.1;
  s += 0.26 * vnoise(p);
  p = ROT2 * p * 2.05 - 9.4;
  s += 0.14 * vnoise(p);
  p = ROT2 * p * 2.07 + 4.3;
  s += 0.08 * vnoise(p);
  return s;
}
float fbm3(vec3 p) {
  float s = 0.54 * vnoise3(p);
  s += 0.30 * vnoise3(p * 2.13 + vec3(11.3, 5.7, 19.1));
  s += 0.16 * vnoise3(p * 4.41 - vec3(7.2, 13.4, 3.8));
  return s;
}
float ridge2(vec2 p) { return 1.0 - abs(2.0 * fbm(p) - 1.0); }

// Compact 3x3 Voronoi edge distance for angular fractured limestone slab joints (after Inigo Quilez)
vec2 voronoiSlab(vec2 x) {
  vec2 n = floor(x), f = x - n;
  vec2 mr = vec2(0.0);
  float md = 8.0;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 g = vec2(float(i), float(j));
      vec2 o = 0.12 + 0.76 * hash22(n + g);
      vec2 r = g + o - f;
      float d = dot(r, r);
      if (d < md) {
        md = d;
        mr = r;
      }
    }
  }
  float edge = 8.0;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 g = vec2(float(i), float(j));
      vec2 o = 0.12 + 0.76 * hash22(n + g);
      vec2 r = g + o - f;
      vec2 dr = r - mr;
      float dr2 = dot(dr, dr);
      if (dr2 > 1e-4) {
        edge = min(edge, 0.5 * (dot(r, r) - md) * inversesqrt(dr2));
      }
    }
  }
  return vec2(edge, sqrt(md));
}

// Smooth sedimentary bench stair-stepping
float terraceStep(float h, float stepH, float sharpness) {
  float k = h / stepH;
  float f = floor(k);
  float r = k - f;
  float s = smoothstep(0.5 - sharpness, 0.5 + sharpness, r);
  return (f + s) * stepH;
}

// Curving limestone cliff escarpment lip X(z): closer on mid-right so stepped cliff & canyon open dramatically!
float shelfLipX(float z) {
  return 9.5 + 8.5 * sin(z * 0.036 - 0.55) + 4.4 * sin(z * 0.082 + 1.2) + 3.2 * (vnoise(vec2(z * 0.045, 2.3)) - 0.5);
}

// World terrain elevation (metres)
float height(vec2 p) {
  float lip = shelfLipX(p.y);
  float edgeDist = p.x - lip; // <0 upper limestone shelf, >0 cliff escarpment into sunlit canyon

  // Gently rising terraced karst plateau to left & back
  float rawShelf = 3.2 + 0.075 * max(0.0, -edgeDist) + 0.034 * clamp(p.y, -15.0, 125.0)
                   + 2.6 * fbm(p * 0.024 + vec2(3.1, 1.4)) + 0.85 * ridge2(p * 0.065 + 2.1);
  float bedded = mix(rawShelf, terraceStep(rawShelf, 1.35, 0.24), 0.68);

  // Subtle fractured limestone slabs & weathered outcrop boulders on flat shelf
  float benchMask = 1.0 - band(-1.5, 4.5, edgeDist);
  vec2 warpP = p * 0.36 + 0.55 * vec2(fbm(p * 0.22 + 1.3), fbm(p * 0.22 - 4.7));
  vec2 slab = voronoiSlab(warpP);
  float karstExpose = band(0.28, 0.72, fbm(p * 0.095 + 6.1));
  float crack = (1.0 - band(0.0, 0.085, slab.x)) * benchMask * karstExpose;
  float slabTilt = (slab.y - 0.35) * 0.14 * benchMask * karstExpose;
  float cobble = 0.26 * fbm(p * 0.42) + 0.11 * ridge2(p * 1.15);
  float shelfH = bedded + cobble + slabTilt - 0.13 * crack;

  // Dramatic stepped 20m limestone cliff escarpment dropping into warm canyon valley on right
  float drop = band(-1.2, 16.5, edgeDist);
  float cliffStrata = mix(drop, terraceStep(drop * 7.0, 1.0, 0.20) / 7.0, 0.72);
  float canyonFloor = -15.5 + 3.2 * fbm(p * 0.030 + 8.2) + 2.2 * ridge2(p * 0.068);
  float h = mix(shelfH, canyonFloor, sat(cliffStrata));

  // Towering stratified limestone mesas & karst ridges across the canyon (+x) and far horizon (+z)
  float across = band(42.0, 130.0, edgeDist);
  float farMesa = band(110.0, 235.0, p.y);
  float mesaZone = max(across, farMesa * 0.94);
  if (mesaZone > 0.001) {
    float mRaw = 46.0 * sq(fbm(p * 0.0064 + vec2(1.7, 4.2))) + 28.0 * ridge2(p * vec2(0.011, 0.0085));
    float mStrata = mix(mRaw, terraceStep(mRaw, 5.2, 0.22), 0.68);
    h += mesaZone * (18.0 + mStrata);
  }
  return h;
}

// Rich stratified limestone, fractured clints, terra rossa soil, scree rubble & dry thyme/grass cushions
vec3 terrainMaterial(vec3 p, vec3 N, float footprint, out float rough) {
  vec2 q = p.xz;
  float f1 = fbm(q * 0.16 + 2.3);
  float f2 = fbm(q * 0.85 - 4.1);
  float grain = fbm(q * 3.8 + vec2(p.y * 1.4, -p.y * 0.9));
  float strata = sin(p.y * 4.4 + 1.8 * f1) * 0.5 + 0.5;
  float strataFine = vnoise(vec2(q.x * 0.12 + q.y * 0.10, p.y * 6.8));

  // Warm honey-ivory, pale cream-buff, and weathered silver-ochre sedimentary limestone
  vec3 limeIvory = vec3(0.80, 0.73, 0.59);
  vec3 limeOchre = vec3(0.64, 0.51, 0.36);
  vec3 limeWeath = vec3(0.46, 0.43, 0.38);
  vec3 lime = mix(limeOchre, limeIvory, strata);
  lime = mix(lime, limeWeath, band(0.48, 0.82, strataFine) * 0.48);
  lime *= 0.82 + 0.34 * grain;

  // Crisp horizontal sedimentary bedding seams on cliff faces & terrace risers
  float steep = 1.0 - band(0.55, 0.90, N.y);
  float bedSeam = exp(-abs(fract(p.y / 1.35 + 0.08 * f1) - 0.5) * 20.0) * steep;
  float cliffStreak = band(0.42, 0.80, fbm(vec2(q.x * 0.45 + q.y * 0.45, p.y * 0.12))) * steep;
  lime = mix(lime, vec3(0.32, 0.28, 0.24), cliffStreak * 0.38);
  lime *= 1.0 - 0.48 * bedSeam;

  // Angular Voronoi slab fracture joints filled with warm reddish terra rossa soil
  float flatMask = band(0.74, 0.94, N.y);
  vec2 warpQ = q * 0.36 + 0.55 * vec2(fbm(q * 0.22 + 1.3), fbm(q * 0.22 - 4.7));
  vec2 slab = voronoiSlab(warpQ);
  float karstExpose = band(0.28, 0.72, fbm(q * 0.095 + 6.1));
  float jointSoil = (1.0 - band(0.01, 0.10, slab.x)) * flatMask * karstExpose;

  // Natural gravelly terra rossa pockets & weathered scree rubble on bench tops
  float soilMask = band(0.36, 0.70, f1 + 0.25 * (f2 - 0.5) + 0.28 * (1.0 - karstExpose)) * flatMask;
  vec3 terraRossa = mix(vec3(0.38, 0.21, 0.12), vec3(0.54, 0.34, 0.19), grain);
  // Scattered pale limestone pebbles in soil
  float pebbles = band(0.68, 0.86, vnoise(q * 7.5 + 3.1)) * (1.0 - band(0.06, 0.35, footprint));
  terraRossa = mix(terraRossa, limeIvory * 0.88, pebbles * 0.48);

  // Mediterranean dry bunchgrass, silver-sage & wild thyme garrigue cushions
  float scrubN = fbm(q * 0.52 - vec2(5.2, 2.7));
  float scrubMask = band(0.50, 0.76, scrubN) * soilMask;
  vec3 dryGrass = mix(vec3(0.38, 0.32, 0.14), vec3(0.16, 0.22, 0.11), vnoise(q * 4.2));
  vec3 sageBrush = vec3(0.24, 0.29, 0.20) * (0.75 + 0.45 * grain);
  vec3 scrubCol = mix(dryGrass, sageBrush, band(0.45, 0.75, vnoise(q * 1.4 + 8.0)));

  // Subtle crusty orange/pale-green rock lichen on exposed clint faces
  float lichen = band(0.70, 0.89, fbm(q * 1.3 + 12.1)) * flatMask * (1.0 - soilMask);
  lime = mix(lime, vec3(0.56, 0.54, 0.34), lichen * 0.38);

  vec3 col = mix(lime, terraRossa, sat(soilMask * 0.74 + jointSoil * 0.85));
  col = mix(col, scrubCol, scrubMask * 0.80);
  // Shadow inside narrow rock fractures
  col *= 1.0 - 0.34 * (1.0 - band(0.0, 0.055, slab.x)) * flatMask * karstExpose;

  rough = mix(0.80, 0.95, sat(soilMask + scrubMask));
  return col;
}

// Mediterranean high-plateau sky with sunlit cirrus streaks (exact 3.0s periodic loop)
vec3 skyColor(vec3 v, vec3 sun, float tauPhase, int lightMode) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  vec3 zenith = lightMode == 3 ? vec3(0.07, 0.16, 0.38) : vec3(0.07, 0.22, 0.54);
  vec3 horizon = lightMode == 3 ? vec3(0.94, 0.68, 0.40) : vec3(0.80, 0.82, 0.84);
  if (lightMode == 2) {
    zenith = vec3(0.06, 0.15, 0.38);
    horizon = vec3(0.90, 0.68, 0.44);
  }
  vec3 c = mix(horizon, zenith, pow(sat(y), 0.44));
  c += vec3(0.76, 0.46, 0.18) * pow(s, 5.2) * (1.0 - 0.55 * sat(y));

  vec2 q = v.xz / (y + 0.085);
  vec2 drift = vec2(0.065 * sin(tauPhase), 0.040 * cos(tauPhase));
  vec2 cq = ROT2 * q * vec2(0.52, 1.38) + vec2(14.0, 6.0) + drift;
  float cloud = 0.56 * fbm(cq * 0.68) + 0.30 * fbm(cq * 2.1 + 3.7) + 0.14 * vnoise(cq * 6.5);
  float cLit = 0.56 * fbm((cq + sun.xz * 0.10) * 0.68) + 0.30 * fbm((cq + sun.xz * 0.10) * 2.1 + 3.7);
  float veil = band(0.52, 0.76, cloud) * band(0.02, 0.22, y);
  float lit = sat(0.52 + 1.65 * (cloud - cLit) + 0.35 * s * s);
  vec3 cDark = lightMode == 3 ? vec3(0.58, 0.46, 0.42) : vec3(0.45, 0.53, 0.67);
  vec3 cLight = lightMode == 3 ? vec3(1.24, 0.90, 0.56) : vec3(1.18, 1.10, 0.96);
  c = mix(c, mix(cDark, cLight, lit), veil * 0.68);

  c += vec3(0.46, 0.29, 0.13) * pow(s, 28.0) + vec3(1.85, 1.45, 0.98) * band(0.99945, 0.99992, s);
  if (lightMode == 1) {
    float g = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = vec3(g);
  }
  return c;
}

// --- Hemi-Octahedral Mapping (Cigolle et al. 2014, JCGT) ---
vec2 hemiOctEncode(vec3 d) {
  d.y = max(d.y, 0.0);
  vec3 p = d / (abs(d.x) + abs(d.y) + abs(d.z) + 1e-6);
  return vec2(p.x + p.z, p.x - p.z) * 0.5 + 0.5;
}
vec3 hemiOctDecode(vec2 u) {
  vec2 e = u * 2.0 - 1.0;
  vec2 xz = vec2(e.x + e.y, e.x - e.y) * 0.5;
  float y = max(0.0, 1.0 - abs(xz.x) - abs(xz.y));
  return normalize(vec3(xz.x, y, xz.y));
}

// --- Shared Deterministic Juniper Phenotype ---
struct JuniperSpec {
  vec3 root;
  vec3 center;
  float h;
  float crownR;
  float yaw;
  vec2 lean;
  float age;
  float seed;
  vec3 leafTint;
};

bool getJuniper(vec2 id, out JuniperSpec sp) {
  vec2 rand = hash22(id + vec2(17.3, 9.1));
  float seed = hash12(id + vec2(41.7, 23.5));
  vec2 root = (id + 0.17 + 0.66 * rand) * CELL;

  // Deterministic hero ancient juniper perched on left limestone outcrop + rim juniper on right cliff lip
  bool isHeroLeft = (abs(id.x + 1.0) < 0.2 && abs(id.y - 1.0) < 0.2);
  bool isHeroRight = (abs(id.x - 1.0) < 0.2 && abs(id.y - 2.0) < 0.2);
  if (isHeroLeft) {
    root = vec2(-6.1, 11.4);
    seed = 0.88;
    rand = vec2(0.32, 0.71);
  } else if (isHeroRight) {
    root = vec2(6.8, 16.5);
    seed = 0.74;
    rand = vec2(0.68, 0.29);
  }

  // Clear camera tripods
  if (length(root - EYE.xz) < 6.8 || length(root - REV_EYE.xz) < 6.5 || length(root - CLOSE_EYE.xz) < 4.5)
    return false;

  // Root strictly on limestone shelf & escarpment rim (never floating over sheer drop)
  float edge = root.x - shelfLipX(root.y);
  if (edge > 0.2) return false;
  if (root.y < -18.0 || root.y > 150.0 || root.x < -78.0) return false;

  float grove = fbm(root * 0.040 + vec2(4.2, 1.9));
  float prob = (0.36 + 0.46 * band(0.28, 0.68, grove)) * band(0.6, -2.5, edge);
  if (!isHeroLeft && !isHeroRight && hash12(id + vec2(83.1, 14.9)) > prob)
    return false;

  float baseY = height(root);
  float age = isHeroLeft ? 0.94 : (isHeroRight ? 0.80 : sat(seed * 1.15 - 0.08));
  float h = isHeroLeft ? 5.8 : (isHeroRight ? 4.6 : (2.4 + 3.9 * sq(seed)));
  float crownR = h * (0.58 + 0.16 * rand.x);

  sp.root = vec3(root.x, baseY, root.y);
  sp.h = h;
  sp.crownR = crownR;
  sp.center = sp.root + vec3(0.0, h * 0.56, 0.0);
  sp.yaw = rand.y * TAU;
  sp.lean = vec2(0.22 + 0.36 * age, (rand.x - 0.5) * 0.28);
  sp.age = age;
  sp.seed = seed;

  vec3 cSage = vec3(0.11, 0.18, 0.11);
  vec3 cOlive = vec3(0.09, 0.15, 0.065);
  vec3 cGlauc = vec3(0.095, 0.175, 0.15);
  sp.leafTint = mix(mix(cOlive, cSage, rand.x), cGlauc, band(0.52, 0.92, seed) * 0.52);
  return true;
}

vec3 toLocal(vec3 p, JuniperSpec sp) {
  vec3 d = p - sp.center;
  float c = cos(sp.yaw), s = sin(sp.yaw);
  return vec3(c * d.x + s * d.z, d.y, -s * d.x + c * d.z);
}
vec3 dirToLocal(vec3 v, JuniperSpec sp) {
  float c = cos(sp.yaw), s = sin(sp.yaw);
  return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}
vec3 dirToWorld(vec3 v, JuniperSpec sp) {
  float c = cos(sp.yaw), s = sin(sp.yaw);
  return vec3(c * v.x - s * v.z, v.y, s * v.x + c * v.z);
}

// 9 tiered windswept juniper foliage bough-clusters (shared identically by volumetric reference & octahedral synthesis)
void juniperPad(int idx, JuniperSpec sp, float tauPhase, out vec3 padPos, out vec3 padRad) {
  float fi = float(idx);
  float u = (fi + 0.30) / 9.0;
  float ang = fi * 2.39996 + sp.seed * TAU;
  float sway = 0.075 * sin(tauPhase + sp.root.x * 0.18 + sp.root.z * 0.14 + fi * 1.15);
  float swayZ = 0.055 * cos(tauPhase + sp.root.x * 0.13 - sp.root.z * 0.17 + fi * 0.95);
  float h1 = hash12(vec2(sp.seed * 37.0, fi + 1.0));
  float h2 = hash12(vec2(fi + 4.0, sp.seed * 29.0));
  float h3 = hash12(vec2(sp.seed * 19.0, fi + 7.0));
  float radial = sp.crownR * (0.56 - 0.34 * u) * (0.72 + 0.42 * h1);
  float py = mix(-0.14, 0.44, u) * sp.h + (h2 - 0.5) * 0.12 * sp.h;
  vec2 leanOff = sp.lean * (py + sp.h * 0.56) * 0.54;
  padPos = vec3(cos(ang) * radial + leanOff.x + sway * (0.45 + u),
                py,
                sin(ang) * radial + leanOff.y + swayZ * (0.45 + u));
  // Compact ragged layered juniper sprays (smaller, more varied than big pillows!)
  float rw = sp.crownR * (0.37 - 0.11 * u) * (0.76 + 0.38 * h2);
  float rh = rw * (0.36 + 0.15 * (1.0 - sp.age));
  padRad = vec3(rw, rh, rw * (0.82 + 0.30 * h3));
}

// Gnarled twisted woody skeleton (flared root + crooked trunk + 3 structural boughs + silver jin deadwood)
void juniperLimbSeg(int idx, JuniperSpec sp, out vec3 a, out vec3 b, out float r0, out float r1, out bool isJin) {
  float baseLocalY = -sp.h * 0.56 - 0.30;
  vec3 foot = vec3(0.0, baseLocalY, 0.0);
  vec3 knee = vec3(sp.lean.x * sp.h * 0.18 + sin(sp.seed * 12.0) * 0.18, -sp.h * 0.24, sp.lean.y * sp.h * 0.18);
  vec3 fork = vec3(sp.lean.x * sp.h * 0.40, sp.h * 0.12, sp.lean.y * sp.h * 0.40);
  vec3 top = vec3(sp.lean.x * sp.h * 0.56, sp.h * 0.34, sp.lean.y * sp.h * 0.54);
  float tr = (0.10 + 0.12 * sp.age) * (sp.h / 4.6);
  isJin = false;
  if (idx == 0) {
    a = foot; b = knee; r0 = tr * 1.48; r1 = tr * 0.92;
  } else if (idx == 1) {
    a = knee; b = fork; r0 = tr * 0.92; r1 = tr * 0.56;
  } else if (idx == 2) {
    a = fork; b = top; r0 = tr * 0.54; r1 = tr * 0.20;
  } else if (idx == 3) {
    float ang = sp.seed * TAU + 0.55;
    a = knee;
    b = knee + vec3(cos(ang) * sp.crownR * 0.56, sp.h * 0.18, sin(ang) * sp.crownR * 0.56);
    r0 = tr * 0.62; r1 = tr * 0.18;
  } else if (idx == 4) {
    float ang = sp.seed * TAU + 2.75;
    a = mix(knee, fork, 0.62);
    b = a + vec3(cos(ang) * sp.crownR * 0.54, sp.h * 0.14, sin(ang) * sp.crownR * 0.54);
    r0 = tr * 0.48; r1 = tr * 0.15;
  } else {
    // Silver bleached deadwood "jin" snag limb
    float ang = sp.seed * TAU + 4.45;
    a = mix(knee, fork, 0.78);
    b = a + vec3(cos(ang) * sp.crownR * 0.64, sp.h * 0.22, sin(ang) * sp.crownR * 0.64);
    r0 = tr * 0.26; r1 = tr * 0.04;
    isJin = true;
  }
}

// --- Procedural Single Octahedral View Synthesizer ---
struct OctSample {
  float alpha;
  float depth;
  vec3 nLocal;
  vec3 albedo;
  float ao;
  int matId;
};

OctSample evalOctahedralView(vec2 st, vec3 T, vec3 B, vec3 V, JuniperSpec sp, float tauPhase, float pxFootprint) {
  OctSample res;
  res.alpha = 0.0;
  res.depth = -1e5;
  res.nLocal = V;
  res.albedo = vec3(0.0);
  res.ao = 1.0;
  res.matId = 2;

  float aa = max(0.028, pxFootprint * 1.05);

  // 1. Project gnarled trunk, primary limbs, and silver deadwood jin onto capture plane (T, B)
  int limbCount = sp.age > 0.42 ? 6 : 5;
  for (int i = 0; i < 6; i++) {
    if (i >= limbCount) break;
    vec3 a3, b3;
    float r0, r1;
    bool isJin;
    juniperLimbSeg(i, sp, a3, b3, r0, r1, isJin);

    vec2 a2 = vec2(dot(a3, T), dot(a3, B));
    vec2 b2 = vec2(dot(b3, T), dot(b3, B));
    vec2 ab = b2 - a2;
    float ab2 = max(dot(ab, ab), 1e-5);
    float u = sat(dot(st - a2, ab) / ab2);
    vec2 closest = a2 + ab * u;
    vec2 diff = st - closest;
    float r = mix(r0, r1, u);
    float twist = 0.14 * r * sin(u * 13.0 + sp.seed * 20.0 + float(i) * 3.1);
    float d2 = length(diff) - (r + twist);
    float cov = smoothstep(aa * 0.65, -aa * 0.65, d2);
    if (cov > 0.02) {
      float zCenter = mix(dot(a3, V), dot(b3, V), u);
      float radialFrac = sat(length(diff) / max(r, 0.01));
      float zCap = r * sqrt(max(0.0, 1.0 - radialFrac * radialFrac));
      float zHit = zCenter + zCap;
      if (zHit > res.depth) {
        vec2 perp = length(diff) > 1e-4 ? diff / length(diff) : vec2(1.0, 0.0);
        vec3 nCyl = normalize(T * (perp.x * radialFrac) + B * (perp.y * radialFrac) + V * sqrt(max(0.04, 1.0 - radialFrac * radialFrac)));
        float shred = 0.6 * vnoise(vec2(u * 18.0 + sp.seed * 7.0, radialFrac * 6.0)) + 0.4 * vnoise(vec2(u * 38.0, radialFrac * 14.0));
        vec3 barkC = mix(vec3(0.18, 0.11, 0.07), vec3(0.40, 0.35, 0.29), sp.age * 0.58 + 0.40 * shred);
        vec3 jinC = vec3(0.60, 0.56, 0.49) * (0.80 + 0.28 * shred);
        res.alpha = max(res.alpha, cov);
        res.depth = zHit;
        res.nLocal = nCyl;
        res.albedo = isJin ? jinC : barkC;
        res.ao = mix(0.42, 0.90, u * 0.5 + 0.5);
        res.matId = 1;
      }
    }
  }

  // 2. Project 9 ragged juniper scale-needle foliage clusters onto capture plane (T, B)
  for (int i = 0; i < 9; i++) {
    vec3 pPos, pRad;
    juniperPad(i, sp, tauPhase, pPos, pRad);
    vec2 c2 = vec2(dot(pPos, T), dot(pPos, B));
    float extT = length(pRad * T);
    float extB = length(pRad * B);
    float extV = length(pRad * V);
    vec2 rel = (st - c2) / max(vec2(extT, extB), vec2(0.07));
    float r2 = dot(rel, rel);
    if (r2 > 1.72) continue;

    float zSphere = sqrt(max(0.0, 1.0 - min(r2, 0.999)));
    vec3 p3Approx = pPos + T * (st.x - c2.x) + B * (st.y - c2.y) + V * (zSphere * extV);
    // Multi-frequency botanical juniper tuft & ragged scale-needle spray breakup
    vec3 rel3 = (p3Approx - pPos) / pRad;
    float azL = atan(rel3.z, rel3.x);
    float fan = 0.5 + 0.5 * cos(azL * 5.0 + sp.seed * 19.0 + float(i) * 2.1 + rel3.y * 2.4);
    float tuft1 = vnoise3(p3Approx * 3.4 + sp.seed * 17.0);
    float tuft2 = vnoise3(p3Approx * 9.2 - sp.seed * 9.0);
    float micro = vnoise3(p3Approx * 22.0 + sp.seed * 23.0);
    float spray = (tuft1 - 0.45) * 0.78 + (tuft2 - 0.50) * 0.52 + (micro - 0.50) * 0.26 - 0.24 * (1.0 - fan);
    // Allow small airy sky-peeking needle gaps near pad rim
    float dPad = sqrt(r2) - (0.94 + spray);
    float invExt = 1.0 / max(min(extT, extB), 0.14);
    float cov = smoothstep(aa * 0.75 * invExt, -aa * 0.75 * invExt, dPad);
    if (cov > 0.02) {
      float zHit = dot(pPos, V) + (zSphere * 0.85 + 0.34 * (tuft1 - 0.38) + 0.16 * tuft2) * extV;
      if (zHit > res.depth || res.alpha < 0.35) {
        vec3 gN = normalize(T * (rel.x / max(extT, 0.1)) + B * (rel.y / max(extB, 0.1)) + V * (zSphere / max(extV, 0.1)));
        vec3 bump = vec3(tuft2 - 0.5, micro - 0.45, vnoise3(p3Approx * 9.1 + 13.7) - 0.5);
        vec3 nF = normalize(gN + 1.15 * bump);
        float topFrac = sat(pPos.y / max(sp.h * 0.5, 0.5) * 0.5 + 0.5);
        float outerFrac = sat(0.35 + 0.65 * zSphere);
        vec3 padCol = sp.leafTint * (0.48 + 0.76 * tuft1 + 0.32 * tuft2 + 0.18 * micro);
        // Sun-warmed olive-bronze upper needle tips vs deep blue-green underside
        padCol = mix(padCol * vec3(0.75, 0.85, 0.95), padCol * vec3(1.32, 1.24, 0.84), sat(nF.y * 0.55 + 0.42) * (0.35 + 0.65 * topFrac));

        res.alpha = max(res.alpha, cov);
        res.depth = zHit;
        res.nLocal = nF;
        res.albedo = padCol;
        res.ao = sat(0.24 + 0.76 * (0.55 * outerFrac + 0.45 * topFrac) * (0.65 + 0.35 * tuft1));
        res.matId = 2;
      }
    }
  }
  return res;
}

// --- Ray vs Hemi-Octahedral Impostor with Parallax-Aware Proxy Depth ---
struct TreeHit {
  bool hit;
  float t;
  vec3 norm;
  vec3 albedo;
  float ao;
  int matId;
  bool isRef;
  vec3 octWeights;
  vec2 octCell;
  float parallax;
};

void intersectJuniperOctahedral(vec3 o, vec3 v, JuniperSpec sp, float tauPhase, float pxScale, inout TreeHit best) {
  vec3 oL = toLocal(o, sp);
  vec3 vL = dirToLocal(v, sp);

  float bR = max(sp.crownR * 1.24, sp.h * 0.72);
  float b = dot(oL, vL);
  float c = dot(oL, oL) - bR * bR;
  float disc = b * b - c;
  if (disc <= 0.0) return;
  float sDisc = sqrt(disc);
  float tNear = max(0.05, -b - sDisc);
  if (tNear >= best.t) return;

  // Per-instance camera view direction in tree-local space (matches real octahedral impostor atlas selection, zero mid-crown cell seam!)
  vec3 viewLocal = normalize(oL);
  vec2 octUV = hemiOctEncode(viewLocal);
  float gMax = float(OCT_GRID - 1);
  vec2 g = clamp(octUV * gMax, vec2(0.0), vec2(gMax - 1e-4));
  vec2 i0 = floor(g);
  vec2 f = g - i0;

  vec2 c0, c1, c2;
  vec3 w;
  if (f.x + f.y <= 1.0) {
    c0 = i0;
    c1 = i0 + vec2(1.0, 0.0);
    c2 = i0 + vec2(0.0, 1.0);
    w = vec3(1.0 - f.x - f.y, f.x, f.y);
  } else {
    c0 = i0 + vec2(1.0, 1.0);
    c1 = i0 + vec2(0.0, 1.0);
    c2 = i0 + vec2(1.0, 0.0);
    w = vec3(f.x + f.y - 1.0, 1.0 - f.x, 1.0 - f.y);
  }

  float pxFoot = max(0.012, tNear * pxScale);
  float alphaSum = 0.0;
  float tAccum = 0.0;
  vec3 nAccum = vec3(0.0);
  vec3 colAccum = vec3(0.0);
  float aoAccum = 0.0;
  float barkWeight = 0.0;
  float parAccum = 0.0;

  for (int k = 0; k < 3; k++) {
    float wk = (k == 0) ? w.x : (k == 1 ? w.y : w.z);
    if (wk < 0.01) continue;
    vec2 ck = (k == 0) ? c0 : (k == 1 ? c1 : c2);
    vec3 Vk = hemiOctDecode(ck / gMax);
    vec3 upRef = abs(Vk.y) > 0.96 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
    vec3 Tk = normalize(cross(upRef, Vk));
    vec3 Bk = cross(Vk, Tk);

    float denom = dot(vL, Vk);
    if (denom > -0.14) denom = -0.14;
    float tPlane = -dot(oL, Vk) / denom;
    vec3 hitP = oL + tPlane * vL;
    vec2 st0 = vec2(dot(hitP, Tk), dot(hitP, Bk));

    // Pass 1: Initial octahedral directional view synthesis
    OctSample s0 = evalOctahedralView(st0, Tk, Bk, Vk, sp, tauPhase, pxFoot);
    float zEst = s0.alpha > 0.05 ? clamp(s0.depth, -bR * 0.72, bR * 0.72) : 0.0;

    // Pass 2: Parallax-aware proxy depth reprojection along actual camera ray
    float dtPar = zEst / denom;
    vec3 hitP1 = hitP + dtPar * vL;
    vec2 st1 = vec2(dot(hitP1, Tk), dot(hitP1, Bk));
    float shiftMag = length(st1 - st0);
    OctSample s1 = evalOctahedralView(st1, Tk, Bk, Vk, sp, tauPhase, pxFoot);

    OctSample sUse = s0;
    if (s1.alpha >= s0.alpha * 0.55) sUse = s1;
    float zFinal = clamp(sUse.depth, -bR * 0.75, bR * 0.75);
    float tHitK = tPlane + zFinal / denom;

    if (sUse.alpha > 0.02 && tHitK > 0.05) {
      float contrib = wk * sUse.alpha;
      alphaSum += contrib;
      tAccum += contrib * tHitK;
      nAccum += contrib * sUse.nLocal;
      colAccum += contrib * sUse.albedo;
      aoAccum += contrib * sUse.ao;
      if (sUse.matId == 1) barkWeight += contrib;
      parAccum += contrib * shiftMag;
    }
  }

  if (alphaSum > 0.42) {
    float invA = 1.0 / alphaSum;
    float tFinal = tAccum * invA;
    if (tFinal < best.t && tFinal > 0.05) {
      best.hit = true;
      best.t = tFinal;
      best.norm = normalize(dirToWorld(nAccum * invA, sp));
      best.albedo = colAccum * invA;
      best.ao = aoAccum * invA;
      best.matId = barkWeight > alphaSum * 0.5 ? 1 : 2;
      best.isRef = false;
      best.octWeights = w;
      best.octCell = i0 / gMax;
      best.parallax = parAccum * invA;
    }
  }
}

// --- Near Volumetric Reference Tracer (true 3D limbs + fine multi-octave volumetric juniper pads) ---
void intersectLimb3D(vec3 oL, vec3 vL, vec3 a, vec3 b, float r0, float r1, bool isJin, JuniperSpec sp, inout TreeHit best) {
  vec3 axis = b - a;
  float L = length(axis);
  if (L < 0.001) return;
  axis /= L;
  vec3 q = oL - a;
  float oy = dot(q, axis), dy = dot(vL, axis);
  vec3 ox = q - oy * axis, dx = vL - dy * axis;
  float k = (r1 - r0) / L, r = r0 + k * oy;
  float A = dot(dx, dx) - k * k * dy * dy;
  float B = dot(ox, dx) - k * dy * r;
  float C = dot(ox, ox) - r * r;
  float disc = B * B - A * C;
  if (disc <= 0.0 || abs(A) < 1e-6) return;
  float t = (-B - sqrt(disc)) / A;
  float y = oy + dy * t;
  if (t <= 0.05 || t >= best.t || y < -0.05 || y > L + 0.05) return;

  vec3 radial = normalize(ox + dx * t);
  float ang = atan(radial.z, radial.x);
  // Twisted fibrous shredding juniper bark strips spiraling up trunk
  vec2 barkUV = vec2(ang * 5.2 + y * 1.9, y * 1.4);
  float furrow = 0.55 * vnoise(barkUV * 2.6) + 0.30 * vnoise(barkUV * 7.4) + 0.15 * vnoise(barkUV * 16.0);
  vec3 tang = normalize(cross(axis, radial));
  float df = vnoise(barkUV * 2.6 + vec2(0.10, 0.0)) - vnoise(barkUV * 2.6 - vec2(0.10, 0.0));
  vec3 nL = normalize(radial - k * axis + tang * df * 2.4);

  vec3 barkC = mix(vec3(0.16, 0.095, 0.062), vec3(0.42, 0.36, 0.30), sp.age * 0.55 + 0.45 * furrow);
  vec3 jinC = vec3(0.62, 0.58, 0.51) * (0.78 + 0.30 * furrow);

  best.hit = true;
  best.t = t;
  best.norm = normalize(dirToWorld(nL, sp));
  best.albedo = isJin ? jinC : barkC;
  best.ao = 0.42 + 0.58 * furrow;
  best.matId = 1;
  best.isRef = true;
  best.octWeights = vec3(1.0);
  best.octCell = vec2(0.0);
  best.parallax = 0.0;
}

void intersectJuniperVolumetric(vec3 o, vec3 v, JuniperSpec sp, float tauPhase, bool shadowOnly, inout TreeHit best) {
  vec3 oL = toLocal(o, sp);
  vec3 vL = dirToLocal(v, sp);

  float bR = max(sp.crownR * 1.26, sp.h * 0.74);
  float b = dot(oL, vL);
  float c = dot(oL, oL) - bR * bR;
  float disc = b * b - c;
  if (disc <= 0.0) return;
  float sDisc = sqrt(disc);
  if (max(0.05, -b - sDisc) >= best.t) return;

  int limbCount = sp.age > 0.42 ? 6 : 5;
  for (int i = 0; i < 6; i++) {
    if (i >= limbCount) break;
    vec3 a, bP;
    float r0, r1;
    bool isJin;
    juniperLimbSeg(i, sp, a, bP, r0, r1, isJin);
    intersectLimb3D(oL, vL, a, bP, r0, r1, isJin, sp, best);
  }

  for (int i = 0; i < 9; i++) {
    vec3 pPos, pRad;
    juniperPad(i, sp, tauPhase, pPos, pRad);
    vec3 qO = (oL - pPos) / pRad;
    vec3 qV = vL / pRad;
    float qa = dot(qV, qV);
    float qb = dot(qO, qV);
    float qd = qb * qb - qa * (dot(qO, qO) - 1.0);
    if (qd <= 0.0) continue;
    float mid = -qb / qa;
    float hs = sqrt(qd) / qa;
    float t0 = max(0.05, mid - hs);
    float t1 = min(best.t, mid + hs);
    if (t1 <= t0) continue;

    int steps = shadowOnly ? 6 : 14;
    float dt = (t1 - t0) / float(steps);
    float at = t0 + 0.35 * dt;
    for (int j = 0; j < 14; j++) {
      if (j >= steps || at >= t1) break;
      vec3 rEll = qO + at * qV;
      float r2 = dot(rEll, rEll);
      vec3 p3 = oL + at * vL;
      float azL = atan(rEll.z, rEll.x);
      float fan = 0.5 + 0.5 * cos(azL * 5.0 + sp.seed * 19.0 + float(i) * 2.1 + rEll.y * 2.4);
      float c1 = vnoise3(p3 * 3.4 + sp.seed * 17.0);
      float c2 = vnoise3(p3 * 9.2 - sp.seed * 9.0);
      float c3 = vnoise3(p3 * 22.0 + sp.seed * 23.0);
      float density = 1.08 - r2 - 0.34 * (1.0 - fan) + (c1 - 0.45) * 1.05 + (c2 - 0.50) * 0.65 + (c3 - 0.50) * 0.32;
      if (density > 0.38) {
        if (!shadowOnly) {
          vec3 gN = normalize(rEll / pRad);
          vec3 microN = vec3(c2 - 0.5, c3 - 0.45, vnoise3(p3 * 9.4 + 11.3) - 0.5);
          vec3 nL = normalize(gN + 1.25 * microN);
          float topFrac = sat(pPos.y / max(sp.h * 0.5, 0.5) * 0.5 + 0.5);
          float outer = sat(0.32 + 0.68 * sqrt(min(r2, 1.0)));
          vec3 col = sp.leafTint * (0.46 + 0.78 * c1 + 0.32 * c2 + 0.20 * c3);
          col = mix(col * vec3(0.75, 0.85, 0.95), col * vec3(1.34, 1.24, 0.82), sat(nL.y * 0.55 + 0.42) * (0.35 + 0.65 * topFrac));

          best.hit = true;
          best.t = at;
          best.norm = normalize(dirToWorld(nL, sp));
          best.albedo = col;
          best.ao = sat(0.22 + 0.78 * (0.55 * outer + 0.45 * topFrac) * (0.65 + 0.35 * c1));
          best.matId = 2;
          best.isRef = true;
          best.octWeights = vec3(1.0);
          best.octCell = vec2(0.0);
          best.parallax = 0.0;
        } else {
          best.hit = true;
          best.t = at;
        }
        break;
      }
      at += dt;
    }
  }
}

void visitCell(vec3 o, vec3 v, vec2 id, float tauPhase, float pxScale, bool forceRef, bool forceOct, bool shadowOnly, inout TreeHit best) {
  JuniperSpec sp;
  if (!getJuniper(id, sp)) return;

  vec2 rel = sp.root.xz - o.xz;
  float vv = dot(v.xz, v.xz);
  float proj = dot(rel, v.xz) / max(vv, 1e-6);
  float bR = max(sp.crownR * 1.28, sp.h * 0.74);
  vec2 perp = rel - proj * v.xz;
  float ds = bR * bR - dot(perp, perp);
  if (ds < 0.0) return;
  float halfR = sqrt(ds / max(vv, 1e-6));
  float tStart = max(0.05, proj - halfR);
  float tEnd = min(best.t, proj + halfR);
  if (tStart > tEnd || tStart > 165.0) return;

  float y0 = o.y + v.y * tStart;
  float y1 = o.y + v.y * tEnd;
  if (min(y0, y1) > sp.root.y + sp.h * 1.18 || max(y0, y1) < sp.root.y - 0.5) return;

  float camDist = length(sp.center - o);
  bool useVol = forceRef || (!forceOct && camDist < REF_DIST);
  if (shadowOnly) {
    intersectJuniperVolumetric(o, v, sp, tauPhase, true, best);
  } else if (useVol) {
    intersectJuniperVolumetric(o, v, sp, tauPhase, false, best);
  } else {
    intersectJuniperOctahedral(o, v, sp, tauPhase, pxScale, best);
  }
}

TreeHit traceJunipers(vec3 o, vec3 v, float limit, float tauPhase, float pxScale, bool forceRef, bool forceOct, bool shadowOnly) {
  TreeHit best;
  best.hit = false;
  best.t = limit;
  best.norm = vec3(0.0, 1.0, 0.0);
  best.albedo = vec3(0.0);
  best.ao = 1.0;
  best.matId = 2;
  best.isRef = false;
  best.octWeights = vec3(0.0);
  best.octCell = vec2(0.0);
  best.parallax = 0.0;

  vec2 dir = vec2(v.x < 0.0 ? -1.0 : 1.0, v.z < 0.0 ? -1.0 : 1.0) * max(abs(v.xz), vec2(1e-5));
  vec2 id = floor(o.xz / CELL);
  vec2 sg = sign(dir);
  vec2 nextT = ((id + step(vec2(0.0), sg)) * CELL - o.xz) / dir;
  vec2 deltaT = CELL / abs(dir);

  for (int j = -1; j <= 1; j++)
    for (int k = -1; k <= 1; k++)
      visitCell(o, v, id + vec2(float(k), float(j)), tauPhase, pxScale, forceRef, forceOct, shadowOnly, best);

  int maxSteps = shadowOnly ? 14 : 46;
  for (int stepIdx = 0; stepIdx < 46; stepIdx++) {
    if (stepIdx >= maxSteps) break;
    float entry = min(nextT.x, nextT.y);
    if (entry >= min(best.t, 165.0)) break;
    if (nextT.x < nextT.y) {
      id.x += sg.x;
      nextT.x += deltaT.x;
      for (int k = -1; k <= 1; k++)
        visitCell(o, v, id + vec2(sg.x, float(k)), tauPhase, pxScale, forceRef, forceOct, shadowOnly, best);
    } else {
      id.y += sg.y;
      nextT.y += deltaT.y;
      for (int k = -1; k <= 1; k++)
        visitCell(o, v, id + vec2(float(k), sg.y), tauPhase, pxScale, forceRef, forceOct, shadowOnly, best);
    }
  }
  return best;
}

float juniperGroundAO(vec2 q) {
  vec2 id = floor(q / CELL);
  float ao = 1.0;
  for (int j = -1; j <= 1; j++) {
    for (int k = -1; k <= 1; k++) {
      JuniperSpec sp;
      if (!getJuniper(id + vec2(float(k), float(j)), sp)) continue;
      float d = length(q - sp.root.xz);
      float rad = sp.crownR * 1.05;
      ao = min(ao, mix(0.36, 1.0, band(0.14 * rad, rad, d)));
    }
  }
  return ao;
}

// Stephen Hill ACES fitted curve (MIT)
vec3 aces(vec3 x) {
  const mat3 m1 = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777);
  const mat3 m2 = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602);
  vec3 v = m1 * x;
  vec3 a = v * (v + 0.0245786) - 0.000090537;
  vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(m2 * (a / b), 0.0, 1.0);
}

void main() {
  float phase = fract(uTime / 3.0);
  float tauPhase = TAU * phase;

  vec3 eye = EYE, look = LOOK;
  bool useClose = (uView == 1) || (uView == 0 && uCamMode == 1);
  if (useClose) {
    eye = CLOSE_EYE;
    look = CLOSE_LOOK;
  } else if (uView == 2) {
    eye = REV_EYE;
    look = REV_LOOK;
  }
  if (length(uEye - uTarget) > 0.001) {
    eye = uEye;
    look = uTarget;
  } else {
    eye.y += height(eye.xz);
    look.y += height(look.xz);
  }

  vec3 fwd = normalize(look - eye);
  vec3 right = normalize(cross(abs(fwd.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), fwd));
  vec3 up = cross(fwd, right);
  eye += uSlide * right;

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  float fovScale = useClose ? 0.42 : 0.52;
  vec3 v = normalize(fwd + fovScale * (uv.x * right + uv.y * up));
  float pxScale = fovScale / max(uResolution.y, 1.0);

  vec3 sun = normalize(SUN_HERO);
  if (uLight == 1) sun = normalize(vec3(-0.32, 0.88, 0.35));
  if (uLight == 2 || uLightMode == 2) sun = normalize(vec3(-0.92, 0.14, 0.36));
  if (uLightMode == 3) sun = normalize(vec3(0.24, 0.19, 0.95));
  if (uLightMode == 1) sun = normalize(vec3(-0.62, 0.52, 0.58));

  vec3 sunCol = vec3(2.15, 1.66, 1.12);
  vec3 skyAmb = vec3(0.24, 0.38, 0.60);
  vec3 bounceCol = vec3(0.36, 0.28, 0.19);
  if (uLight == 1) {
    sunCol = vec3(1.68, 1.64, 1.56);
    skyAmb = vec3(0.28, 0.42, 0.58);
  }
  if (uLightMode == 2) {
    sunCol = vec3(2.45, 1.50, 0.78);
    skyAmb = vec3(0.22, 0.32, 0.52);
  } else if (uLightMode == 3) {
    sunCol = vec3(2.30, 1.52, 0.86);
    skyAmb = vec3(0.24, 0.34, 0.50);
  } else if (uLightMode == 1) {
    sunCol = vec3(1.58);
    skyAmb = vec3(0.38);
    bounceCol = vec3(0.24);
  }

  bool splitOpen = (uOpen > 0.5 && uDebug == 0);
  bool forceRef = (uReference != 0) || (splitOpen && gl_FragCoord.x > uResolution.x * 0.5);
  bool forceOct = (splitOpen && gl_FragCoord.x <= uResolution.x * 0.5);

  // 1. Ray-Terrain Intersection
  float t = 0.0, lo = 0.0;
  bool hitTerrain = false;
  bool refMode = (uReference != 0);
  float ceiling = 125.0;
  if (eye.y > ceiling) {
    t = v.y < 0.0 ? (eye.y - ceiling) / -v.y : FAR + 1.0;
  }
  int maxTerrainSteps = refMode ? 520 : 340;
  for (int i = 0; i < 520; i++) {
    if (i >= maxTerrainSteps || t > FAR) break;
    vec3 p = eye + t * v;
    if (p.y > ceiling + 0.5 && v.y >= 0.0) {
      t = FAR + 1.0;
      break;
    }
    float gap = p.y - height(p.xz);
    if (gap <= 0.0) {
      hitTerrain = true;
      break;
    }
    lo = t;
    float stepMin = (refMode ? 0.5 : 1.0) * max(0.014, t * (i < 160 ? 0.0028 : 0.0095));
    float stepEst = gap / (0.18 + max(0.0, -v.y) + (refMode ? SLOPE * 1.45 : SLOPE) * length(v.xz));
    t += max(stepMin, min(stepEst, FAR * 0.020));
  }
  if (hitTerrain) {
    for (int i = 0; i < 6; i++) {
      float m = 0.5 * (lo + t);
      vec3 p = eye + m * v;
      if (p.y > height(p.xz)) lo = m; else t = m;
    }
  }

  vec3 color = skyColor(v, sun, tauPhase, uLightMode);
  vec3 terrainP = eye + t * v;
  vec3 terrainN = vec3(0.0, 1.0, 0.0);

  if (hitTerrain) {
    vec2 q = terrainP.xz;
    float footprint = max(0.002, t * pxScale);
    float e = max(0.016, footprint * 0.85);
    vec2 dx = vec2(e, 0.0);
    float hx = height(q + dx) - height(q - dx);
    float hz = height(q + dx.yx) - height(q - dx.yx);
    terrainN = normalize(vec3(-hx, 2.0 * e, -hz));

    float rough;
    vec3 albedo = terrainMaterial(terrainP, terrainN, footprint, rough);
    float gAO = juniperGroundAO(q);

    // Tactile rocky limestone micro-bump
    float bFade = 1.0 - band(0.05, 0.35, footprint);
    vec2 bp = q * 3.4;
    terrainN = normalize(terrainN + bFade * 0.24 * vec3(
        fbm(bp + vec2(0.12, 0.0)) - fbm(bp - vec2(0.12, 0.0)),
        0.0,
        fbm(bp + vec2(0.0, 0.12)) - fbm(bp - vec2(0.0, 0.12))));

    // Terrain self-shadow
    float vis = 1.0;
    float rT = 0.16;
    for (int i = 0; i < 36; i++) {
      vec3 a = terrainP + sun * rT;
      float g = a.y - height(a.xz);
      vis = min(vis, sat(0.5 + g / (0.04 + rT * 0.062)));
      if (vis < 0.01) break;
      rT += clamp(g * 0.54, rT * 0.14 + 0.08, rT * 0.30 + 0.45);
    }
    if (vis > 0.02 && t < 160.0) {
      TreeHit sh = traceJunipers(terrainP + terrainN * 0.12, sun, 34.0, tauPhase, pxScale, false, false, true);
      if (sh.hit) vis *= 0.18;
    }

    float ndl = max(dot(terrainN, sun), 0.0);
    vec3 halfV = normalize(sun - v);
    float spec = pow(max(dot(terrainN, halfV), 0.0), 22.0) * (1.0 - rough) * 0.28 * vis;
    vec3 illum = skyAmb * (0.46 + 0.54 * terrainN.y) * gAO +
                 bounceCol * (0.52 - 0.48 * terrainN.y) +
                 sunCol * (ndl * vis + spec);
    color = albedo * illum;

    float haze = 1.0 - exp(-t / HAZE);
    float canyonMist = (1.0 - exp(-t / 210.0)) * band(2.0, -14.0, terrainP.y) * 0.36;
    vec3 fogCol = mix(vec3(0.55, 0.66, 0.78), skyColor(vec3(v.x, 0.05, v.z), sun, tauPhase, uLightMode) * 0.90, 0.58);
    if (uLightMode == 1) fogCol = vec3(dot(fogCol, vec3(0.2126, 0.7152, 0.0722)));
    color = mix(color, fogCol, sat(haze + canyonMist));

    if (uDebug == 1) {
      float relLit = 0.20 + 0.22 * max(dot(terrainN, normalize(vec3(-0.5, 0.7, 0.5))), 0.0);
      color = vec3(relLit * 0.95, relLit * 0.96, relLit);
    } else if (uDebug == 2) {
      float edgeD = q.x - shelfLipX(q.y);
      vec3 landC = edgeD < -1.0 ? vec3(0.55, 0.58, 0.44) : (edgeD < 18.0 ? vec3(0.24, 0.36, 0.56) : vec3(0.46, 0.36, 0.28));
      float contour = exp(-abs(fract(terrainP.y * 0.5) - 0.5) * 28.0);
      landC = mix(landC, vec3(0.95, 0.93, 0.85), contour * 0.45);
      vec2 cellF = abs(fract(q / CELL) - 0.5);
      float gridL = band(0.475, 0.495, max(cellF.x, cellF.y));
      landC = mix(landC, vec3(0.15, 0.85, 0.90), gridL * 0.45 * (1.0 - band(0.0, 6.0, edgeD)));
      float camD = length(terrainP - eye);
      float lodRing = exp(-abs(camD - REF_DIST) * 2.2);
      landC = mix(landC, vec3(1.0, 0.18, 0.78), lodRing * 0.88);
      vec2 cid = floor(q / CELL);
      JuniperSpec spD;
      if (getJuniper(cid, spD)) {
        float rd = length(q - spD.root.xz);
        float ring = exp(-abs(rd - 0.55) * 14.0);
        landC = mix(landC, vec3(1.0, 0.88, 0.15), ring * 0.9);
      }
      color = landC * (0.55 + 0.45 * sat(terrainN.y));
    }
  } else if (uDebug == 1) {
    color = vec3(0.14, 0.16, 0.20);
  } else if (uDebug == 2) {
    color = vec3(0.18, 0.22, 0.30);
  }

  // 2. Ray-Juniper Intersection
  TreeHit th = traceJunipers(eye, v, hitTerrain ? t : FAR, tauPhase, pxScale, forceRef, forceOct, false);
  if (th.hit) {
    vec3 hitPos = eye + v * th.t;
    float ndl = max(dot(th.norm, sun), 0.0);
    float wrapDiff = sat((dot(th.norm, sun) + 0.30) / 1.30);
    float backScatter = pow(max(dot(v, sun), 0.0), 3.0) * (th.matId == 2 ? 0.58 : 0.08);
    // Subtle sunlit waxy needle sheen
    vec3 halfV = normalize(sun - v);
    float sheen = pow(max(dot(th.norm, halfV), 0.0), 14.0) * (th.matId == 2 ? 0.16 : 0.06);

    float shadow = 1.0;
    for (int j = 1; j <= 5; j++) {
      float sr = float(j * j) * 1.1;
      vec3 spP = hitPos + sun * sr;
      if (spP.y < height(spP.xz)) {
        shadow = 0.20;
        break;
      }
    }
    if (shadow > 0.25 && th.t < 110.0) {
      TreeHit selfSh = traceJunipers(hitPos + th.norm * 0.18 + sun * 0.25, sun, 22.0, tauPhase, pxScale, false, false, true);
      if (selfSh.hit) shadow *= 0.36;
    }

    vec3 amb = skyAmb * (0.50 + 0.50 * th.norm.y) * th.ao + bounceCol * (0.48 - 0.34 * th.norm.y) * 0.80;
    float dTerm = (th.matId == 2) ? wrapDiff : ndl;
    vec3 treeCol = th.albedo * (amb + shadow * sunCol * (0.10 + 0.90 * dTerm + backScatter) * (0.42 + 0.58 * th.ao))
                   + shadow * sunCol * sheen * th.ao;

    float haze = 1.0 - exp(-th.t / HAZE);
    vec3 fogCol = mix(vec3(0.55, 0.66, 0.78), skyColor(vec3(v.x, 0.05, v.z), sun, tauPhase, uLightMode) * 0.90, 0.58);
    if (uLightMode == 1) fogCol = vec3(dot(fogCol, vec3(0.2126, 0.7152, 0.0722)));
    color = mix(treeCol, fogCol, haze);

    if (uDebug == 1) {
      if (th.isRef) {
        float lit = 0.35 + 0.65 * max(dot(th.norm, sun), 0.0);
        color = vec3(0.95, 0.88, 0.64) * lit * (0.55 + 0.45 * th.ao);
      } else {
        vec3 baryCol = th.octWeights * vec3(1.0, 0.92, 0.98) + 0.14 * vec3(th.octCell.x, th.octCell.y, 1.0 - th.octCell.x);
        float parGlow = sat(th.parallax * 1.9);
        float lit = 0.42 + 0.58 * max(dot(th.norm, sun), 0.0);
        color = mix(baryCol * lit, vec3(1.0), parGlow * 0.45);
      }
    } else if (uDebug == 2) {
      float lit = 0.40 + 0.60 * max(dot(th.norm, sun), 0.0);
      color = (th.isRef ? vec3(0.18, 0.88, 0.85) : vec3(0.96, 0.52, 0.16)) * lit;
    }
  }

  if (splitOpen && abs(gl_FragCoord.x - uResolution.x * 0.5) < 1.5) {
    color = vec3(1.0, 0.95, 0.85);
  }

  if (uDebug == 0) {
    color = aces(color * 1.06);
  }
  color = pow(max(color, vec3(0.0)), vec3(1.0 / 2.2));
  if (uLightMode == 1 && uDebug == 0) {
    float g = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = vec3(g);
  }
  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
