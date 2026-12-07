#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-46-alpine-cushion-exposure
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// Polynomial smooth minimum adapted from Inigo Quilez (MIT).
// Alpine fellfield periglacial geomorphology, topographic + boulder-lee wind shelter,
// snow-persistence niche filter, crevice cushion placement, clonal flowering rings,
// and windward dieback scour are original derivations.
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// High-alpine fellfield (~3000 m): frost-shattered granite/gneiss blockfields (felsenmeer),
// wind-scoured gravel pavement, persistent lee-hollow snowbanks, and distant glaciated peaks.
// Local slope, topographic + boulder-lee wind shelter, and snow persistence govern deterministic
// world-space placement of ellipsoid cushion plants (Silene acaulis / Saxifraga) inside
// boulder crevices, complete with clonal flowering rings and bare windward scour crescents.
// World coordinates in metres; +Y up. See terrain/README.md.
//
// Controls (all optional; uResolution alone renders the hero frame):
//   uView      : 0 = hero fellfield overlook across blockfield, snowbank & alpine peaks,
//                1 = close-up on boulder-crevice cushion hummocks, clonal flowering rings & scour,
//                2 = reverse view from snowbank rim looking back up the rocky fellfield shoulder
//   uCamMode   : 1 = close-up framing (aliases uView == 1 when uView == 0)
//   uLightMode : 0 = crisp high-alpine morning sun, 1 = strict neutral grayscale (R==G==B),
//                2 = low grazing raking light across boulders & cushions, 3 = backlit alpine glow
//   uLight     : 0 = default sun, 1 = high midday alpine sun, 2 = alternate warm low side sun
//   uOpen      : > 0.5 recedes persistent snowbanks (late-summer melt) to expose snowbed limits
//   uDebug     : 0 = beauty,
//                1 = microclimate niche diagnostic (R = wind scour exposure, B = snow persistence,
//                    G/gold = combined slope/lee/snow cushion habitat suitability),
//                2 = landform & cushion structure diagnostic (blockfield boulders, scree pavement,
//                    snowbanks, cushion vegetative dome / clonal flower ring / wind-scour scar)
//   uSlide     : lateral camera translation in metres
//   uReference : finer terrain/boulder/cushion traversal and micro-rosette detail
//   uTime      : elapsed seconds (seamless 3.0s spindrift & cloud-veil loop; hero at t = 1.2)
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
// Alpine Fellfield Geomorphology, Snow Persistence & Wind Direction (metres)
// ---------------------------------------------------------------------------
const float FAR   = 1100.0;
const float SLOPE = 2.55;
const float HAZE  = 780.0;

// Prevailing alpine wind blowing from west-northwest toward east-southeast
// (so boulder lee crevices face obliquely right-and-forward toward hero & close cameras!)
const vec2 WIND_DIR = vec2(0.89443, -0.44721);

const vec3 EYE     = vec3(-2.4, 2.05, -12.4);
const vec3 LOOK    = vec3(1.2, 2.35, 28.0);
// Close-up cleanly frames hero boulder crevices & sculpted cushion hummocks with clonal rings & scour!
const vec3 CLOSE   = vec3(1.95, 1.12, -8.25);
const vec3 CLOOK   = vec3(0.35, 0.25, -4.25);
const vec3 REVERSE = vec3(8.5, 3.6, 26.5);
const vec3 RLOOK   = vec3(-1.2, 1.3, -6.0);
const vec3 SUN_DEF = vec3(-0.68, 0.40, -0.61);

// Frost-shattered fellfield ridge + lee glacial saddle + distant jagged alpine massif on horizon
float rockHeight(vec2 p) {
  // Foreground rocky fellfield ridge sloping down into a sheltered glacial saddle at z ~ 16..42
  float fgShoulder = 2.1 * (1.0 - band(-14.0, 14.0, p.y)) - 0.055 * clamp(p.y, -20.0, 30.0);
  // Exposed wind-blasted crest rising on the left (west, x < -5)
  float westCrest = 2.9 * band(-2.0, -20.0, p.x) * (1.0 - band(18.0, 56.0, p.y));
  // Sheltered concave lee snow-hollow curving across mid-right
  vec2 hRel = (p - vec2(7.8, 19.5)) / vec2(12.0, 13.0);
  float leeHollow = -2.35 * exp(-dot(hRel, hRel) * 0.92);
  // Secondary sheltered snow trough in mid-left
  vec2 h2 = (p - vec2(-8.8, 30.5)) / vec2(10.0, 10.5);
  float leeHollow2 = -1.65 * exp(-dot(h2, h2) * 0.90);

  // Rolling periglacial undulations & patterned stone ribs
  float undul = 1.65 * fbm4(p * 0.042 + vec2(2.3, -4.1)) + 0.36 * ridge(p * 0.14 + vec2(-1.8, 3.2));
  float gravel = 0.10 * fbm3(p * 0.56);

  // Distant glaciated alpine massif placed far out (z in 190..620 m) so jagged snow-streaked
  // peaks pierce the horizon cleanly beneath 40%+ deep high-altitude cobalt sky!
  float farMask = band(165.0, 340.0, p.y);
  // Central glacial col notch framed by jagged pyramidal alpine horn peaks with sharp aretes
  float colNotch = 0.48 + 0.52 * band(28.0, 145.0, abs(p.x - 18.0));
  float areteL = 0.62 * pow(sat(ridge(p * 0.0052 + vec2(1.9, -1.3))), 1.75) +
                 0.38 * pow(sat(ridge(p * 0.0145 + vec2(-3.2, 4.1))), 1.65);
  float areteR = 0.62 * pow(sat(ridge(p * 0.0048 - vec2(2.4, 1.1))), 1.75) +
                 0.38 * pow(sat(ridge(p * 0.0138 + vec2(5.1, -2.7))), 1.65);
  float hornL = exp(-sq((p.x + 155.0) / 112.0)) * 92.0 * areteL;
  float hornR = exp(-sq((p.x - 172.0) / 118.0)) * 104.0 * areteR;
  float midRange = (46.0 * pow(sat(ridge(p * 0.0068 + vec2(3.1, 2.7))), 1.65) +
                    18.0 * pow(sat(ridge(p * 0.017 + vec2(-1.2, 4.3))), 1.5)) * colNotch;
  float distantPeaks = farMask * (midRange + hornL + hornR);

  return fgShoulder + westCrest + leeHollow + leeHollow2 + undul + gravel + distantPeaks;
}

float snowPersistIndex(vec2 p) {
  vec2 hRel = (p - vec2(7.5, 19.2)) / vec2(11.8, 12.6);
  float h1 = exp(-dot(hRel, hRel) * 0.85);
  vec2 h2 = (p - vec2(-8.5, 30.0)) / vec2(10.0, 10.6);
  float h2v = exp(-dot(h2, h2) * 0.88);
  vec2 h3 = (p - vec2(14.0, 4.5)) / vec2(7.0, 10.5);
  float h3v = 0.80 * exp(-dot(h3, h3) * 0.92);

  float hHere = rockHeight(p);
  float hUp = rockHeight(p - WIND_DIR * 9.0);
  float topoLee = band(-0.1, 2.5, hUp - hHere);

  float driftNoise = fbm3(p * 0.085 + vec2(5.1, -2.9));
  float raw = max(max(h1, h2v * 0.90), h3v) * (0.78 + 0.34 * driftNoise) + 0.22 * topoLee * driftNoise;
  float windScour = band(-3.5, -14.0, p.x) * (1.0 - band(16.0, 38.0, p.y));
  // Keep distant mountain snow confined to couloirs & high elevations without overwhelming fellfield diagnostic
  float alpineSnow = band(180.0, 290.0, p.y) * band(18.0, 56.0, hHere) * (0.45 + 0.55 * driftNoise);
  float meltShift = (uOpen > 0.5) ? 0.17 : 0.0;
  return sat(max(raw - windScour * 0.68, alpineSnow * 0.62) - meltShift);
}

float snowDepth(vec2 p) {
  if (p.y > 140.0) return 0.0; // distant peaks use visual snow-ledge shading, no thick vertical extrusion
  float sp = snowPersistIndex(p);
  float mask = band(0.56, 0.88, sp);
  if (mask <= 0.001) return 0.0;
  vec2 wUV = vec2(dot(p, WIND_DIR), dot(p, vec2(-WIND_DIR.y, WIND_DIR.x)));
  float sastrugi = 0.075 * (fbm3(wUV * vec2(0.32, 1.15)) - 0.5);
  return max(0.0, mask * (0.78 + 0.52 * sp) + sastrugi * mask);
}

float height(vec2 p) {
  return rockHeight(p) + snowDepth(p);
}

vec3 terrainNormal(vec2 q, float eps) {
  vec2 dx = vec2(eps, 0.0);
  float hx = height(q + dx) - height(q - dx);
  float hz = height(q + dx.yx) - height(q - dx.yx);
  return normalize(vec3(-hx, 2.0 * eps, -hz));
}

// ---------------------------------------------------------------------------
// Explicit Hero Foreground Blockfield Cluster (Zero Grid-Edge Clipping!)
// ---------------------------------------------------------------------------
const int NUM_HERO_BLOCKS = 7;
void getHeroBoulder(int i, out vec2 posXZ, out vec3 rad, out float yaw, out float seed) {
  if (i == 0) { posXZ = vec2(-0.55, -4.45); rad = vec3(0.88, 0.54, 0.72); yaw = 0.45; seed = 0.37; return; }
  if (i == 1) { posXZ = vec2(-2.35, -6.75); rad = vec3(0.76, 0.46, 0.62); yaw = 1.25; seed = 0.71; return; }
  if (i == 2) { posXZ = vec2( 1.85, -3.55); rad = vec3(0.82, 0.50, 0.66); yaw = 2.20; seed = 0.53; return; }
  if (i == 3) { posXZ = vec2(-2.85, -2.15); rad = vec3(0.84, 0.52, 0.68); yaw = 0.88; seed = 0.84; return; }
  if (i == 4) { posXZ = vec2( 0.45, -0.65); rad = vec3(0.74, 0.46, 0.60); yaw = 1.72; seed = 0.24; return; }
  if (i == 5) { posXZ = vec2( 3.65, -5.85); rad = vec3(0.72, 0.44, 0.58); yaw = 2.80; seed = 0.62; return; }
  posXZ = vec2(-0.15, -7.85); rad = vec3(0.64, 0.38, 0.52); yaw = 0.22; seed = 0.91;
}

// ---------------------------------------------------------------------------
// Procedural Blockfield Grid (Strictly Inset Inside 3.4m Cells -> Zero Slicing!)
// ---------------------------------------------------------------------------
const float BLOCK_CELL = 3.40;

bool gridBoulderInCell(vec2 id, out vec2 posXZ, out vec3 rad, out float yaw, out float seed) {
  seed = hash(id + vec2(17.3, -29.1));
  // Strict margin [0.30, 0.70] keeps every boulder (>= 1.02 m from cell walls) completely inside its cell!
  posXZ = (id + 0.30 + 0.40 * hash2(id + vec2(-11.4, 23.8))) * BLOCK_CELL;
  // Exclude hero foreground cluster & camera eyes
  if (length(posXZ - vec2(0.0, -4.6)) < 5.0) return false;
  if (length(posXZ - vec2(-2.4, -12.4)) < 2.6) return false;
  if (length(posXZ - vec2(1.95, -8.25)) < 1.8) return false;
  if (posXZ.y < -15.0 || posXZ.y > 56.0 || abs(posXZ.x) > 38.0) return false;
  if (snowDepth(posXZ) > 0.16) return false;

  float fieldDens = fbm3(posXZ * 0.085 + vec2(3.7, -6.2));
  if (seed > mix(0.36, 0.78, fieldDens)) return false;

  float s2 = hash(id + vec2(41.2, 7.9));
  float s3 = hash(id + vec2(9.8, 63.4));
  // Cap max horizontal radius <= 0.80 m so boulder + crevice fits cleanly inside 3.4 m cell
  float sc = mix(0.42, 0.78, s2);
  rad = vec3(sc * (0.90 + 0.18 * s3), sc * (0.48 + 0.24 * seed), sc * (0.76 + 0.22 * (1.0 - s3)));
  yaw = s3 * TAU;
  return true;
}

// ---------------------------------------------------------------------------
// Three Ecological Niche Drivers: Slope, Lee Shelter, Snow Persistence
// ---------------------------------------------------------------------------
float slopeFactor(vec2 p) {
  float h0 = rockHeight(p);
  float sx = rockHeight(p + vec2(0.7, 0.0)) - h0;
  float sz = rockHeight(p + vec2(0.0, 0.7)) - h0;
  float g = length(vec2(sx, sz)) / 0.7;
  return 1.0 - band(0.32, 0.58, g);
}

float evalBoulderWake(vec2 p, vec2 bp, vec3 br) {
  vec2 windSide = vec2(-WIND_DIR.y, WIND_DIR.x);
  vec2 rel = p - bp;
  float along = dot(rel, WIND_DIR);
  float across = abs(dot(rel, windSide));
  float rHoriz = max(br.x, br.z);
  if (along > -0.25 * rHoriz && along < 2.6 * rHoriz && across < 1.35 * rHoriz) {
    return (1.0 - band(0.35 * rHoriz, 2.5 * rHoriz, max(0.0, along))) *
           (1.0 - band(0.55 * rHoriz, 1.35 * rHoriz, across)) *
           band(0.24, 0.58, br.y + 0.16);
  }
  return 0.0;
}

float leeShelter(vec2 p) {
  float h0 = rockHeight(p);
  float hUp1 = rockHeight(p - WIND_DIR * 5.0);
  float hUp2 = rockHeight(p - WIND_DIR * 14.0);
  float topoShel = sat(0.36 + 0.28 * (hUp1 - h0) + 0.12 * (hUp2 - h0));
  float crestPenalty = band(-3.0, -13.5, p.x) * (1.0 - band(14.0, 34.0, p.y));
  topoShel = sat(topoShel - 0.44 * crestPenalty);

  float boulderShel = 0.0;
  // Hero foreground boulders lee wakes
  if (length(p - vec2(0.0, -4.6)) < 8.0) {
    for (int i = 0; i < NUM_HERO_BLOCKS; i++) {
      vec2 bp; vec3 br; float by, bs;
      getHeroBoulder(i, bp, br, by, bs);
      boulderShel = max(boulderShel, evalBoulderWake(p, bp, br));
    }
  }
  // Procedural 3x3 blockfield lee wakes
  vec2 c0 = floor(p / BLOCK_CELL);
  for (int dy = -1; dy <= 1; dy++) {
    for (int dx = -1; dx <= 1; dx++) {
      vec2 bp; vec3 br; float by, bs;
      if (gridBoulderInCell(c0 + vec2(float(dx), float(dy)), bp, br, by, bs)) {
        boulderShel = max(boulderShel, evalBoulderWake(p, bp, br));
      }
    }
  }
  return sat(max(topoShel * 0.58, 0.32 * topoShel + 0.80 * boulderShel));
}

float cushionNiche(vec2 p) {
  float sl = slopeFactor(p);
  float sh = leeShelter(p);
  float sp = snowPersistIndex(p);
  float snowWin = band(0.06, 0.22, sp) * (1.0 - band(0.46, 0.62, sp));
  float shelterDrive = band(0.24, 0.76, sh);
  return sat(sl * shelterDrive * mix(snowWin, 1.0 - band(0.48, 0.62, sp), 0.48 * sh));
}

// ---------------------------------------------------------------------------
// Angular Frost-Shattered Granite/Gneiss Boulder SDF
// ---------------------------------------------------------------------------
float sdAngularBoulder(vec3 p, vec3 rad, float seed) {
  vec3 q = p / rad;
  float k = pow(pow(abs(q.x), 2.8) + pow(abs(q.y), 2.8) + pow(abs(q.z), 2.8), 1.0 / 2.8);
  float d = (k - 0.92) * min(rad.x, min(rad.y, rad.z));
  // Subtle frost-cleaved angular granite facets (never slicing the whole boulder hollow!)
  vec3 n1 = normalize(vec3(0.68, 0.64, 0.35 * sin(seed * 9.0)));
  vec3 n2 = normalize(vec3(-0.58, 0.68, -0.44 * cos(seed * 7.0)));
  vec3 n3 = normalize(vec3(0.22 * cos(seed * 13.0), 0.82, -0.52));
  float p1 = dot(q, n1) - (0.82 + 0.10 * sin(seed * 11.0));
  float p2 = dot(q, n2) - (0.84 + 0.10 * cos(seed * 5.0));
  float p3 = dot(q, n3) - (0.80 + 0.10 * sin(seed * 17.0));
  float planeCut = max(p1, max(p2, p3)) * min(rad.x, min(rad.y, rad.z)) * 0.72;
  d = max(d, planeCut);
  float rough = 0.020 * (fbm3(p.xz * 4.8 + vec2(p.y * 4.0, seed * 19.0)) - 0.5);
  return d + rough;
}

bool intersectBoulder(vec3 o, vec3 v, vec2 posXZ, vec3 rad, float yaw, float seed, bool shadowOnly,
                      inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int objType) {
  float baseY = rockHeight(posXZ) + rad.y * 0.36;
  vec3 center = vec3(posXZ.x, baseY, posXZ.y);
  float boundR = length(rad) * 1.08;
  vec3 oc = o - center;
  float proj = dot(oc, v);
  float disc = proj * proj - (dot(oc, oc) - boundR * boundR);
  if (disc < 0.0) return false;
  float sqD = sqrt(disc);
  float t0 = max(0.015, -proj - sqD);
  float t1 = min(tBest, -proj + sqD);
  if (t1 <= t0) return false;

  float cs = cos(yaw), sn = sin(yaw);
  mat2 rot = mat2(cs, -sn, sn, cs);
  float t = t0;
  int steps = shadowOnly ? 16 : (uReference ? 36 : 26);
  for (int i = 0; i < 36; i++) {
    if (i >= steps || t > t1) break;
    vec3 lp = (o + v * t) - center;
    lp.xz = rot * lp.xz;
    float d = sdAngularBoulder(lp, rad, seed);
    if (d < 0.004) {
      tBest = t;
      if (!shadowOnly) {
        const vec2 k = vec2(1.0, -1.0);
        const float e = 0.006;
        vec3 nLoc = normalize(k.xyy * sdAngularBoulder(lp + k.xyy * e, rad, seed) +
                              k.yyx * sdAngularBoulder(lp + k.yyx * e, rad, seed) +
                              k.yxy * sdAngularBoulder(lp + k.yxy * e, rad, seed) +
                              k.xxx * sdAngularBoulder(lp + k.xxx * e, rad, seed));
        mat2 invRot = mat2(cs, sn, -sn, cs);
        nBest = normalize(vec3((invRot * nLoc.xz).x, nLoc.y, (invRot * nLoc.xz).y));

        vec3 wp = o + v * t;
        float grain = fbm4(wp.xz * 4.2 + vec2(wp.y * 4.5, seed * 7.0));
        float speck = vnoise(wp.xz * 26.0 + wp.y * 22.0);
        // Crystalline pale alpine gneiss/granite with dark mica veins & warm iron weathering
        vec3 granite = mix(vec3(0.14, 0.15, 0.165), vec3(0.35, 0.345, 0.34), grain);
        granite = mix(granite, vec3(0.28, 0.21, 0.15), band(0.58, 0.85, fbm3(wp.xz * 2.5 + seed * 3.0)) * 0.35);
        granite *= 0.84 + 0.32 * speck;
        // Chartreuse Rhizocarpon alpine map lichen + dark umber crustose patches
        float lichMask = band(0.34, 0.72, nBest.y) *
                         band(0.52, 0.74, fbm3(wp.xz * 4.4 + vec2(wp.y * 3.2, seed * 13.0)));
        vec3 mapLichen = mix(vec3(0.24, 0.31, 0.068), vec3(0.40, 0.46, 0.092), speck);
        vec3 darkLichen = vec3(0.072, 0.066, 0.058);
        float dLich = band(0.60, 0.78, fbm3(wp.xz * 5.8 - vec2(wp.y * 4.0, seed * 5.0))) * band(0.2, 0.6, nBest.y);
        cBest = mix(granite, darkLichen, dLich * 0.55);
        cBest = mix(cBest, mapLichen, lichMask * 0.76);
      }
      objType = 1;
      return true;
    }
    t += max(0.003, d * 0.76);
  }
  return false;
}

// ---------------------------------------------------------------------------
// Ellipsoid Alpine Cushion Hummocks (Clonal Flowering Rings + Bare Wind Scour)
// ---------------------------------------------------------------------------
bool intersectCushion(vec3 o, vec3 v, vec2 posXZ, vec3 rad, float seed, float exposure,
                      bool shadowOnly, inout float tBest, inout vec3 nBest, inout vec3 cBest,
                      inout int objType, inout int cushZone) {
  float gY = height(posXZ);
  vec3 gN = terrainNormal(posXZ, 0.16);
  vec3 center = vec3(posXZ.x, gY + rad.y * 0.28, posXZ.y);
  float boundR = max(rad.x, max(rad.y, rad.z)) * 1.20;
  vec3 oc = o - center;
  float proj = dot(oc, v);
  float disc = proj * proj - (dot(oc, oc) - boundR * boundR);
  if (disc < 0.0) return false;
  float sqD = sqrt(disc);
  float t0 = max(0.015, -proj - sqD);
  float t1 = min(tBest, -proj + sqD);
  if (t1 <= t0) return false;

  vec3 cUp = normalize(mix(vec3(0.0, 1.0, 0.0), gN, 0.62));
  vec3 cRight = normalize(cross(vec3(0.0, 0.0, 1.0), cUp));
  vec3 cFwd = cross(cUp, cRight);

  float t = t0;
  int steps = shadowOnly ? 14 : (uReference ? 34 : 24);
  for (int i = 0; i < 34; i++) {
    if (i >= steps || t > t1) break;
    vec3 wp = o + v * t;
    vec3 rel = wp - center;
    vec3 lp = vec3(dot(rel, cRight), dot(rel, cUp), dot(rel, cFwd));
    vec3 q = lp / rad;
    float az = atan(q.z, q.x);
    // Packed velvety cushion dome (3D rosette relief so vertical margins stay crisp, zero stretching!)
    vec2 r3 = lp.xz * 26.0 + vec2(lp.y * 16.0, -lp.y * 14.0) + seed * 31.0;
    float lobe = 0.085 * sin(az * 5.0 + seed * 11.0) + 0.050 * cos(az * 8.0 - seed * 7.0);
    float ros = 0.016 * (vnoise(r3) - 0.5) + 0.010 * (vnoise(r3 * 2.1 - seed * 17.0) - 0.5);
    float dEll = (length(q) - (1.0 + lobe)) * min(rad.x, min(rad.y, rad.z)) * 0.80 + ros;
    float d = max(dEll, -(lp.y + rad.y * 0.44));
    if (d < 0.003) {
      tBest = t;
      if (!shadowOnly) {
        vec3 nLoc = normalize(q / rad);
        vec3 nWorld = normalize(cRight * nLoc.x + cUp * nLoc.y + cFwd * nLoc.z);
        vec2 ruv = wp.xz * 32.0 + vec2(wp.y * 22.0, -wp.y * 19.0) + seed * 19.0;
        vec3 rBump = vec3(vnoise(ruv + vec2(0.18, 0.0)) - vnoise(ruv - vec2(0.18, 0.0)),
                          vnoise(ruv + vec2(0.10, 0.14)) - vnoise(ruv - vec2(0.10, 0.14)),
                          vnoise(ruv + vec2(0.0, 0.18)) - vnoise(ruv - vec2(0.0, 0.18)));
        nBest = normalize(nWorld + 0.48 * rBump);

        float rNorm = length(q.xz);
        vec2 horizDir = normalize(rel.xz + vec2(1e-5));
        float intoWind = dot(horizDir, -WIND_DIR); // +1 facing fierce wind, -1 sheltered lee

        // 1. Bare Wind-Scour Dieback Crescent on windward edge (bleached silver-gray woody thatch)
        float scourNoise = fbm3(wp.xz * 8.5 + vec2(wp.y * 6.0, seed * 13.0));
        float scourThresh = mix(0.56, 0.06, exposure);
        float scourMask = band(scourThresh, scourThresh + 0.26, intoWind + 0.30 * (scourNoise - 0.5)) *
                          band(0.24, 0.58, rNorm);

        // 2. Clonal Flowering Ring (annular meristem ring on upper dome rNorm ~ 0.38..0.82)
        float ringEnv = band(0.34, 0.48, rNorm) * (1.0 - band(0.74, 0.90, rNorm)) * band(0.18, 0.52, nLoc.y);
        float leeWarmth = 0.66 + 0.34 * band(-0.35, 0.45, -intoWind);
        vec2 fUV = (wp.xz + vec2(wp.y * 0.45, -wp.y * 0.38)) * 24.0 + seed * 17.0;
        vec2 fCell = floor(fUV);
        vec2 fLocal = fract(fUV) - (0.24 + 0.52 * hash2(fCell));
        float petalDot = 1.0 - band(0.18, 0.38, length(fLocal));
        float flowerChance = step(0.18, hash(fCell + vec2(3.1, 11.7)));
        float budBase = ringEnv * leeWarmth * (0.28 + 0.72 * petalDot * flowerChance) * (1.0 - scourMask);

        bool isSilene = seed < 0.78;
        float fineRos = vnoise(wp.xz * 48.0 + vec2(wp.y * 36.0, seed * 9.0));
        vec3 mossDark  = vec3(0.028, 0.095, 0.022);
        vec3 mossFresh = isSilene ? vec3(0.082, 0.235, 0.036) : vec3(0.115, 0.220, 0.046);
        vec3 vegCol = mix(mossDark, mossFresh, 0.34 + 0.66 * fineRos) * (0.78 + 0.34 * sat(nWorld.y));

        vec3 silenePink = mix(vec3(0.72, 0.07, 0.34), vec3(0.98, 0.28, 0.58), hash(fCell + 5.7));
        vec3 saxIvory   = mix(vec3(0.78, 0.76, 0.58), vec3(0.96, 0.92, 0.74), hash(fCell + 5.7));
        vec3 bloomCol = isSilene ? silenePink : saxIvory;

        vec3 deadScour = mix(vec3(0.24, 0.22, 0.195), vec3(0.42, 0.39, 0.34), fineRos);

        cBest = mix(vegCol, bloomCol, sat(budBase * 1.15));
        cBest = mix(cBest, deadScour, scourMask * 0.94);

        if (scourMask > 0.45) cushZone = 3;
        else if (budBase > 0.28) cushZone = 2;
        else cushZone = 1;
      }
      objType = 2;
      return true;
    }
    t += max(0.0025, d * 0.75);
  }
  return false;
}

// ---------------------------------------------------------------------------
// Trace Hero Foreground Blockfield + Coupled Procedural DDA Blockfield & Cushions
// ---------------------------------------------------------------------------
bool traceFellfieldObjects(vec3 o, vec3 v, float tMax, bool shadowOnly,
                           out float tBest, out vec3 nBest, out vec3 cBest,
                           out int objType, out int cushZone) {
  tBest = min(tMax, shadowOnly ? 18.0 : 66.0);
  nBest = vec3(0.0, 1.0, 0.0);
  cBest = vec3(0.2);
  objType = 0;
  cushZone = 0;
  bool hit = false;
  vec2 windSide = vec2(-WIND_DIR.y, WIND_DIR.x);

  // 1. Explicit Hero Foreground Blockfield Boulders & Crevice Cushions (ALWAYS tested, zero clipping!)
  for (int i = 0; i < NUM_HERO_BLOCKS; i++) {
    vec2 bp; vec3 br; float by, bs;
    getHeroBoulder(i, bp, br, by, bs);
    if (intersectBoulder(o, v, bp, br, by, bs, shadowOnly, tBest, nBest, cBest, objType))
      hit = true;

    // 2 sculpted ellipsoid cushion hummocks tucked snugly into each hero boulder's lee crevice!
    float rH = max(br.x, br.z);
    for (int k = 0; k < 2; k++) {
      float kf = float(k);
      float cSeed = fract(bs * 1.73 + kf * 0.39);
      float leeOff  = rH * (k == 0 ? 0.92 : 0.74) + 0.16;
      float sideOff = (k == 0 ? 0.22 : -0.48) * rH;
      vec2 cPos = bp + WIND_DIR * leeOff + windSide * sideOff;
      float vigor = (k == 0 ? 1.18 : 0.86) * (0.85 + 0.25 * bs);
      vec3 cRad = vec3(0.46, 0.23, 0.38) * vigor;
      // Show clear windward bare scour on the slightly more wind-exposed upper/side cushion
      float expHere = (k == 1 || i == 1 || i == 3) ? 0.68 : 0.36;
      if (intersectCushion(o, v, cPos, cRad, cSeed, expHere, shadowOnly,
                           tBest, nBest, cBest, objType, cushZone))
        hit = true;
    }
  }

  // 2. Procedural Blockfield & Crevice Cushion DDA Grid (strictly inset inside 3.4m cells)
  vec2 dir = v.xz;
  if (length(dir) < 1e-4) return hit;
  vec2 cell = floor(o.xz / BLOCK_CELL);
  vec2 stepDir = sign(dir);
  vec2 tDelta = BLOCK_CELL / max(abs(dir), vec2(1e-5));
  vec2 tNext = ((cell + max(stepDir, vec2(0.0))) * BLOCK_CELL - o.xz) / (dir + vec2(1e-7));

  int maxSteps = shadowOnly ? 10 : (uReference ? 28 : 22);
  for (int i = 0; i < 28; i++) {
    if (i >= maxSteps) break;
    float tCell = min(tNext.x, tNext.y);

    vec2 bp; vec3 br; float byaw, bseed;
    if (gridBoulderInCell(cell, bp, br, byaw, bseed)) {
      if (intersectBoulder(o, v, bp, br, byaw, bseed, shadowOnly, tBest, nBest, cBest, objType))
        hit = true;

      float rHoriz = max(br.x, br.z);
      for (int k = 0; k < 2; k++) {
        float kf = float(k);
        float cSeed = hash(cell + vec2(27.3 + kf * 11.7, -9.4 + kf * 19.1));
        float sideOff = (k == 0 ? 0.28 : -0.42) * rHoriz;
        float leeOff  = rHoriz * (k == 0 ? 0.90 : 0.72) + 0.14;
        vec2 cPos = bp + WIND_DIR * leeOff + windSide * sideOff;
        // Clamp cPos softly within cell margin so cushions never slice on cell walls
        vec2 cellMin = (cell + vec2(0.14)) * BLOCK_CELL;
        vec2 cellMax = (cell + vec2(0.86)) * BLOCK_CELL;
        cPos = clamp(cPos, cellMin, cellMax);
        float niche = cushionNiche(cPos);
        if (niche > 0.22 && cSeed < mix(0.28, 0.94, niche)) {
          float vigor = mix(0.55, 1.05, niche * 0.65 + 0.35 * cSeed);
          vec3 cRad = vec3(0.42, 0.20, 0.34) * vigor;
          float expHere = sat((1.0 - leeShelter(cPos)) * 1.25 + (k == 1 ? 0.22 : 0.10));
          if (intersectCushion(o, v, cPos, cRad, cSeed, expHere, shadowOnly,
                               tBest, nBest, cBest, objType, cushZone))
            hit = true;
        }
      }
    } else if (!shadowOnly) {
      vec2 cPos = (cell + 0.28 + 0.44 * hash2(cell + vec2(43.1, 12.9))) * BLOCK_CELL;
      if (cPos.y > -12.0 && cPos.y < 44.0 && abs(cPos.x) < 28.0 && length(cPos - vec2(0.0, -4.6)) > 5.0) {
        float niche = cushionNiche(cPos);
        float cSeed = hash(cell + vec2(61.2, -3.7));
        if (niche > 0.42 && cSeed < (niche - 0.30) * 1.15) {
          vec3 cRad = vec3(0.32, 0.14, 0.28) * mix(0.65, 1.05, cSeed);
          float expHere = sat(1.0 - leeShelter(cPos) + 0.24);
          if (intersectCushion(o, v, cPos, cRad, cSeed, expHere, false,
                               tBest, nBest, cBest, objType, cushZone))
            hit = true;
        }
      }
    }

    if (tCell > tBest + 0.9) break;
    if (tNext.x < tNext.y) { cell.x += stepDir.x; tNext.x += tDelta.x; }
    else { cell.y += stepDir.y; tNext.y += tDelta.y; }
  }
  return hit;
}

// ---------------------------------------------------------------------------
// High-Alpine Thin Cobalt Sky & Wind-Sheared Mountain Banner Clouds
// ---------------------------------------------------------------------------
vec3 sky(vec3 v, vec3 sun, float loopRad) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  // Crisp thin 3000 m deep alpine cobalt zenith grading cleanly into pale glacial horizon
  vec3 zenith  = vec3(0.028, 0.125, 0.39);
  vec3 horizon = vec3(0.68, 0.77, 0.87);
  vec3 col = mix(horizon, zenith, pow(sat(y), 0.44));
  col += vec3(0.50, 0.36, 0.18) * pow(s, 5.5) * (1.0 - 0.55 * sat(y));

  vec2 q = v.xz / (y + 0.075);
  vec2 drift = WIND_DIR * (0.14 * sin(loopRad)) + vec2(-WIND_DIR.y, WIND_DIR.x) * (0.06 * cos(loopRad));
  q = R2 * q * vec2(0.46, 1.65) + vec2(26.0, -11.0) + drift;
  float cl = 0.60 * fbm4(q * 0.52) + 0.28 * fbm3(q * 1.75 + vec2(3.1, -1.8)) + 0.12 * vnoise(q * 6.8);
  float clSun = 0.60 * fbm4((q + sun.xz * 0.12) * 0.52) + 0.28 * fbm3((q + sun.xz * 0.12) * 1.75 + vec2(3.1, -1.8));
  float vapor = band(0.52, 0.74, cl) * band(0.02, 0.20, y);
  float lit = sat(0.48 + 1.9 * (cl - clSun) + 0.36 * sq(s));
  vec3 cShadow = vec3(0.42, 0.50, 0.64);
  vec3 cSun    = vec3(1.26, 1.18, 1.06);
  col = mix(col, mix(cShadow, cSun, lit), vapor * 0.80);
  col += vec3(0.46, 0.34, 0.18) * pow(s, 22.0) + vec3(1.50, 1.32, 1.05) * band(0.9992, 0.99992, s);
  return col;
}

// ---------------------------------------------------------------------------
// Alpine Fellfield Surface Materials (Crisp Scree, Wet Snowbed, Persistent Snow)
// ---------------------------------------------------------------------------
vec3 fellfieldMaterial(vec3 p, vec3 N, float px, out int surfClass) {
  vec2 q = p.xz;
  float sd = snowDepth(q);
  float sp = snowPersistIndex(q);
  float fine = fbm4(q * 1.65);
  float grit = fbm3(q * 7.5);
  float detailFade = 1.0 - band(0.025, 0.18, px);

  // 1. Crisp angular frost-shattered gneiss gravel & iron-stained scree pavement
  vec3 dryScree = mix(vec3(0.18, 0.175, 0.175), vec3(0.34, 0.325, 0.305), fine);
  vec3 rustGneiss = vec3(0.29, 0.22, 0.165);
  vec3 gravel = mix(dryScree, rustGneiss, band(0.44, 0.78, fbm3(q * 0.24 + vec2(-2.3, 5.1))) * 0.42);
  float pebble = band(0.56, 0.80, vnoise(q * 19.0)) * detailFade;
  gravel = mix(gravel, vec3(0.48, 0.47, 0.45), pebble * 0.38);
  gravel *= 0.86 + 0.28 * grit * detailFade;

  // Sheltered crevice alpine sedge-moss patina
  float sh = leeShelter(q);
  float turfMask = band(0.48, 0.82, sh) * (1.0 - band(0.44, 0.60, sp)) * band(0.40, 0.72, fbm3(q * 0.48));
  vec3 alpineTurf = mix(vec3(0.10, 0.13, 0.048), vec3(0.19, 0.18, 0.078), fine);
  gravel = mix(gravel, alpineTurf, turfMask * 0.48);

  // 2. Dark wet snowbed meltwater gravel rim bordering persistent snowbanks
  float meltRim = band(0.44, 0.57, sp) * (1.0 - band(0.56, 0.66, sp)) * (1.0 - band(100.0, 180.0, q.y));
  gravel *= mix(1.0, 0.50, meltRim);

  // 3. Distant jagged alpine massif: dark slate-granite cliff ribs + crisp snow couloirs
  float mtnMask = band(150.0, 240.0, q.y);
  vec3 cliffRock = mix(vec3(0.085, 0.10, 0.135), vec3(0.22, 0.235, 0.27), ridge(q * 0.032 + vec2(0.0, p.y * 0.03)));
  gravel = mix(gravel, cliffRock, mtnMask * 0.90);

  // 4. Persistent snowbanks + crisp snow couloirs clinging to ledges between dark jagged granite ribs
  float snowMask = band(0.015, 0.10, sd);
  float peakSnow = mtnMask * band(0.74, 0.92, N.y) * band(0.26, 0.64, fbm3(q * 0.016 + vec2(1.4, -2.1)));
  snowMask = sat(max(snowMask, peakSnow * 0.95));

  vec3 snowCol = mix(vec3(0.68, 0.77, 0.88), vec3(0.85, 0.87, 0.90), 0.55 + 0.45 * fine);
  vec3 col = mix(gravel, snowCol, snowMask);

  if (snowMask > 0.5) surfClass = 2;
  else if (meltRim > 0.45) surfClass = 1;
  else surfClass = 0;
  return col;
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
  if (!customCam) eye.y = max(eye.y, height(eye.xz) + 0.55);

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  float fovScale = (viewMode == 1) ? 0.44 : 0.50;
  vec3 v = normalize(f + fovScale * (uv.x * right + uv.y * up));

  vec3 sun = normalize(SUN_DEF);
  vec3 sunCol = vec3(2.15, 1.98, 1.72);
  vec3 skyAmb = vec3(0.25, 0.37, 0.58);
  vec3 bounceCol = vec3(0.20, 0.21, 0.23);

  if (uLightMode == 2) {
    sun = normalize(vec3(0.92, 0.16, -0.36));
    sunCol = vec3(2.45, 1.68, 1.06);
  } else if (uLightMode == 3) {
    sun = normalize(vec3(-0.22, 0.20, 0.95));
    sunCol = vec3(2.50, 1.66, 1.02);
    skyAmb = vec3(0.24, 0.36, 0.56);
  } else if (uLight == 1) {
    sun = normalize(vec3(0.24, 0.92, -0.31));
    sunCol = vec3(1.65, 1.62, 1.56);
  } else if (uLight == 2) {
    sun = normalize(vec3(0.78, 0.24, 0.58));
    sunCol = vec3(2.30, 1.68, 1.10);
  }
  sunCol *= (1.0 + 0.045 * sin(loopRad));

  float t = 0.0, lo = 0.0;
  bool hit = false;
  float ceiling = 145.0;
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
    float minS = (uReference ? 0.010 : 0.022) + t * (uReference ? 0.0012 : 0.0024);
    float safeS = gap / (0.18 + max(0.0, -v.y) + slopeBound * length(v.xz));
    t += max(minS, min(safeS, FAR * 0.016));
  }

  vec3 color = sky(v, sun, loopRad);
  float tTerrain = hit ? t : FAR;

  if (hit) {
    int refSteps = uReference ? 8 : 6;
    for (int i = 0; i < 8; i++) {
      if (i >= refSteps) break;
      float m = 0.5 * (t + lo);
      if ((eye + m * v).y > height((eye + m * v).xz)) lo = m;
      else t = m;
    }
    tTerrain = t;
    vec3 p = eye + t * v;
    vec2 q = p.xz;
    float footprint = max(0.0005, t / uResolution.y);
    vec3 N = terrainNormal(q, max(0.016, footprint * 0.72));

    int surfClass = 0;
    vec3 albedo = fellfieldMaterial(p, N, footprint, surfClass);

    float bumpFade = 1.0 - band(0.06, 0.50, footprint);
    vec2 bq = (surfClass == 2) ? (q * vec2(1.4, 3.2)) : (q * 6.2);
    float bAmp = (surfClass == 2) ? 0.09 : 0.25;
    N = normalize(N + bumpFade * bAmp * vec3(vnoise(bq + vec2(0.12, 0.0)) - vnoise(bq - vec2(0.12, 0.0)),
                                             0.0,
                                             vnoise(bq + vec2(0.0, 0.12)) - vnoise(bq - vec2(0.0, 0.12))));

    float vis = 1.0;
    float reach = 0.14;
    for (int i = 0; i < 42; i++) {
      vec3 sp = p + sun * reach;
      float g = sp.y - height(sp.xz);
      vis = min(vis, sat(0.5 + g / (0.04 + reach * 0.055)));
      if (vis < 0.005 || reach > 200.0) break;
      reach += clamp(g * 0.58, reach * 0.11 + 0.05, reach * 0.26 + 2.0);
    }

    if (vis > 0.02 && t < 55.0) {
      float sT; vec3 sN, sC; int sType, sZone;
      if (traceFellfieldObjects(p + N * 0.04, sun, 12.0, true, sT, sN, sC, sType, sZone)) {
        vis *= 0.22;
      }
    }

    float nd = max(dot(N, sun), 0.0);
    vec3 ambScale = (surfClass == 2) ? vec3(0.86, 1.04, 1.28) : vec3(1.0);
    float diffGain = (surfClass == 2) ? 0.72 : 1.0;
    vec3 illum = skyAmb * ambScale * (0.46 + 0.54 * N.y) +
                 bounceCol * (0.50 - 0.50 * N.y) +
                 sunCol * nd * vis * diffGain;
    color = albedo * illum;

    if (uDebug == 0 && t < 85.0) {
      vec2 wUV = vec2(dot(q, WIND_DIR), dot(q, vec2(-WIND_DIR.y, WIND_DIR.x)));
      float spin = band(0.52, 0.86, fbm3(vec2(wUV.x * 0.26 - 1.2 * sin(loopRad), wUV.y * 0.95 + 0.35 * cos(loopRad))));
      float spinZone = band(0.42, 0.74, snowPersistIndex(q)) * (1.0 - band(32.0, 75.0, t));
      color = mix(color, vec3(0.88, 0.92, 0.98) * (0.55 + 0.45 * vis), spin * spinZone * 0.22);
    }

    float haze = 1.0 - exp(-t / HAZE);
    vec3 fogCol = mix(vec3(0.54, 0.65, 0.80), sky(vec3(v.x, 0.05, v.z), sun, loopRad) * 0.86, 0.62);
    color = mix(color, fogCol, haze);

    if (uDebug == 1) {
      float sh = leeShelter(q);
      float sp = snowPersistIndex(q);
      float niche = cushionNiche(q);
      float expWind = 1.0 - sh;
      vec3 diag = vec3(0.88 * expWind * (1.0 - 0.6 * sp), 0.14 + 0.84 * niche, 0.92 * sp);
      diag = mix(diag, vec3(0.98, 0.86, 0.18), band(0.52, 0.85, niche) * 0.68);
      float contour = 1.0 - band(0.03, 0.09, abs(fract(sp * 4.0) - 0.5));
      color = mix(diag * (0.46 + 0.54 * sat(dot(N, sun))), vec3(0.96), contour * 0.25);
    } else if (uDebug == 2) {
      vec3 clsCol = (surfClass == 2) ? vec3(0.58, 0.88, 0.98) :
                    (surfClass == 1) ? vec3(0.28, 0.38, 0.56) : vec3(0.52, 0.46, 0.38);
      float contour = 1.0 - band(0.03, 0.10, abs(fract(p.y * 0.5) - 0.5));
      color = mix(clsCol * (0.44 + 0.56 * sat(dot(N, sun))), vec3(0.96), contour * 0.30);
    }
  } else if (uDebug != 0) {
    color = vec3(0.10, 0.13, 0.18);
  }

  float objT; vec3 objN, objC; int objType = 0, cushZone = 0;
  if (traceFellfieldObjects(eye, v, tTerrain, false, objT, objN, objC, objType, cushZone)) {
    vec3 op = eye + v * objT;
    float shVis = 1.0;
    for (int j = 1; j <= 5; j++) {
      float r = float(j * j) * 0.9;
      if ((op + sun * r).y < height((op + sun * r).xz)) { shVis = 0.22; break; }
    }
    if (objType == 2 && shVis > 0.05) {
      float sT; vec3 sN, sC; int sType, sZone;
      if (traceFellfieldObjects(op + objN * 0.03, sun, 6.0, true, sT, sN, sC, sType, sZone)) {
        if (sType == 1) shVis *= 0.28;
      }
    }

    float diff = max(0.0, dot(objN, sun));
    float wrap = sat((dot(objN, sun) + 0.32) / 1.32);
    float dTerm = (objType == 2) ? wrap : diff;
    float rim = pow(sat(1.0 - abs(dot(objN, -v))), 2.6) * (objType == 2 ? 0.26 : 0.06);
    float back = pow(sat(dot(v, sun)), 3.0) * (objType == 2 ? 0.45 : 0.0);
    vec3 amb = skyAmb * (0.48 + 0.52 * objN.y) + bounceCol * (0.50 - 0.50 * objN.y) * 0.85;
    vec3 oCol = objC * (amb + sunCol * shVis * (0.10 + 0.90 * dTerm)) +
                objC * vec3(1.22, 1.18, 1.10) * (rim + back * (0.35 + 0.65 * shVis));

    float haze = 1.0 - exp(-objT / HAZE);
    vec3 fogCol = mix(vec3(0.54, 0.65, 0.80), sky(vec3(v.x, 0.05, v.z), sun, loopRad) * 0.86, 0.62);
    color = mix(oCol, fogCol, haze);

    if (uDebug == 1) {
      if (objType == 1) {
        color = vec3(0.32, 0.34, 0.42) * (0.42 + 0.58 * diff);
      } else {
        vec3 cTag = (cushZone == 3) ? vec3(0.98, 0.32, 0.14) :
                    (cushZone == 2) ? vec3(0.98, 0.82, 0.22) : vec3(0.14, 0.90, 0.44);
        color = cTag * (0.46 + 0.54 * wrap);
      }
    } else if (uDebug == 2) {
      if (objType == 1) {
        color = vec3(0.46, 0.40, 0.56) * (0.42 + 0.58 * diff);
      } else {
        vec3 zCol = (cushZone == 3) ? vec3(0.96, 0.84, 0.22) :
                    (cushZone == 2) ? vec3(0.96, 0.18, 0.58) : vec3(0.14, 0.86, 0.38);
        color = zCol * (0.46 + 0.54 * wrap);
      }
    }
  }

  if (uDebug == 0) color = aces(color * 1.04);
  vec3 outCol = pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2));
  if (uLightMode == 1 && uDebug == 0) {
    float g = dot(outCol, vec3(0.2126, 0.7152, 0.0722));
    outCol = vec3(g);
  }
  fragColor = vec4(outCol, 1.0);
}
