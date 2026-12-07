#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-44-sagebrush-blue-noise-steppe
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// Polynomial smooth minimum adapted from Inigo Quilez (MIT).
// World-space neighborhood priority rejection (stateless blue-noise Poisson-disk analog),
// basin-and-bluff geomorphology, and multi-lobed Artemisia geometry are original derivations.
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Rain-shadow sagebrush steppe: broad alkali-silted alluvial basin flanked by stratified
// eroding badland bluffs and distant rain-shadow peaks. Big sagebrush (Artemisia tridentata)
// and wash-margin rabbitbrush are placed by deterministic world-space neighborhood priority
// rejection (stateless procedural analog of Poisson-disk blue-noise instancing), preventing
// the tight clumping produced by unrejected seeded cell jitter.
// World coordinates in metres; +Y up. See terrain/README.md.
//
// Controls (all optional; uResolution alone renders the hero frame):
//   uView      : 0 = hero overlook, 1 = close-up on gnarled sagebrush & spacing halo,
//                2 = reverse view from bluff talus apron back across basin
//   uCamMode   : 1 = close-up framing (aliases uView == 1 when uView == 0)
//   uLightMode : 0 = hero golden afternoon sun, 1 = strict neutral grayscale (R==G==B),
//                2 = low grazing raking light, 3 = low warm backlit sun
//   uLight     : 0 = default hero sun, 1 = high midday sun, 2 = alternate low side sun
//   uOpen      : > 0.5 splits the landscape along x = 0: left = raw seeded jitter (clumped),
//                right = neighborhood priority-rejected blue noise (genuinely spaced)
//   uDebug     : 0 = beauty,
//                1 = blue-noise rejection diagnostic (cyan exclusion disks + emerald accepted
//                    centers vs amber-red rejected jitter candidates & conflict halos),
//                2 = landform & representation tiers (basin playa, alluvial bench, bluff scarp,
//                    near woody/foliar shrub vs mid ellipsoid crown vs distant terrain tone)
//   uSlide     : lateral camera translation in metres
//   uReference : finer terrain march, tighter bisection, and extended near woody-stem detail
//   uTime      : elapsed seconds (seamless 3.0s wind & cloud-shimmer loop; hero at t = 1.2)
//   uEye, uTarget : custom world-space camera when length(uEye - uTarget) > 0.001
uniform vec2 uResolution;
uniform float uTime;
uniform float uOpen;
uniform int uLightMode;
uniform int uCamMode;
uniform int uView;
uniform int uLight;
uniform int uDebug;
uniform float uSlide;
uniform bool uReference;
uniform vec3 uEye;
uniform vec3 uTarget;
out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }

// Polynomial smooth minimum (Inigo Quilez, MIT)
float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - 0.25 * h * h * k;
}

// Hash without Sine (David Hoskins, MIT)
float hash(vec2 p) {
  vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  a += dot(a, a.yzx + 33.33);
  return fract((a.x + a.y) * a.z);
}
vec2 hash2(vec2 p) {
  vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  a += dot(a, a.yzx + 33.33);
  return fract((a.xx + a.yz) * a.zy);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

const mat2 R2 = mat2(0.8, 0.6, -0.6, 0.8);
float fbm4(vec2 p) {
  return 0.52 * vnoise(p) +
         0.26 * vnoise(R2 * p * 2.03 + vec2(17.1, -8.3)) +
         0.14 * vnoise(p * 4.19 + vec2(-8.3, 12.7)) +
         0.08 * vnoise(R2 * p * 8.37 + vec2(3.1, -5.4));
}
float fbm3(vec2 p) {
  return 0.58 * vnoise(p) +
         0.28 * vnoise(R2 * p * 2.05 + vec2(11.2, -4.7)) +
         0.14 * vnoise(p * 4.13 + vec2(-4.7, 9.1));
}
float ridge(vec2 p) {
  float s = 2.0 * fbm4(p) - 1.0;
  return 1.0 - sqrt(s * s + 0.0025);
}

// ---------------------------------------------------------------------------
// Steppe basin & eroding badland bluff geomorphology (metres, +Y up)
// ---------------------------------------------------------------------------
const float FAR   = 960.0;
const float SLOPE = 2.45;
const float HAZE  = 640.0;

// Elevated bench overlook across spaced sagebrush, winding alkali basin, eroded bluffs & distant peaks
const vec3 EYE     = vec3(5.2, 3.45, -24.5);
const vec3 LOOK    = vec3(-1.8, 1.85, 38.0);
const vec3 CLOSE   = vec3(5.6, 1.28, -17.2);
const vec3 CLOOK   = vec3(1.1, 0.72, -8.5);
const vec3 REVERSE = vec3(-14.5, 5.8, 54.0);
const vec3 RLOOK   = vec3(2.2, 1.3, -16.0);
const vec3 SUN_DEF = vec3(-0.74, 0.32, -0.59);

float basinAxisX(float z) {
  return -3.2 + 8.0 * sin(z * 0.034 + 0.45) + 3.0 * sin(z * 0.082 - 1.1);
}

float basinDist(vec2 p) {
  float cx = basinAxisX(p.y);
  float wMod = 1.0 + 0.28 * sin(p.y * 0.048 + 1.2);
  return abs(p.x - cx) / wMod;
}

// Stratified eroding badland bluffs with broken rimrock benches, fluted erosion gullies & talus aprons
float bluffProfile(vec2 p) {
  float d = basinDist(p);
  float warp = 7.5 * (fbm4(p * 0.028 + vec2(3.1, -2.4)) - 0.5) +
               2.4 * (fbm3(p * 0.095 - vec2(1.7, 4.2)) - 0.5);
  float relX = p.x - basinAxisX(p.y);

  // West (left) stepped badland escarpment rising beyond mid-left alluvial bench
  float westEdge = -relX + warp;
  float westMask = band(19.0, 44.0, westEdge) * band(-6.0, 32.0, p.y);
  // East (right) eroded butte & mesa promontory (lower & stepped back to open up distant sky & peaks!)
  float eastEdge = relX - warp * 0.85;
  float eastMask = band(23.0, 52.0, eastEdge) * band(12.0, 48.0, p.y) * (1.0 - 0.28 * band(68.0, 120.0, p.y));
  // Isolated flat-topped eroding outlier mesa in mid-right distance
  vec2 butteC = vec2(32.0, 76.0);
  float butte = 1.0 - band(11.0, 29.0, length((p - butteC) * vec2(0.80, 1.15)) + warp * 0.9);

  float mask = sat(max(max(westMask, eastMask * 0.82), butte * 0.88));

  // Stepped sedimentary ledges: gentle lower talus apron -> steep fluted scarp -> broken caprock bench
  float talus = 3.2 * pow(sat(band(12.0, 30.0, d + warp * 0.45)), 1.4) * (1.0 - 0.55 * mask);
  float rawH = 11.8 * pow(mask, 1.45) + 3.6 * band(0.55, 0.88, mask);
  // Subtle irregular geological benching (non-periodic, weathered caprock steps)
  float stepBench = rawH - 0.42 * sin(rawH * 1.15) - 0.24 * sin(rawH * 2.7 + 1.1);
  // Deeply carved vertical badland rills & amphitheater flutes down eroding scarp faces
  float rill1 = ridge(vec2(p.x * 0.22 + 0.55 * sin(p.y * 0.09), p.y * 0.20));
  float rill2 = ridge(vec2(p.x * 0.48 - 0.35 * cos(p.y * 0.14), p.y * 0.44 + 3.2));
  float scarpBand = band(0.06, 0.36, mask) * (1.0 - band(0.76, 0.96, mask));
  float rills = -2.15 * scarpBand * (0.68 * (1.0 - rill1) + 0.32 * (1.0 - rill2));
  // Broken rimrock crest relief on top of mesa
  float crestBreak = 1.45 * band(0.65, 0.95, mask) * (fbm3(p * 0.055 + vec2(6.2, -3.1)) - 0.35);

  return max(0.0, stepBench + rills + talus + crestBreak);
}

float height(vec2 p) {
  float d = basinDist(p);
  float bluff = bluffProfile(p);

  // Flat alkali playa floor grading gently to stepped alluvial gravel benches
  float playaFlat = 0.07 * fbm3(p * 0.24);
  float benchRise = 1.85 * band(4.4, 15.5, d) + 1.45 * fbm4(p * 0.030 + vec2(4.2, 1.7));
  float baseFloor = mix(playaFlat, benchRise, band(2.8, 7.6, d));

  // Foreground bench swell overlooking the winding alkali basin
  float fgTerrace = 1.75 * (1.0 - band(-28.0, 5.0, p.y)) * band(2.6, 11.5, d);

  // Shallow incised dry wash braiding along basin center
  float arroyo = -0.32 * (1.0 - band(0.6, 2.5, d));

  // Distant rain-shadow mountain range on far horizon (well behind the bluffs)
  float distMask = band(155.0, 360.0, length(p - vec2(0.0, 50.0))) * band(70.0, 210.0, p.y);
  float rainShadowPeaks = distMask * (48.0 * sq(fbm4(p * 0.0050 + vec2(1.4, -0.8))) +
                                      20.0 * ridge(p * 0.0085 + vec2(-2.1, 3.7)));

  float micro = 0.14 * fbm3(p * 0.36) * band(2.5, 8.0, d);
  return baseFloor + fgTerrace + arroyo + bluff + rainShadowPeaks + micro;
}

vec3 terrainNormal(vec2 q, float eps) {
  vec2 dx = vec2(eps, 0.0);
  float hx = height(q + dx) - height(q - dx);
  float hz = height(q + dx.yx) - height(q - dx.yx);
  return normalize(vec3(-hx, 2.0 * eps, -hz));
}

// ---------------------------------------------------------------------------
// World-Space Neighborhood Priority Rejection (Blue-Noise Sagebrush Placement)
// ---------------------------------------------------------------------------
const float SHRUB_CELL = 2.25;

float shrubSuitability(vec2 p) {
  float d = basinDist(p);
  float benchMask = band(3.3, 6.8, d);
  float h0 = height(p);
  float sx = height(p + vec2(0.85, 0.0)) - h0;
  float sz = height(p + vec2(0.0, 0.85)) - h0;
  float slopeMag = length(vec2(sx, sz)) / 0.85;
  float slopeOK = 1.0 - band(0.30, 0.54, slopeMag);
  float elevOK = 1.0 - band(12.5, 19.5, h0);
  float distOK = 1.0 - band(148.0, 215.0, length(p - vec2(0.0, 25.0)));
  float soilPatch = band(0.18, 0.44, fbm3(p * 0.065 + vec2(9.2, -3.5)));
  return benchMask * slopeOK * elevOK * distOK * (0.45 + 0.55 * soilPatch);
}

vec2 candidatePos(vec2 id) {
  // Jitter within [0.08, 0.92] so raw seeded jitter produces frequent tight clumps across cell edges,
  // while neighborhood priority rejection guarantees genuine >= R_min blue-noise separation.
  vec2 j = 0.08 + 0.84 * hash2(id + vec2(13.7, -29.3));
  return (id + j) * SHRUB_CELL;
}

float candidatePriority(vec2 id) {
  return hash(id * 1.13 + vec2(41.9, 17.3));
}

float minSpacingAt(vec2 p) {
  float d = basinDist(p);
  float moisture = 1.0 - band(4.0, 14.0, d);
  return mix(2.08, 1.72, moisture);
}

bool rawCandidateValid(vec2 id, out vec2 pos, out float suit) {
  pos = candidatePos(id);
  // Keep direct macro camera lens foot clear
  if (length(pos - vec2(5.6, -17.2)) < 2.2) { suit = 0.0; return false; }
  suit = shrubSuitability(pos);
  if (suit < 0.34) return false;
  float occ = hash(id + vec2(5.1, 71.4));
  return occ < mix(0.62, 0.94, suit);
}

// Returns: 0 = empty/unsuitable, 1 = rejected by higher-priority neighbor < R_min, 2 = accepted blue-noise
int evalCellStatus(vec2 id, out vec2 pos, out float rMin, out float suit) {
  if (!rawCandidateValid(id, pos, suit)) {
    rMin = 1.9;
    return 0;
  }
  rMin = minSpacingAt(pos);
  float myPrio = candidatePriority(id);
  for (int dy = -1; dy <= 1; dy++) {
    for (int dx = -1; dx <= 1; dx++) {
      if (dx == 0 && dy == 0) continue;
      vec2 nid = id + vec2(float(dx), float(dy));
      vec2 npos; float nsuit;
      if (!rawCandidateValid(nid, npos, nsuit)) continue;
      float nPrio = candidatePriority(nid);
      bool neighborHigher = (nPrio > myPrio) ||
                            (nPrio == myPrio && (nid.x > id.x || (nid.x == id.x && nid.y > id.y)));
      if (!neighborHigher) continue;
      float pairR = 0.5 * (rMin + minSpacingAt(npos));
      vec2 delta = pos - npos;
      if (dot(delta, delta) < pairR * pairR) return 1;
    }
  }
  return 2;
}

bool isShrubAccepted(vec2 id, out vec2 pos, out float rMin, out float suit) {
  int st = evalCellStatus(id, pos, rMin, suit);
  if (st == 0) return false;
  if (uOpen > 0.5 && pos.x < 0.0) return true;
  return st == 2;
}

// ---------------------------------------------------------------------------
// Atmospheric sky (high-desert rain-shadow afternoon)
// ---------------------------------------------------------------------------
vec3 sky(vec3 v, vec3 sun, float loopRad) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);

  vec3 zenith  = vec3(0.052, 0.165, 0.41);
  vec3 horizon = vec3(0.77, 0.72, 0.61);
  vec3 col = mix(horizon, zenith, pow(sat(y), 0.45));
  col += vec3(0.58, 0.34, 0.14) * pow(s, 5.0) * (1.0 - 0.52 * sat(y));

  vec2 q = v.xz / (y + 0.068);
  vec2 drift = vec2(0.08 * sin(loopRad), 0.05 * cos(loopRad));
  q = R2 * q * vec2(0.52, 1.55) + vec2(32.0, -14.0) + drift;
  float cl = 0.62 * fbm4(q * 0.48) + 0.26 * fbm3(q * 1.65 + vec2(2.4, -1.7)) + 0.12 * vnoise(q * 6.5);
  float clSun = 0.62 * fbm4((q + sun.xz * 0.12) * 0.48) + 0.26 * fbm3((q + sun.xz * 0.12) * 1.65 + vec2(2.4, -1.7));
  float vapor = band(0.50, 0.72, cl) * band(0.015, 0.18, y);
  float lit = sat(0.46 + 1.85 * (cl - clSun) + 0.35 * sq(s));
  vec3 cShadow = vec3(0.40, 0.45, 0.56);
  vec3 cSun    = vec3(1.25, 1.10, 0.90);
  col = mix(col, mix(cShadow, cSun, lit), vapor * 0.80);
  col += vec3(0.52, 0.34, 0.16) * pow(s, 22.0) + vec3(1.65, 1.32, 0.92) * band(0.9992, 0.99992, s);
  return col;
}

// ---------------------------------------------------------------------------
// Steppe terrain materials (alkali playa, alluvial gravel, weathered badland strata)
// ---------------------------------------------------------------------------
vec3 steppeMaterial(vec3 p, vec3 N, float px, out int landType) {
  vec2 q = p.xz;
  float d = basinDist(q);
  float fine = fbm4(q * 1.45);
  float grain = fbm3(q * 6.5);
  float detailFade = 1.0 - band(0.025, 0.18, px);

  // 1. Pale alkali-silted playa crust with fine desiccated polygonal mud cracks
  vec3 alkaliLight = vec3(0.54, 0.49, 0.40);
  vec3 alkaliCrack = vec3(0.30, 0.25, 0.185);
  float crackPat = band(0.16, 0.40, ridge(q * 2.4));
  vec3 playa = mix(alkaliCrack, alkaliLight, 0.46 + 0.54 * crackPat) * (0.90 + 0.14 * fine);

  // 2. Alluvial sandy loam, caliche gravel & fine desert pavement (crisp, non-blotchy)
  vec3 sandyLoam = mix(vec3(0.28, 0.215, 0.14), vec3(0.42, 0.34, 0.225), fine);
  vec3 darkCrust = vec3(0.155, 0.132, 0.095);
  float crustMask = band(0.48, 0.78, fbm4(q * 0.58 + vec2(3.7, -6.1))) * band(0.78, 0.96, N.y);
  vec3 bench = mix(sandyLoam, darkCrust, crustMask * 0.34);
  float pebble = band(0.58, 0.82, vnoise(q * 18.0)) * detailFade;
  bench = mix(bench, vec3(0.50, 0.45, 0.37), pebble * 0.36);
  bench *= 0.90 + 0.20 * grain * detailFade;

  // Subtle cured golden grass thatch on bench swales
  float dryGrass = band(0.38, 0.72, fbm3(q * 0.18 + vec2(-5.2, 8.1))) * band(4.2, 10.0, d) * band(0.75, 0.95, N.y);
  vec3 grassTint = mix(vec3(0.26, 0.21, 0.10), vec3(0.36, 0.29, 0.135), grain);
  bench = mix(bench, grassTint, dryGrass * 0.48);

  // 3. Natural weathered badland sedimentary strata (non-periodic bentonite, sandstone & muted ironstone)
  float yS = p.y * 0.55 + 0.65 * fbm3(q * 0.075 + vec2(2.1, -3.4));
  float stratN1 = vnoise(vec2(yS * 1.45, 1.3));
  float stratN2 = vnoise(vec2(yS * 3.85 + 7.2, 4.9));
  float caprock = band(10.5, 14.2, p.y);
  vec3 buffSand  = vec3(0.45, 0.35, 0.235);
  vec3 paleAsh   = vec3(0.54, 0.49, 0.41);
  vec3 ironClay  = vec3(0.33, 0.175, 0.112);
  vec3 darkRim   = vec3(0.24, 0.175, 0.125);
  vec3 bluffCol = mix(buffSand, paleAsh, band(0.35, 0.72, stratN1));
  bluffCol = mix(bluffCol, ironClay, band(0.58, 0.84, stratN2) * 0.68);
  bluffCol = mix(bluffCol, darkRim, caprock * 0.55);
  // Slope-wash talus dust softens strata on gentler aprons & flutes
  float washDust = band(0.68, 0.92, N.y) * (1.0 - caprock * 0.7);
  bluffCol = mix(bluffCol, vec3(0.42, 0.35, 0.25), washDust * 0.58);
  bluffCol *= 0.80 + 0.34 * ridge(q * 0.48 + vec2(0.0, p.y * 0.32));

  float isPlaya = 1.0 - band(2.8, 6.2, d);
  float isBluff = sat((1.0 - band(0.56, 0.86, N.y)) + band(6.2, 11.8, p.y) * (1.0 - band(0.84, 0.96, N.y)));
  vec3 col = mix(bench, playa, isPlaya);
  col = mix(col, bluffCol, isBluff);

  // Distant rain-shadow peaks: cool atmospheric dusty sage-slate
  float farMtn = band(140.0, 270.0, length(q - vec2(0.0, 45.0)));
  vec3 mtnCol = mix(vec3(0.16, 0.18, 0.19), vec3(0.30, 0.27, 0.24), band(0.45, 0.85, N.y));
  col = mix(col, mtnCol, farMtn * 0.86);

  if (isBluff > 0.45) landType = 2;
  else if (isPlaya > 0.5) landType = 0;
  else landType = 1;
  return col;
}

// ---------------------------------------------------------------------------
// Sagebrush geometry: gnarled shreddy stems + finely broken silvery-green sprays
// ---------------------------------------------------------------------------
bool hitWoodSegment(vec3 o, vec3 v, vec3 a, vec3 b, float r0, float r1,
                    inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId, inout float occl) {
  vec3 axis = b - a;
  float L = length(axis);
  if (L < 0.001) return false;
  axis /= L;
  vec3 q = o - a;
  float oy = dot(q, axis), dy = dot(v, axis);
  vec3 ox = q - oy * axis, dx = v - dy * axis;
  float k = (r1 - r0) / L, r = r0 + k * oy;
  float A = dot(dx, dx) - k * k * dy * dy;
  float B = dot(ox, dx) - k * dy * r;
  float C = dot(ox, ox) - r * r;
  float disc = B * B - A * C;
  if (disc <= 0.0 || abs(A) < 1e-6) return false;
  float at = (-B - sqrt(disc)) / A;
  float y = oy + dy * at;
  if (at <= 0.015 || at >= tBest || y < 0.0 || y > L) return false;
  vec3 rad = normalize(ox + dx * at + vec3(1e-5));
  float shred = vnoise(vec2(atan(rad.z, rad.x) * 5.0, y * 18.0));
  tBest = at;
  nBest = normalize(rad - axis * k + 0.20 * (shred - 0.5) * cross(axis, rad));
  cBest = mix(vec3(0.11, 0.095, 0.080), vec3(0.24, 0.22, 0.185), shred);
  matId = 1;
  occl = sat(0.38 + 0.58 * (y / L));
  return true;
}

// Fine porous Artemisia foliage cluster (crisp leaf-twig micro-porosity & feathery edges)
bool hitFoliageLobe(vec3 o, vec3 v, vec3 center, vec3 radii, vec3 baseCol, float seed, bool fineMode,
                    inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId, inout float occl) {
  vec3 q = (o - center) / radii;
  vec3 d = v / radii;
  float A = dot(d, d);
  float B = dot(q, d);
  float disc = B * B - A * (dot(q, q) - 1.0);
  if (disc <= 0.0) return false;
  float sqD = sqrt(disc);
  float t0 = max(0.015, (-B - sqD) / A);
  float t1 = min(tBest, (-B + sqD) / A);
  if (t1 <= t0) return false;

  int steps = fineMode ? 14 : 8;
  float dt = max(0.016, (t1 - t0) / float(steps));
  float at = t0 + 0.18 * dt;
  bool found = false;
  vec3 rad = vec3(0.0), pos = vec3(0.0);
  float leafVal = 0.0;

  for (int i = 0; i < 14; i++) {
    if (i >= steps || at >= t1) break;
    rad = q + d * at;
    pos = o + v * at;
    float r2 = dot(rad, rad);
    float az = atan(rad.z, rad.x);
    float scallop = 0.5 + 0.5 * cos(az * 5.0 + seed * 9.3 + 2.6 * rad.y);
    // Multi-frequency feathery sagebrush twig & micro-leaf clusters
    vec2 fuv = pos.xz * 7.2 + pos.y * vec2(4.4, -5.8) + seed * 17.0;
    float clump = 0.48 * vnoise(fuv) + 0.34 * vnoise(fuv * 2.4 + vec2(4.1, -7.2)) +
                  0.18 * vnoise(fuv * 5.6 + vec2(-9.3, 3.1));
    float micro = fineMode ? 0.28 * (vnoise(fuv * 11.5) - 0.5) : 0.0;
    float fill = 1.0 - r2 - 0.32 * (1.0 - scallop) * length(rad.xz);
    if (fill > 0.24 + (clump - 0.46) * 1.38 + micro) {
      found = true;
      leafVal = clump + micro;
      break;
    }
    at += dt;
  }
  if (!found) return false;

  vec3 g = normalize(rad / radii);
  vec2 nf = pos.xz * 14.0 + pos.y * vec2(8.5, -10.5) + seed * 11.0;
  vec3 jitterN = vec3(vnoise(nf) - 0.5, vnoise(nf + 9.3) - 0.5, vnoise(nf - 6.7) - 0.5);
  nBest = normalize(g + vec3(0.0, 0.22, 0.0) + 1.65 * jitterN);
  float outer = sat(0.42 * length(rad) + 0.58 * (rad.y * 0.5 + 0.5));
  float twigSpeck = vnoise(pos.xz * 26.0 + pos.y * 22.0 + seed * 5.0);
  // Crisp sunlit dusty-silver tips vs deep shadowy inner crevices
  cBest = mix(baseCol * 0.36, baseCol * vec3(1.22, 1.20, 1.14), outer) *
          (0.56 + 0.66 * sat(leafVal) + 0.22 * twigSpeck);
  occl = sat(0.24 + 0.76 * outer);
  matId = 2;
  tBest = at;
  return true;
}

bool intersectShrub(vec3 o, vec3 v, vec2 id, vec2 posXZ, float suit, float loopRad, bool shadowOnly,
                    inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId,
                    inout float occl, inout int tierOut) {
  float groundY = height(posXZ);
  float s1 = hash(id + vec2(2.3, 9.7));
  float s2 = hash(id + vec2(31.1, 4.9));
  float s3 = hash(id + vec2(19.4, 53.2));

  float vigor = mix(0.62, 1.24, s1) * mix(0.75, 1.12, suit);
  float H = (0.58 + 0.52 * s2) * vigor;
  float R = (0.50 + 0.44 * s3) * vigor;

  float windPhase = loopRad + 0.25 * posXZ.x + 0.18 * posXZ.y;
  vec2 sway = vec2(0.028, 0.015) * H * (sin(windPhase) + 0.35 * sin(2.0 * windPhase + s1 * TAU));

  vec3 bCenter = vec3(posXZ.x + sway.x * 0.5, groundY + H * 0.52, posXZ.y + sway.y * 0.5);
  float bRad = max(R * 1.24, H * 0.74) + 0.14;
  vec3 oc = o - bCenter;
  float proj = dot(oc, v);
  float disc = proj * proj - (dot(oc, oc) - bRad * bRad);
  if (disc < 0.0) return false;
  float sqD = sqrt(disc);
  float tNear = -proj - sqD;
  if (tNear > tBest || (-proj + sqD) < 0.015) return false;

  float dWash = basinDist(posXZ);
  bool isRabbitbrush = (dWash < 9.5 && s3 > 0.80);
  vec3 sageCol = mix(vec3(0.15, 0.20, 0.155), vec3(0.24, 0.27, 0.215), s2);
  vec3 rabbitCol = mix(vec3(0.32, 0.30, 0.095), vec3(0.46, 0.38, 0.090), s1);
  vec3 leafCol = isRabbitbrush ? rabbitCol : sageCol;

  float distFromCam = max(0.0, tNear);
  bool nearWood = !shadowOnly && (distFromCam < (uReference ? 44.0 : 30.0));
  bool fineLobe = !shadowOnly && (distFromCam < (uReference ? 54.0 : 36.0));
  bool hitAny = false;

  if (nearWood) {
    vec3 root = vec3(posXZ.x, groundY - 0.05, posXZ.y);
    float ang0 = s1 * TAU;
    for (int k = 0; k < 3; k++) {
      float a = ang0 + float(k) * 2.094 + 0.45 * (hash(id + float(k) * 7.1) - 0.5);
      vec2 dir2 = vec2(cos(a), sin(a));
      vec3 mid = root + vec3(dir2.x * R * 0.34, H * (0.40 + 0.12 * float(k & 1)), dir2.y * R * 0.34);
      vec3 tip = mid + vec3(dir2.x * R * 0.38 + sway.x * 0.6, H * 0.32, dir2.y * R * 0.38 + sway.y * 0.6);
      float rBase = 0.038 * vigor * (k == 0 ? 1.15 : 0.88);
      if (hitWoodSegment(o, v, root, mid, rBase, rBase * 0.64, tBest, nBest, cBest, matId, occl))
        hitAny = true;
      if (hitWoodSegment(o, v, mid, tip, rBase * 0.60, rBase * 0.26, tBest, nBest, cBest, matId, occl))
        hitAny = true;
    }
  }

  int nLobes = (distFromCam < 58.0 && !shadowOnly) ? 4 : 1;
  float baseAng = s2 * TAU;
  for (int l = 0; l < 4; l++) {
    if (l >= nLobes) break;
    float lf = float(l);
    vec3 lCenter, lRad;
    if (nLobes == 1) {
      lCenter = vec3(posXZ.x + sway.x, groundY + H * 0.58, posXZ.y + sway.y);
      lRad = vec3(R * 0.94, H * 0.45, R * 0.88);
    } else {
      float la = baseAng + lf * 1.62 + 0.35 * (s3 - 0.5);
      float off = (l == 0 ? 0.10 : 0.44) * R;
      float ly = groundY + H * (l == 0 ? 0.70 : (l == 1 ? 0.54 : (l == 2 ? 0.49 : 0.60)));
      lCenter = vec3(posXZ.x + cos(la) * off + sway.x, ly, posXZ.y + sin(la) * off + sway.y);
      float sc = (l == 0 ? 0.64 : 0.50);
      lRad = vec3(R * sc * (0.9 + 0.2 * s1), H * (l == 0 ? 0.35 : 0.29), R * sc * (0.88 + 0.24 * s3));
    }
    if (hitFoliageLobe(o, v, lCenter, lRad, leafCol, s1 + lf * 0.37, fineLobe,
                       tBest, nBest, cBest, matId, occl)) {
      hitAny = true;
    }
  }

  if (hitAny) tierOut = nearWood ? 2 : (nLobes > 1 ? 1 : 0);
  return hitAny;
}

bool traceShrubs(vec3 o, vec3 v, float tMax, float loopRad, bool shadowOnly,
                 out float tBest, out vec3 nBest, out vec3 cBest, out int matId,
                 out float occl, out int tierOut) {
  tBest = min(tMax, shadowOnly ? 26.0 : 148.0);
  nBest = vec3(0.0, 1.0, 0.0);
  cBest = vec3(0.2);
  matId = 0;
  occl = 1.0;
  tierOut = 0;
  bool hit = false;

  vec2 dir = v.xz;
  if (length(dir) < 1e-4) return false;
  vec2 invDir = 1.0 / max(abs(dir), vec2(1e-5));
  vec2 stepDir = sign(dir);
  vec2 cell = floor(o.xz / SHRUB_CELL);
  vec2 nextBound = (cell + max(stepDir, vec2(0.0))) * SHRUB_CELL;
  vec2 tNext = (nextBound - o.xz) / (dir + vec2(1e-7) * (1.0 - abs(stepDir)));
  vec2 tDelta = SHRUB_CELL * invDir;

  int maxSteps = shadowOnly ? 14 : (uReference ? 58 : 44);
  for (int i = 0; i < 58; i++) {
    if (i >= maxSteps) break;
    float tCell = min(tNext.x, tNext.y);
    vec2 posXZ; float rMin, suit;
    if (isShrubAccepted(cell, posXZ, rMin, suit)) {
      if (intersectShrub(o, v, cell, posXZ, suit, loopRad, shadowOnly,
                         tBest, nBest, cBest, matId, occl, tierOut))
        hit = true;
    }
    vec2 sideCell = cell + (tNext.x < tNext.y ? vec2(0.0, stepDir.y) : vec2(stepDir.x, 0.0));
    if (!shadowOnly && isShrubAccepted(sideCell, posXZ, rMin, suit)) {
      if (intersectShrub(o, v, sideCell, posXZ, suit, loopRad, shadowOnly,
                         tBest, nBest, cBest, matId, occl, tierOut))
        hit = true;
    }
    if (tCell > tBest) break;
    if (tNext.x < tNext.y) { cell.x += stepDir.x; tNext.x += tDelta.x; }
    else { cell.y += stepDir.y; tNext.y += tDelta.y; }
  }
  return hit;
}

void traceBunchgrass(vec3 o, vec3 v, vec3 sun, vec3 sunCol, vec3 skyAmb,
                     float tTerrain, float vis, float loopRad, inout vec3 color) {
  if (tTerrain > 18.0) return;
  float startT = max(0.3, tTerrain - 2.6);
  vec3 from = o + v * startT;
  float cellS = 0.62;
  vec2 dir = v.xz;
  if (length(dir) < 1e-4) return;
  vec2 id = floor(from.xz / cellS);
  vec2 stepDir = sign(dir);
  vec2 tDelta = cellS / max(abs(dir), vec2(1e-5));
  vec2 nextT = ((id + max(stepDir, vec2(0.0))) * cellS - from.xz) / (dir + vec2(1e-7));
  float bestT = tTerrain - startT;
  vec3 bestCol = color;

  for (int i = 0; i < 12; i++) {
    vec2 cPos = (id + 0.20 + 0.60 * hash2(id + vec2(7.3, 19.1))) * cellS;
    float dWash = basinDist(cPos);
    float s = hash(id + vec2(4.2, -11.8));
    if (dWash > 3.8 && s > 0.34) {
      float g = height(cPos);
      float sway = 0.055 * sin(loopRad + cPos.x * 0.5 + cPos.y * 0.4 + s * TAU);
      for (int b = 0; b < 3; b++) {
        float B = float(b);
        float ang = s * TAU + B * 2.09 + hash(id + B * 5.3);
        vec2 d2 = vec2(cos(ang), sin(ang));
        vec2 side = vec2(-d2.y, d2.x);
        float bh = (0.16 + 0.22 * s) * (0.75 + 0.35 * hash(id - B));
        float denom = dot(v.xz, side);
        if (abs(denom) < 0.05) continue;
        vec2 off = cPos - from.xz + d2 * 0.03 * (B - 1.0);
        float at = dot(off, side) / denom;
        if (at <= 0.0 || at >= bestT) continue;
        vec3 hp = from + v * at;
        float u = (hp.y - g) / bh;
        if (u < 0.0 || u > 1.0) continue;
        float along = dot(hp.xz - (cPos + d2 * 0.03 * (B - 1.0)), d2) - (0.16 * bh + sway) * u * u;
        float w = 0.017 * (1.0 - 0.78 * u);
        if (abs(along) > w) continue;
        bestT = at;
        vec3 bn = normalize(vec3(side.x, 0.38, side.y) * (denom < 0.0 ? 1.0 : -1.0));
        vec3 bCol = mix(vec3(0.20, 0.16, 0.07), vec3(0.46, 0.36, 0.15), u * 0.8 + 0.2 * s);
        float back = pow(sat(dot(v, sun)), 3.0) * 0.75;
        bestCol = bCol * (skyAmb * (0.50 + 0.50 * bn.y) +
                          sunCol * vis * (max(0.0, dot(bn, sun)) * 0.80 + 0.18 + back));
      }
    }
    if (nextT.x < nextT.y) { id.x += stepDir.x; nextT.x += tDelta.x; }
    else { id.y += stepDir.y; nextT.y += tDelta.y; }
  }
  color = bestCol;
}

float shrubContactAO(vec2 q) {
  vec2 baseCell = floor(q / SHRUB_CELL);
  float ao = 1.0;
  for (int dy = -1; dy <= 1; dy++) {
    for (int dx = -1; dx <= 1; dx++) {
      vec2 cid = baseCell + vec2(float(dx), float(dy));
      vec2 posXZ; float rMin, suit;
      if (!isShrubAccepted(cid, posXZ, rMin, suit)) continue;
      float rad = 0.95 * mix(0.65, 1.15, hash(cid + vec2(2.3, 9.7)));
      ao = min(ao, band(0.10, rad, length(q - posXZ)));
    }
  }
  return mix(0.42, 1.0, ao);
}

vec3 debugRejectionOverlay(vec2 q, vec3 N, vec3 sun) {
  float shade = 0.32 + 0.68 * sat(dot(N, sun));
  float suitHere = shrubSuitability(q);
  vec3 base = mix(vec3(0.14, 0.16, 0.19), vec3(0.27, 0.26, 0.23), band(0.28, 0.45, suitHere)) * shade;

  vec2 c0 = floor(q / SHRUB_CELL);
  for (int dy = -1; dy <= 1; dy++) {
    for (int dx = -1; dx <= 1; dx++) {
      vec2 cid = c0 + vec2(float(dx), float(dy));
      vec2 posXZ; float rMin, suit;
      int st = evalCellStatus(cid, posXZ, rMin, suit);
      if (st == 0) continue;
      float dist = length(q - posXZ);
      if (st == 2) {
        float halfR = 0.5 * rMin;
        float ring = 1.0 - band(0.04, 0.11, abs(dist - halfR));
        float fill = (1.0 - band(0.0, halfR, dist)) * 0.24;
        float dotC = 1.0 - band(0.16, 0.26, dist);
        base = mix(base, vec3(0.08, 0.72, 0.85), fill + ring * 0.85);
        base = mix(base, vec3(0.12, 0.96, 0.45), dotC);
      } else if (st == 1) {
        float dotR = 1.0 - band(0.14, 0.24, dist);
        float ringR = (1.0 - band(0.03, 0.08, abs(dist - 0.5 * rMin))) * 0.48;
        base = mix(base, vec3(0.95, 0.26, 0.14), ringR);
        base = mix(base, vec3(1.0, 0.52, 0.10), dotR);
      }
    }
  }
  if (uOpen > 0.5) {
    float line = 1.0 - band(0.06, 0.16, abs(q.x));
    base = mix(base, vec3(1.0, 0.95, 0.35), line * 0.85);
  }
  return base;
}

// ACES fitted transform (Stephen Hill, Baking Lab, MIT)
vec3 aces(vec3 x) {
  const mat3 m1 = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777);
  const mat3 m2 = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602);
  vec3 v = m1 * x;
  vec3 a = v * (v + 0.0245786) - 0.000090537;
  vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(m2 * (a / b), 0.0, 1.0);
}

void main() {
  float loopPhase = fract(uTime / 3.0);
  float loopRad = TAU * loopPhase;

  int viewMode = (uView == 0 && uCamMode == 1) ? 1 : uView;
  vec3 eye = EYE, look = LOOK;
  if (viewMode == 1) { eye = CLOSE; look = CLOOK; }
  else if (viewMode == 2) { eye = REVERSE; look = RLOOK; }

  bool customCam = length(uEye - uTarget) > 0.001;
  if (customCam) { eye = uEye; look = uTarget; }
  else { eye.y += height(eye.xz); look.y += height(look.xz); }

  vec3 f = normalize(look - eye);
  vec3 right = normalize(cross(abs(f.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), f));
  vec3 up = cross(f, right);
  eye += uSlide * right;
  if (!customCam) eye.y = max(eye.y, height(eye.xz) + 0.65);

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  float fovScale = (viewMode == 1) ? 0.44 : 0.52;
  vec3 v = normalize(f + fovScale * (uv.x * right + uv.y * up));

  vec3 sun = normalize(SUN_DEF);
  vec3 sunCol = vec3(2.30, 1.78, 1.24);
  vec3 skyAmb = vec3(0.28, 0.36, 0.48);
  vec3 bounceCol = vec3(0.24, 0.18, 0.11);

  if (uLightMode == 2) {
    sun = normalize(vec3(0.92, 0.16, -0.36));
    sunCol = vec3(2.55, 1.60, 0.88);
    skyAmb = vec3(0.24, 0.32, 0.44);
  } else if (uLightMode == 3) {
    sun = normalize(vec3(-0.24, 0.18, 0.95));
    sunCol = vec3(2.65, 1.56, 0.82);
    skyAmb = vec3(0.26, 0.34, 0.48);
  } else if (uLight == 1) {
    sun = normalize(vec3(0.28, 0.90, -0.33));
    sunCol = vec3(1.65, 1.60, 1.48);
  } else if (uLight == 2) {
    sun = normalize(vec3(0.82, 0.22, 0.52));
    sunCol = vec3(2.40, 1.64, 0.96);
  }
  sunCol *= (1.0 + 0.055 * sin(loopRad));

  float t = 0.0, lo = 0.0;
  bool hit = false;
  float ceiling = 115.0;
  if (eye.y > ceiling) t = v.y < 0.0 ? (eye.y - ceiling) / -v.y : FAR + 1.0;
  int maxSteps = uReference ? 460 : 280;
  float slopeBound = uReference ? SLOPE * 1.45 : SLOPE;
  for (int i = 0; i < 460; i++) {
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * v;
    if (p.y > ceiling + 0.1 && v.y >= 0.0) { t = FAR + 1.0; break; }
    float gap = p.y - height(p.xz);
    if (gap <= 0.0) { hit = true; break; }
    lo = t;
    float minS = (uReference ? 0.012 : 0.025) + t * (uReference ? 0.0012 : 0.0024);
    float safeS = gap / (0.18 + max(0.0, -v.y) + slopeBound * length(v.xz));
    t += max(minS, min(safeS, FAR * 0.016));
  }

  vec3 color = sky(v, sun, loopRad);
  float tTerrain = hit ? t : FAR;

  if (hit) {
    int refineSteps = uReference ? 8 : 6;
    for (int i = 0; i < 8; i++) {
      if (i >= refineSteps) break;
      float m = 0.5 * (t + lo);
      if ((eye + m * v).y > height((eye + m * v).xz)) lo = m;
      else t = m;
    }
    tTerrain = t;
    vec3 p = eye + t * v;
    vec2 q = p.xz;
    float footprint = max(0.0005, t / uResolution.y);
    float eps = max(0.018, footprint * 0.75);
    vec3 N = terrainNormal(q, eps);

    int landType = 1;
    vec3 albedo = steppeMaterial(p, N, footprint, landType);

    float bumpFade = 1.0 - band(0.08, 0.55, footprint);
    vec2 bq = q * 4.2 + vec2(p.y * 1.2, 0.0);
    N = normalize(N + bumpFade * 0.22 * vec3(vnoise(bq + vec2(0.12, 0.0)) - vnoise(bq - vec2(0.12, 0.0)),
                                             0.0,
                                             vnoise(bq + vec2(0.0, 0.12)) - vnoise(bq - vec2(0.0, 0.12))));

    float vis = 1.0;
    float reach = 0.14;
    for (int i = 0; i < 44; i++) {
      vec3 sp = p + sun * reach;
      float g = sp.y - height(sp.xz);
      vis = min(vis, sat(0.5 + g / (0.04 + reach * 0.055)));
      if (vis < 0.005 || reach > 180.0) break;
      reach += clamp(g * 0.58, reach * 0.11 + 0.05, reach * 0.26 + 1.8);
    }

    if (vis > 0.02 && t < 115.0) {
      float sT, sOcc; vec3 sN, sC; int sMat, sTier;
      if (traceShrubs(p + N * 0.05, sun, 18.0, loopRad, true, sT, sN, sC, sMat, sOcc, sTier))
        vis *= 0.24;
    }

    float cloudShade = 0.88 + 0.12 * vnoise(q * 0.022 + vec2(0.45 * sin(loopRad), 0.35 * cos(loopRad)));
    float nd = max(dot(N, sun), 0.0);
    float ao = shrubContactAO(q);
    vec3 illum = skyAmb * (0.48 + 0.52 * N.y) * ao +
                 bounceCol * (0.50 - 0.50 * N.y) +
                 sunCol * nd * vis * cloudShade;
    color = albedo * illum;

    if (uDebug == 0) {
      traceBunchgrass(eye, v, sun, sunCol, skyAmb, tTerrain, vis, loopRad, color);
    }

    if (uOpen > 0.5 && uDebug == 0) {
      float seam = 1.0 - band(0.05, 0.16, abs(q.x));
      color = mix(color, vec3(0.95, 0.85, 0.38) * 1.1, seam * 0.55);
    }

    float haze = 1.0 - exp(-t / HAZE);
    vec3 fogCol = mix(vec3(0.56, 0.51, 0.44), sky(vec3(v.x, 0.045, v.z), sun, loopRad) * 0.86, 0.58);
    color = mix(color, fogCol, haze);

    if (uDebug == 1) {
      color = debugRejectionOverlay(q, N, sun);
    } else if (uDebug == 2) {
      vec3 landCol = (landType == 0) ? vec3(0.84, 0.72, 0.34) :
                     (landType == 2) ? vec3(0.76, 0.28, 0.18) : vec3(0.32, 0.42, 0.28);
      float contour = 1.0 - band(0.03, 0.10, abs(fract(p.y * 0.5) - 0.5));
      color = mix(landCol * (0.42 + 0.58 * sat(dot(N, sun))), vec3(0.95), contour * 0.28);
    }
  } else if (uDebug != 0) {
    color = vec3(0.10, 0.12, 0.16);
  }

  float shrubT, shrubOcc; vec3 shrubN, shrubC; int shrubMat, shrubTier;
  if (traceShrubs(eye, v, tTerrain, loopRad, false, shrubT, shrubN, shrubC, shrubMat, shrubOcc, shrubTier)) {
    vec3 sp = eye + v * shrubT;
    float shVis = 1.0;
    for (int j = 1; j <= 5; j++) {
      float r = float(j * j) * 1.1;
      if ((sp + sun * r).y < height((sp + sun * r).xz)) { shVis = 0.22; break; }
    }
    float diff = max(0.0, dot(shrubN, sun));
    float wrap = sat((dot(shrubN, sun) + 0.42) / 1.42);
    float dTerm = (shrubMat == 2) ? wrap : diff;
    float rim = pow(sat(1.0 - abs(dot(shrubN, -v))), 2.5) * (shrubMat == 2 ? 0.32 : 0.0);
    float back = pow(sat(dot(v, sun)), 3.0) * (shrubMat == 2 ? 0.58 : 0.0);
    vec3 amb = skyAmb * (0.54 + 0.46 * shrubN.y) * shrubOcc + bounceCol * (0.5 - 0.5 * shrubN.y) * 0.85;
    vec3 sCol = shrubC * (amb + sunCol * shVis * (0.12 + 0.88 * dTerm) * shrubOcc) +
                shrubC * vec3(1.25, 1.22, 1.08) * (back * (0.35 + 0.65 * shVis) + rim * 0.45);

    float haze = 1.0 - exp(-shrubT / HAZE);
    vec3 fogCol = mix(vec3(0.56, 0.51, 0.44), sky(vec3(v.x, 0.045, v.z), sun, loopRad) * 0.86, 0.58);
    color = mix(sCol, fogCol, haze);

    if (uDebug == 1) {
      vec2 cid = floor(sp.xz / SHRUB_CELL);
      vec2 ptmp; float rtmp, stmp;
      int st = evalCellStatus(cid, ptmp, rtmp, stmp);
      vec3 tag = (st == 2) ? vec3(0.14, 0.88, 0.52) : vec3(0.98, 0.42, 0.14);
      color = tag * (0.45 + 0.55 * wrap);
    } else if (uDebug == 2) {
      vec3 tierCol = (shrubTier == 2) ? vec3(0.15, 0.86, 0.92) :
                     (shrubTier == 1) ? vec3(0.45, 0.90, 0.25) : vec3(0.95, 0.78, 0.22);
      color = tierCol * (0.42 + 0.58 * wrap);
    }
  }

  if (uDebug == 0) color = aces(color * 1.12);
  vec3 outCol = pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2));
  if (uLightMode == 1 && uDebug == 0) {
    float g = dot(outCol, vec3(0.2126, 0.7152, 0.0722));
    outCol = vec3(g);
  }
  fragColor = vec4(outCol, 1.0);
}
