#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-45-beech-gap-recruitment
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// Polynomial smooth minimum and capsule SDF adapted from Inigo Quilez (MIT).
// Concave slope cove geomorphology, explicit veteran crown canopy-gap openness field,
// gap-driven sapling age/density recruitment, and windthrow root-plate / nurse-log
// geometry are original derivations.
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Old-growth European beech woodland (Fagus sylvatica) draped across a steep concave cove slope.
// Explicit veteran crowns wall a windthrow canopy gap whose sky-openness field drives sapling
// recruitment density, age, height, and sunlit foliage release. A ray-intersected windthrow
// pit-and-mound, upturned root plate, and mossy decaying nurse log anchor the foreground gap.
// World coordinates in metres; +Y up. See terrain/README.md.
//
// Controls (all optional; uResolution alone renders the hero frame):
//   uView      : 0 = hero uphill cove & windthrow gap, 1 = close-up on root plate & nurse log,
//                2 = reverse downhill view from upper concave slope through sapling cohort
//   uCamMode   : 1 = close-up framing (aliases uView == 1 when uView == 0)
//   uLightMode : 0 = hero golden-morning woodland sun, 1 = strict neutral grayscale (R==G==B),
//                2 = low grazing raking light across concave slope, 3 = backlit canopy shafts
//   uLight     : 0 = default sun, 1 = high midday sun pouring into gap, 2 = alternate warm side sun
//   uOpen      : > 0.5 lifts upper veteran foliage crowns to expose the full recruitment floor
//   uDebug     : 0 = beauty,
//                1 = recruitment field diagnostic (canopy openness heatmap indigo->teal->gold,
//                    veteran crown footprints, iso-openness contours, saplings colored by age class),
//                2 = representation & feature IDs (veteran trunks/crowns, windthrow root plate,
//                    nurse log, gap saplings, concave slope elevation contours)
//   uSlide     : lateral camera translation in metres
//   uReference : finer terrain/SDF traversal and higher near foliage detail
//   uTime      : elapsed seconds (seamless 3.0s breeze & dappled light loop; hero at t = 1.2)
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

// ---------------------------------------------------------------------------
// Steep concave cove slope + windthrow pit-and-mound geomorphology (metres)
// ---------------------------------------------------------------------------
const float FAR   = 520.0;
const float SLOPE = 2.6;
const float HAZE  = 240.0;

// Hero overlooks unobstructed root plate & nurse log in foreground, rising into sunlit sapling gap
const vec3 EYE     = vec3(-1.1, 2.75, -8.2);
const vec3 LOOK    = vec3(1.0, 4.3, 15.0);
// Close-up cleanly frames the craggy root plate, pit, mossy nurse log & crest seedlings
const vec3 CLOSE   = vec3(-0.35, 1.75, -2.55);
const vec3 CLOOK   = vec3(1.15, 1.05, 3.65);
// Reverse sits cleanly between upper perimeter veterans looking downhill across gap & nurse log
const vec3 REVERSE = vec3(-1.8, 4.8, 25.2);
const vec3 RLOOK   = vec3(0.4, 1.6, 2.2);
const vec3 SUN_DEF = vec3(0.54, 0.60, -0.59);

// Windthrow pit & upturned root plate placed prominently in unobstructed near foreground
const vec2 PIT_POS   = vec2(-3.2, 1.65);
const vec2 ROOT_BASE = vec2(-2.25, 2.05);

float baseSlope(vec2 p) {
  float zClamped = clamp(p.y, -40.0, 72.0);
  float up = max(0.0, zClamped + 18.0);
  float concaveZ = 0.14 * zClamped + 0.0029 * up * up;
  float lat = clamp(abs(p.x), 0.0, 48.0);
  float concaveX = 0.0048 * lat * lat * band(-24.0, 18.0, p.y);
  float ridgeRoll = -band(56.0, 120.0, p.y) * 14.0;
  float farHills = band(95.0, 240.0, length(p - vec2(0.0, 20.0))) *
                   (24.0 * sq(fbm4(p * 0.009 + vec2(3.1, -1.2))) + 8.0 * fbm3(p * 0.022));
  float micro = 0.68 * fbm4(p * 0.095 + vec2(4.2, -2.7)) + 0.16 * fbm3(p * 0.42);
  return concaveZ + concaveX + ridgeRoll + farHills + micro;
}

float height(vec2 p) {
  float h = baseSlope(p);
  vec2 dp = p - PIT_POS;
  float pitR2 = dot(dp * vec2(0.66, 0.76), dp * vec2(0.66, 0.76));
  float pit = -0.84 * exp(-pitR2 * 0.85);
  vec2 dm = p - (ROOT_BASE + vec2(0.32, -0.30));
  float mound = 0.36 * exp(-dot(dm, dm) * 0.58);
  return h + pit + mound;
}

vec3 terrainNormal(vec2 q, float eps) {
  vec2 dx = vec2(eps, 0.0);
  float hx = height(q + dx) - height(q - dx);
  float hz = height(q + dx.yx) - height(q - dx.yx);
  return normalize(vec3(-hx, 2.0 * eps, -hz));
}

// ---------------------------------------------------------------------------
// Explicit Veteran Beech Trees & Canopy-Gap Openness Field
// ---------------------------------------------------------------------------
const int NUM_VETS = 8;
vec4 getVeteran(int i) {
  // xy = world XZ trunk base, z = crown radius (m), w = trunk height (m)
  if (i == 0) return vec4(-9.6,   2.6, 6.2, 16.8);
  if (i == 1) return vec4(-11.2, 13.0, 6.8, 18.4);
  if (i == 2) return vec4(-7.2,  24.2, 6.5, 17.8);
  if (i == 3) return vec4( 3.8,  26.6, 6.8, 18.6);
  if (i == 4) return vec4(11.8,  21.8, 6.5, 17.6);
  if (i == 5) return vec4(12.2,  10.4, 6.4, 17.4);
  if (i == 6) return vec4( 9.8,  -1.2, 5.9, 16.0);
  return             vec4(-7.8,  -5.8, 5.5, 15.2);
}

// Canopy openness / gap light availability field in [0.06, 0.96]
float gapOpenness(vec2 p) {
  vec2 gRel = (p - vec2(1.4, 12.0)) / vec2(9.8, 12.2);
  float matrixCanopy = band(0.76, 1.38, length(gRel));
  float open = mix(0.96, 0.14, matrixCanopy);

  for (int i = 0; i < NUM_VETS; i++) {
    vec4 v = getVeteran(i);
    float d2 = dot(p - v.xy, p - v.xy);
    float r2 = v.z * v.z;
    float cover = exp(-d2 / (0.68 * r2));
    open *= (1.0 - 0.84 * cover);
  }
  open = sat(open + 0.06 * (fbm3(p * 0.24 + vec2(2.1, -4.3)) - 0.5));
  return clamp(open, 0.06, 0.96);
}

// ---------------------------------------------------------------------------
// Windthrow Root Plate & Decaying Nurse Log (Exact 3D SDF + Bounding Box)
// ---------------------------------------------------------------------------
vec3 logStart() {
  vec2 p = ROOT_BASE + vec2(0.45, 0.18);
  return vec3(p.x, baseSlope(p) + 0.54, p.y);
}
vec3 logEnd() {
  vec2 p = vec2(5.85, 4.65);
  return vec3(p.x, baseSlope(p) + 0.26, p.y);
}

// Capsule SDF (Inigo Quilez, MIT)
vec2 sdTaperCapsule(vec3 p, vec3 a, vec3 b, float ra, float rb) {
  vec3 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  float r = mix(ra, rb, h);
  return vec2(length(pa - ba * h) - r, h);
}

vec2 mapWindthrow(vec3 p) {
  vec3 la = logStart();
  vec3 lb = logEnd();
  vec3 logAxis = normalize(lb - la);
  vec3 logSide = normalize(cross(vec3(0.0, 1.0, 0.0), logAxis));
  vec3 logUp   = cross(logAxis, logSide);

  vec3 qLog = p;
  float tAlong = clamp(dot(p - la, logAxis) / length(lb - la), 0.0, 1.0);
  qLog -= logSide * (0.14 * sin(tAlong * PI));
  vec2 cap = sdTaperCapsule(qLog, la, lb, 0.46, 0.26);
  float barkF = 0.028 * (fbm3(vec2(tAlong * 8.0, atan(dot(p - la, logUp), dot(p - la, logSide)) * 2.4)) - 0.5);
  float dLog = cap.x + barkF;

  // Snapped snag limbs jutting from the decaying nurse log
  vec3 stubA = mix(la, lb, 0.58);
  vec3 stubB = stubA + logSide * 0.56 + vec3(0.0, 0.52, 0.14);
  dLog = smin(dLog, sdTaperCapsule(p, stubA, stubB, 0.13, 0.05).x, 0.08);
  vec3 stubC = mix(la, lb, 0.80);
  vec3 stubD = stubC - logSide * 0.44 + vec3(0.0, 0.54, 0.22);
  dLog = smin(dLog, sdTaperCapsule(p, stubC, stubD, 0.11, 0.04).x, 0.07);

  // Upturned Windthrow Root Plate standing craggily at the pit lip
  vec3 plateCenter = vec3(ROOT_BASE.x, baseSlope(ROOT_BASE) + 1.24, ROOT_BASE.y);
  vec3 pNorm = normalize(-logAxis + vec3(0.0, 0.16, 0.0));
  vec3 pRight = normalize(cross(vec3(0.0, 1.0, 0.0), pNorm));
  vec3 pUp = cross(pNorm, pRight);
  vec3 rel = p - plateCenter;
  vec3 loc = vec3(dot(rel, pRight), dot(rel, pUp), dot(rel, pNorm));
  float ang = atan(loc.y, loc.x);
  float crag = 0.26 * sin(ang * 5.0 + 0.7) + 0.18 * cos(ang * 9.0 - 1.3) +
               0.24 * (fbm3(loc.xy * 1.55 + vec2(3.2, -1.8)) - 0.5);
  vec3 eRad = vec3(1.32 + crag * 0.55, 1.42 + crag * 0.55, 0.38 + 0.15 * fbm3(loc.xy * 2.4));
  vec3 qEll = loc / eRad;
  float dPlate = (length(qEll) - 1.0) * min(eRad.x, min(eRad.y, eRad.z)) * 0.78;

  // Radiating gnarly torn roots splaying from the root collar
  vec3 collar = la - logAxis * 0.28;
  float dRoots = 1e5;
  for (int r = 0; r < 6; r++) {
    float ra = -1.05 + float(r) * 0.42 + 0.12 * sin(float(r) * 3.7);
    vec3 rDir = normalize(pRight * sin(ra) * 0.94 + pUp * cos(ra) * 0.95 - pNorm * 0.20);
    vec3 rTip = collar + rDir * (1.35 + 0.38 * hash(vec2(float(r), 4.1)));
    dRoots = min(dRoots, sdTaperCapsule(p, collar, rTip, 0.14, 0.030).x);
  }
  dPlate = smin(dPlate, dRoots, 0.12);

  float dAll = smin(dLog, dPlate, 0.14);
  float pid = (dLog < dPlate + 0.04) ? 2.0 : 1.0;
  return vec2(dAll, pid);
}

vec3 calcWindthrowNormal(vec3 p) {
  const vec2 k = vec2(1.0, -1.0);
  const float e = 0.008;
  return normalize(k.xyy * mapWindthrow(p + k.xyy * e).x +
                   k.yyx * mapWindthrow(p + k.yyx * e).x +
                   k.yxy * mapWindthrow(p + k.yxy * e).x +
                   k.xxx * mapWindthrow(p + k.xxx * e).x);
}

bool rayBox(vec3 ro, vec3 rd, vec3 bMin, vec3 bMax, out float t0, out float t1) {
  vec3 inv = 1.0 / (rd + vec3(1e-7));
  vec3 s0 = (bMin - ro) * inv;
  vec3 s1 = (bMax - ro) * inv;
  vec3 lo = min(s0, s1), hi = max(s0, s1);
  t0 = max(max(lo.x, lo.y), lo.z);
  t1 = min(min(hi.x, hi.y), hi.z);
  return t1 > max(t0, 0.015);
}

bool traceWindthrow(vec3 ro, vec3 rd, float tMax, out float tHit, out vec3 nHit, out vec3 cHit, out int wPart) {
  vec3 la = logStart(), lb = logEnd();
  vec3 bMin = min(la, lb) - vec3(2.4, 1.5, 2.4);
  vec3 bMax = max(la, lb) + vec3(2.4, 3.0, 2.4);
  float t0, t1;
  if (!rayBox(ro, rd, bMin, bMax, t0, t1)) return false;
  t0 = max(t0, 0.02);
  t1 = min(t1, tMax);
  if (t1 <= t0) return false;

  float t = t0;
  int steps = uReference ? 80 : 54;
  for (int i = 0; i < 80; i++) {
    if (i >= steps || t > t1) break;
    vec3 p = ro + rd * t;
    vec2 res = mapWindthrow(p);
    if (res.x < 0.004) {
      tHit = t;
      nHit = calcWindthrowNormal(p);
      wPart = int(res.y + 0.5);
      float f = fbm4(p.xz * 3.0 + vec2(p.y * 2.6, -p.y * 2.1));
      float mossPatch = band(0.28, 0.68, nHit.y) * band(0.30, 0.66, fbm3(p.xz * 2.1 + vec2(4.1, p.y)));
      vec3 velvetMoss = mix(vec3(0.055, 0.155, 0.026), vec3(0.16, 0.31, 0.048), f);
      if (wPart == 2) {
        vec3 bark = mix(vec3(0.16, 0.155, 0.145), vec3(0.30, 0.29, 0.265), f);
        vec3 heartwood = vec3(0.34, 0.22, 0.115);
        float endCut = band(0.92, 1.0, dot(p - la, normalize(lb - la)) / length(lb - la));
        cHit = mix(bark, heartwood, endCut * 0.78);
        cHit = mix(cHit, velvetMoss, mossPatch * 0.90);
      } else {
        vec3 darkSoil = mix(vec3(0.065, 0.046, 0.028), vec3(0.15, 0.105, 0.062), f);
        vec3 ochreSub = vec3(0.27, 0.175, 0.092);
        vec3 rootWood = vec3(0.25, 0.19, 0.13);
        float clod = band(0.46, 0.76, fbm3(p.xy * 3.4 + p.z));
        float rootLine = band(0.55, 0.80, fbm3(p.xy * 6.2));
        cHit = mix(darkSoil, ochreSub, clod * 0.55);
        cHit = mix(cHit, rootWood, rootLine * 0.42);
        cHit = mix(cHit, velvetMoss, mossPatch * 0.66);
      }
      return true;
    }
    t += max(0.002, res.x * 0.68);
  }
  return false;
}

// ---------------------------------------------------------------------------
// Atmospheric sky (filtered golden morning woodland light)
// ---------------------------------------------------------------------------
vec3 sky(vec3 v, vec3 sun, float loopRad) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  vec3 zenith  = vec3(0.075, 0.21, 0.46);
  vec3 horizon = vec3(0.75, 0.79, 0.78);
  vec3 col = mix(horizon, zenith, pow(sat(y), 0.48));
  col += vec3(0.62, 0.42, 0.18) * pow(s, 4.5) * (1.0 - 0.45 * sat(y));

  vec2 q = v.xz / (y + 0.08) + vec2(0.07 * sin(loopRad), 0.04 * cos(loopRad));
  q = R2 * q * vec2(0.75, 1.28) + vec2(18.0, 9.0);
  float cl = 0.64 * fbm4(q * 0.55) + 0.36 * fbm3(q * 1.85 + vec2(3.2, -2.1));
  float vapor = band(0.48, 0.72, cl) * band(0.02, 0.20, y);
  vec3 cCol = mix(vec3(0.55, 0.60, 0.68), vec3(1.22, 1.12, 0.94), sat(0.45 + 0.55 * sq(s)));
  col = mix(col, cCol, vapor * 0.72);
  col += vec3(0.50, 0.36, 0.18) * pow(s, 20.0) + vec3(1.55, 1.30, 0.96) * band(0.9990, 0.9999, s);
  return col;
}

// ---------------------------------------------------------------------------
// Forest floor materials (crisp copper beech leaf litter, moss, damp windthrow pit)
// ---------------------------------------------------------------------------
vec3 floorMaterial(vec3 p, vec3 N, float px) {
  vec2 q = p.xz;
  float open = gapOpenness(q);
  float f = fbm4(q * 0.85);
  float detailFade = 1.0 - band(0.025, 0.18, px);
  // Crisp individual fallen beech-leaf litter flakes (fine high-frequency texture, not blobby!)
  float leaf1 = vnoise(R2 * q * vec2(11.5, 17.2));
  float leaf2 = vnoise(q * vec2(24.0, 19.5) + vec2(5.2, -3.1));
  float leafFlake = band(0.32, 0.78, 0.62 * leaf1 + 0.38 * leaf2) * detailFade;

  vec3 humus = vec3(0.062, 0.040, 0.022);
  vec3 copperLeaf = mix(vec3(0.23, 0.102, 0.036), vec3(0.37, 0.18, 0.056), f);
  vec3 litter = mix(humus, copperLeaf, 0.42 + 0.50 * leafFlake);
  litter *= 0.88 + 0.24 * leaf2 * detailFade;

  // Sunlit gap-floor woodland herb/moss flush
  vec3 gapMoss = mix(vec3(0.062, 0.145, 0.030), vec3(0.165, 0.255, 0.048), fbm3(q * 2.2));
  float greenFloor = band(0.28, 0.76, open) * band(0.34, 0.70, fbm3(q * 0.32 + vec2(5.1, -3.4)));
  vec3 col = mix(litter, gapMoss, greenFloor * 0.65);

  // Dark damp excavated subsoil inside the windthrow pit
  float inPit = 1.0 - band(0.85, 2.55, length((q - PIT_POS) * vec2(0.80, 0.90)));
  vec3 pitMud = mix(vec3(0.045, 0.032, 0.020), vec3(0.125, 0.085, 0.048), f);
  col = mix(col, pitMud, inPit * 0.88);

  // Distant upper slope shaded woodland understory & mossy litter
  float farSlope = band(32.0, 95.0, length(q - vec2(0.0, 12.0)));
  vec3 farForest = mix(vec3(0.065, 0.105, 0.038), vec3(0.14, 0.16, 0.055), f);
  col = mix(col, farForest, farSlope * 0.72);
  return col;
}

// ---------------------------------------------------------------------------
// Tree & Sapling Geometry Primitives (Fluted Bark Limbs + Crisp Beech Sprays)
// ---------------------------------------------------------------------------
bool hitLimb(vec3 o, vec3 v, vec3 foot, vec3 tip, float r0, float r1, vec3 barkCol, bool flared,
             inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId,
             inout float occl, int hitTag, inout int outTag) {
  vec3 axis = tip - foot;
  float L = length(axis);
  if (L < 0.001) return false;
  axis /= L;
  vec3 q = o - foot;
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
  float phi = atan(rad.z, rad.x);
  // Smooth silver-gray beech bark with subtle horizontal lenticels, root-buttress shading & basal moss
  float lenticel = vnoise(vec2(phi * 3.0, y * 10.5));
  float flute = flared ? (0.5 + 0.5 * cos(phi * 5.0 + 0.6)) * (1.0 - band(0.0, 2.8, y)) : 0.0;
  float mossLow = flared ? (1.0 - band(0.0, 2.6, y)) * band(0.34, 0.70, vnoise(vec2(phi * 3.2, y * 2.8))) : 0.0;
  vec3 tang = cross(axis, rad);
  tBest = at;
  nBest = normalize(rad - axis * k + (0.14 * (lenticel - 0.5) + 0.28 * flute * sin(phi * 5.0 + 0.6)) * tang);
  vec3 bCol = barkCol * (0.82 + 0.30 * lenticel - 0.14 * flute);
  cBest = mix(bCol, vec3(0.068, 0.155, 0.030), mossLow * 0.62);
  matId = 1;
  occl = flared ? sat(0.54 + 0.34 * (y / max(L, 1.0)) - 0.12 * flute) : 0.88;
  outTag = hitTag;
  return true;
}

// Airy layered beech leaf spray (crisp leaf-scale breakup, translucent edges, visible sky cutouts)
bool hitBeechSpray(vec3 o, vec3 v, vec3 center, vec3 radii, vec3 leafCol, float seed, bool fineMode,
                   inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId,
                   inout float occl, int hitTag, inout int outTag) {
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

  int steps = fineMode ? 14 : 9;
  float dt = max(0.020, (t1 - t0) / float(steps));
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
    float tier = 0.5 + 0.5 * cos(rad.y * 6.5 + seed * 4.0);
    float lobe = 0.5 + 0.5 * cos(az * 6.0 + seed * 7.7 + 1.8 * rad.y);
    // Crisp multi-frequency leaf-cluster porosity (prevents play-doh blobs!)
    vec2 fuv = pos.xz * 4.2 + pos.y * vec2(2.6, -3.2) + seed * 13.0;
    float clump = 0.45 * vnoise(fuv) + 0.35 * vnoise(fuv * 2.5 + vec2(3.4, -6.1)) +
                  0.20 * vnoise(fuv * 5.8 + vec2(-7.2, 2.9));
    float fill = 1.0 - r2 - 0.32 * (1.0 - lobe) * length(rad.xz) - 0.16 * (1.0 - tier);
    if (fill > 0.24 + (clump - 0.46) * 1.38) {
      found = true;
      leafVal = clump;
      break;
    }
    at += dt;
  }
  if (!found) return false;

  vec3 g = normalize(rad / radii);
  vec2 nf = pos.xz * 9.5 + pos.y * vec2(5.4, -6.8) + seed * 9.0;
  vec3 jN = vec3(vnoise(nf) - 0.5, vnoise(nf + 7.1) - 0.5, vnoise(nf - 5.3) - 0.5);
  nBest = normalize(g + vec3(0.0, 0.26, 0.0) + 1.65 * jN);
  float outer = sat(0.42 * length(rad) + 0.58 * (rad.y * 0.5 + 0.5));
  float leafSpeck = vnoise(pos.xz * 18.0 + pos.y * 15.0 + seed * 7.0);
  cBest = mix(leafCol * 0.34, leafCol * vec3(1.28, 1.22, 0.84), outer) *
          (0.54 + 0.72 * sat(leafVal) + 0.24 * leafSpeck);
  occl = sat(0.20 + 0.80 * outer);
  matId = 2;
  tBest = at;
  outTag = hitTag;
  return true;
}

// ---------------------------------------------------------------------------
// Explicit Veteran Beech Perimeter + Dense Background Cove Stand
// ---------------------------------------------------------------------------
bool traceVeterans(vec3 o, vec3 v, float tMax, float loopRad, bool shadowOnly,
                   inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId,
                   inout float occl, inout int outTag) {
  bool hit = false;
  vec3 beechBark = vec3(0.22, 0.215, 0.205);

  for (int i = 0; i < NUM_VETS; i++) {
    vec4 vet = getVeteran(i);
    vec2 baseXZ = vet.xy;
    float cRad = vet.z;
    float H = vet.w;
    float gY = height(baseXZ);
    float s1 = hash(vec2(float(i) * 3.7, 11.3));
    float s2 = hash(vec2(float(i) * 7.1, 29.4));

    vec3 bC = vec3(baseXZ.x, gY + H * 0.56, baseXZ.y);
    float bR = max(cRad * 1.15, H * 0.64);
    vec3 oc = o - bC;
    float proj = dot(oc, v);
    float disc = proj * proj - (dot(oc, oc) - bR * bR);
    if (disc < 0.0) continue;
    float sqD = sqrt(disc);
    if (-proj - sqD > tBest || -proj + sqD < 0.015) continue;

    // Organic curved bole leaning slightly toward the sunlit cove hollow
    vec2 lean = normalize(vec2(1.4, 11.8) - baseXZ) * 0.82;
    vec3 root = vec3(baseXZ.x, gY - 0.55, baseXZ.y);
    vec3 midBole = vec3(baseXZ.x + lean.x * 0.25, gY + H * 0.26, baseXZ.y + lean.y * 0.25);
    vec3 fork = vec3(baseXZ.x + lean.x * 0.58, gY + H * 0.50, baseXZ.y + lean.y * 0.58);
    float rBase = 0.54 + 0.14 * s1;
    // Fluted lower root-buttress bole + upper smooth pillar
    if (hitLimb(o, v, root, midBole, rBase * 1.38, rBase * 0.88, beechBark, true,
                tBest, nBest, cBest, matId, occl, 10, outTag))
      hit = true;
    if (hitLimb(o, v, midBole, fork, rBase * 0.88, rBase * 0.64, beechBark, false,
                tBest, nBest, cBest, matId, occl, 10, outTag))
      hit = true;

    // 4 curved ascending primary limbs + spreading secondary boughs
    for (int b = 0; b < 4; b++) {
      float ba = s1 * TAU + float(b) * 1.57 + 0.28 * sin(float(b) * 2.7 + s2 * 5.0);
      vec2 bDir = vec2(cos(ba), sin(ba));
      vec3 bElbow = fork + vec3(bDir.x * cRad * 0.34, H * (0.16 + 0.05 * float(b & 1)), bDir.y * cRad * 0.34);
      vec3 bTip   = bElbow + vec3(bDir.x * cRad * 0.42, H * 0.16, bDir.y * cRad * 0.42);
      if (hitLimb(o, v, fork, bElbow, rBase * 0.38, rBase * 0.22, beechBark, false,
                  tBest, nBest, cBest, matId, occl, 10, outTag))
        hit = true;
      if (hitLimb(o, v, bElbow, bTip, rBase * 0.21, rBase * 0.08, beechBark, false,
                  tBest, nBest, cBest, matId, occl, 10, outTag))
        hit = true;
    }

    if (uOpen < 0.5 || shadowOnly) {
      vec3 vetLeaf = mix(vec3(0.068, 0.155, 0.030), vec3(0.118, 0.205, 0.040), s2);
      vec2 sway = vec2(0.11, 0.06) * sin(loopRad + float(i) * 1.3);
      for (int c = 0; c < 4; c++) {
        float ca = s2 * TAU + float(c) * 1.62;
        vec2 cOff = (c == 0) ? vec2(0.0) : vec2(cos(ca), sin(ca)) * cRad * 0.48;
        float cy = gY + H * (c == 0 ? 0.86 : (c == 1 ? 0.69 : (c == 2 ? 0.74 : 0.79)));
        vec3 cPos = vec3(baseXZ.x + lean.x + cOff.x + sway.x, cy, baseXZ.y + lean.y + cOff.y + sway.y);
        vec3 cEll = (c == 0) ? vec3(cRad * 0.78, H * 0.20, cRad * 0.74)
                             : vec3(cRad * 0.56, H * 0.15, cRad * 0.54);
        if (hitBeechSpray(o, v, cPos, cEll, vetLeaf, s1 + float(c) * 0.41, !shadowOnly && uReference,
                          tBest, nBest, cBest, matId, occl, 11, outTag))
          hit = true;
      }
    }
  }

  // Dense background upper-slope beech stand (8.2 m grid so concave cove walls are richly forested!)
  if (!shadowOnly) {
    float bgCell = 8.2;
    vec2 dir = v.xz;
    if (length(dir) > 1e-4) {
      vec2 cell = floor(o.xz / bgCell);
      vec2 stepDir = sign(dir);
      vec2 tDelta = bgCell / max(abs(dir), vec2(1e-5));
      vec2 tNext = ((cell + max(stepDir, vec2(0.0))) * bgCell - o.xz) / (dir + vec2(1e-7));
      for (int s = 0; s < 22; s++) {
        float tC = min(tNext.x, tNext.y);
        if (tC > tBest || tC > 135.0) break;
        vec2 pXZ = (cell + 0.20 + 0.60 * hash2(cell + vec2(19.3, -7.1))) * bgCell;
        vec2 gRel = (pXZ - vec2(1.4, 11.8)) / vec2(13.2, 16.5);
        if (length(gRel) > 1.04 && pXZ.y > -8.0 && pXZ.y < 105.0 && abs(pXZ.x) < 75.0) {
          float gY = height(pXZ);
          float hT = 13.5 + 5.5 * hash(cell + vec2(4.2, 8.9));
          float rC = 4.2 + 1.8 * hash(cell + vec2(12.1, 2.7));
          vec3 bC = vec3(pXZ.x, gY + hT * 0.62, pXZ.y);
          vec3 oc = o - bC;
          float proj = dot(oc, v);
          if (proj * proj - (dot(oc, oc) - rC * rC * 1.45) > 0.0) {
            hitLimb(o, v, vec3(pXZ.x, gY - 0.3, pXZ.y), vec3(pXZ.x, gY + hT * 0.56, pXZ.y),
                    0.42, 0.22, beechBark, false, tBest, nBest, cBest, matId, occl, 10, outTag);
            vec3 bgLeaf = mix(vec3(0.062, 0.140, 0.028), vec3(0.125, 0.195, 0.042), hash(cell + 3.1));
            if (hitBeechSpray(o, v, vec3(pXZ.x, gY + hT * 0.76, pXZ.y), vec3(rC, hT * 0.25, rC * 0.92),
                              bgLeaf, hash(cell), false, tBest, nBest, cBest, matId, occl, 11, outTag))
              hit = true;
          }
        }
        if (tNext.x < tNext.y) { cell.x += stepDir.x; tNext.x += tDelta.x; }
        else { cell.y += stepDir.y; tNext.y += tDelta.y; }
      }
    }
  }
  return hit;
}

// ---------------------------------------------------------------------------
// Canopy-Gap Driven Beech Sapling Recruitment Field (DDA + Nurse-Log Seedlings)
// ---------------------------------------------------------------------------
const float SAP_CELL = 1.65;

bool saplingAtCell(vec2 id, out vec2 posXZ, out float openVal, out float ageClass) {
  posXZ = (id + 0.16 + 0.68 * hash2(id + vec2(23.1, -14.7))) * SAP_CELL;
  // Keep hero & close-up camera corridor cleanly clear in front of the upturned root plate & nurse log
  if (length(posXZ - vec2(-1.1, -8.2)) < 3.6) return false;
  if (length(posXZ - vec2(-0.35, -2.55)) < 3.0) return false;
  if (length(posXZ - PIT_POS) < 2.65) return false;
  // Clear a windthrow crown-fall lane directly in front of the nurse log so the log & root plate are hero focal points!
  vec2 la2 = logStart().xz, lb2 = logEnd().xz;
  vec2 pa = posXZ - la2, ba = lb2 - la2;
  float hLog = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  vec2 closestLog = la2 + ba * hLog;
  if (length(posXZ - closestLog) < 1.55) return false;
  // Keep front-south side of nurse log open (z < closestLog.y) within 3.2 m so hero & macro see the whole mossy log
  if (posXZ.y < closestLog.y && length(posXZ - closestLog) < 3.6) return false;

  for (int i = 0; i < NUM_VETS; i++) {
    vec4 vet = getVeteran(i);
    if (length(posXZ - vet.xy) < 1.85) return false;
  }
  if (posXZ.y < -10.0 || posXZ.y > 46.0 || abs(posXZ.x) > 26.0) return false;

  openVal = gapOpenness(posXZ);
  float pRecruit = mix(0.11, 0.88, band(0.16, 0.74, openVal));
  if (hash(id + vec2(9.4, 51.2)) > pRecruit) return false;

  float trait = hash(id + vec2(37.6, 8.3));
  ageClass = sat(pow(openVal, 1.25) * 1.08 - 0.08 + 0.24 * (trait - 0.5));
  return true;
}

bool intersectSapling(vec3 o, vec3 v, vec3 basePos, float ageClass, float seed, float loopRad,
                      bool shadowOnly, inout float tBest, inout vec3 nBest, inout vec3 cBest,
                      inout int matId, inout float occl, inout int outTag, inout float outAge) {
  float H = mix(0.45, 5.55, ageClass * ageClass * 0.55 + ageClass * 0.45);
  float R = mix(0.32, 1.50, sqrt(ageClass));

  float ph = loopRad + basePos.x * 0.35 + basePos.z * 0.28 + seed * TAU;
  vec2 sway = vec2(0.045, 0.028) * H * (sin(ph) + 0.30 * sin(2.0 * ph + 1.2));

  vec3 bC = basePos + vec3(sway.x * 0.5, H * 0.55, sway.y * 0.5);
  float bR = max(R * 1.15, H * 0.58) + 0.12;
  vec3 oc = o - bC;
  float proj = dot(oc, v);
  float disc = proj * proj - (dot(oc, oc) - bR * bR);
  if (disc < 0.0) return false;
  float sqD = sqrt(disc);
  if (-proj - sqD > tBest || -proj + sqD < 0.015) return false;

  bool hit = false;
  vec3 sapBark = vec3(0.20, 0.185, 0.155);
  if (!shadowOnly) {
    vec3 tip = basePos + vec3(sway.x * 0.85, H * 0.82, sway.y * 0.85);
    float r0 = mix(0.014, 0.068, ageClass);
    if (hitLimb(o, v, basePos - vec3(0.0, 0.04, 0.0), tip, r0, r0 * 0.24, sapBark, false,
                tBest, nBest, cBest, matId, occl, 20, outTag)) {
      hit = true;
      outAge = ageClass;
    }
  }

  vec3 shadeLeaf = vec3(0.055, 0.135, 0.028);
  vec3 gapLeaf   = vec3(0.23, 0.35, 0.052);
  vec3 leafCol = mix(shadeLeaf, gapLeaf, sat(ageClass * 1.15));

  int tiers = (!shadowOnly && ageClass > 0.38) ? 3 : 1;
  for (int k = 0; k < 3; k++) {
    if (k >= tiers) break;
    float kf = float(k);
    float ka = seed * TAU + kf * 2.2;
    vec2 kOff = (tiers == 1 || k == 2) ? vec2(0.0) : vec2(cos(ka), sin(ka)) * R * 0.26;
    vec3 cPos = basePos + vec3(kOff.x + sway.x * (0.72 + 0.14 * kf),
                               H * (tiers == 1 ? 0.68 : (k == 0 ? 0.52 : (k == 1 ? 0.72 : 0.88))),
                               kOff.y + sway.y * (0.72 + 0.14 * kf));
    float aspectY = mix(0.22, 0.34, ageClass);
    float sc = (k == 0 ? 0.84 : (k == 1 ? 0.72 : 0.56));
    vec3 cRad = vec3(R * sc, H * aspectY * sc, R * sc * 0.94);
    if (hitBeechSpray(o, v, cPos, cRad, leafCol, seed + kf * 0.53, !shadowOnly && uReference,
                      tBest, nBest, cBest, matId, occl, 21, outTag)) {
      hit = true;
      outAge = ageClass;
    }
  }
  return hit;
}

bool traceSaplings(vec3 o, vec3 v, float tMax, float loopRad, bool shadowOnly,
                   inout float tBest, inout vec3 nBest, inout vec3 cBest, inout int matId,
                   inout float occl, inout int outTag, inout float outAge) {
  bool hit = false;

  // 1. Explicit Nurse-Log Crest Seedlings (sprouting right along the mossy nurse log spine!)
  vec3 la = logStart(), lb = logEnd();
  for (int n = 0; n < 5; n++) {
    float u = 0.22 + float(n) * 0.15;
    float rLog = mix(0.46, 0.26, u);
    vec3 logAxis = normalize(lb - la);
    vec3 logSide = normalize(cross(vec3(0.0, 1.0, 0.0), logAxis));
    vec3 pos = mix(la, lb, u) + logSide * (0.14 * sin(u * PI)) + vec3(0.0, rLog - 0.02, 0.0);
    float age = 0.12 + 0.20 * hash(vec2(float(n) * 3.1, 7.7));
    if (intersectSapling(o, v, pos, age, 0.17 * float(n) + 0.4, loopRad, shadowOnly,
                         tBest, nBest, cBest, matId, occl, outTag, outAge))
      hit = true;
  }

  // 2. DDA Spatial Grid over the Gap Recruitment Field
  vec2 dir = v.xz;
  if (length(dir) < 1e-4) return hit;
  vec2 cell = floor(o.xz / SAP_CELL);
  vec2 stepDir = sign(dir);
  vec2 tDelta = SAP_CELL / max(abs(dir), vec2(1e-5));
  vec2 tNext = ((cell + max(stepDir, vec2(0.0))) * SAP_CELL - o.xz) / (dir + vec2(1e-7));

  int maxSteps = shadowOnly ? 14 : (uReference ? 48 : 36);
  for (int i = 0; i < 48; i++) {
    if (i >= maxSteps) break;
    float tCell = min(tNext.x, tNext.y);
    vec2 posXZ; float openVal, ageClass;
    if (saplingAtCell(cell, posXZ, openVal, ageClass)) {
      vec3 basePos = vec3(posXZ.x, height(posXZ), posXZ.y);
      if (intersectSapling(o, v, basePos, ageClass, hash(cell + 1.9), loopRad, shadowOnly,
                           tBest, nBest, cBest, matId, occl, outTag, outAge))
        hit = true;
    }
    vec2 sideCell = cell + (tNext.x < tNext.y ? vec2(0.0, stepDir.y) : vec2(stepDir.x, 0.0));
    if (!shadowOnly && saplingAtCell(sideCell, posXZ, openVal, ageClass)) {
      vec3 basePos = vec3(posXZ.x, height(posXZ), posXZ.y);
      if (intersectSapling(o, v, basePos, ageClass, hash(sideCell + 1.9), loopRad, shadowOnly,
                           tBest, nBest, cBest, matId, occl, outTag, outAge))
        hit = true;
    }
    if (tCell > tBest || tCell > (shadowOnly ? 18.0 : 58.0)) break;
    if (tNext.x < tNext.y) { cell.x += stepDir.x; tNext.x += tDelta.x; }
    else { cell.y += stepDir.y; tNext.y += tDelta.y; }
  }
  return hit;
}

vec3 opennessHeatmap(float o) {
  vec3 c0 = vec3(0.09, 0.07, 0.24);
  vec3 c1 = vec3(0.08, 0.45, 0.56);
  vec3 c2 = vec3(0.32, 0.78, 0.34);
  vec3 c3 = vec3(0.98, 0.82, 0.22);
  vec3 col = mix(c0, c1, band(0.08, 0.32, o));
  col = mix(col, c2, band(0.32, 0.60, o));
  col = mix(col, c3, band(0.60, 0.90, o));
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
  if (!customCam) eye.y = max(eye.y, height(eye.xz) + 0.65);

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  float fovScale = (viewMode == 1) ? 0.50 : 0.56;
  vec3 v = normalize(f + fovScale * (uv.x * right + uv.y * up));

  vec3 sun = normalize(SUN_DEF);
  vec3 sunCol = vec3(2.45, 2.00, 1.38);
  vec3 skyAmb = vec3(0.26, 0.36, 0.42);
  vec3 bounceCol = vec3(0.24, 0.14, 0.06);

  if (uLightMode == 2) {
    sun = normalize(vec3(-0.90, 0.22, -0.37));
    sunCol = vec3(2.55, 1.66, 0.94);
  } else if (uLightMode == 3) {
    sun = normalize(vec3(0.18, 0.34, 0.92));
    sunCol = vec3(2.70, 1.72, 0.95);
    skyAmb = vec3(0.24, 0.34, 0.44);
  } else if (uLight == 1) {
    sun = normalize(vec3(0.15, 0.94, -0.30));
    sunCol = vec3(1.85, 1.80, 1.65);
  } else if (uLight == 2) {
    sun = normalize(vec3(-0.76, 0.32, 0.56));
    sunCol = vec3(2.45, 1.72, 1.02);
  }
  sunCol *= (1.0 + 0.05 * sin(loopRad));

  float t = 0.0, lo = 0.0;
  bool hit = false;
  float ceiling = 110.0;
  if (eye.y > ceiling) t = v.y < 0.0 ? (eye.y - ceiling) / -v.y : FAR + 1.0;
  int maxSteps = uReference ? 440 : 270;
  float slopeBound = uReference ? SLOPE * 1.4 : SLOPE;
  for (int i = 0; i < 440; i++) {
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
  float tHit = hit ? t : FAR;
  vec3 hitPos = eye + tHit * v;
  vec3 hitN = vec3(0.0, 1.0, 0.0);
  int surfaceType = 0;

  if (hit) {
    int refSteps = uReference ? 8 : 6;
    for (int i = 0; i < 8; i++) {
      if (i >= refSteps) break;
      float m = 0.5 * (t + lo);
      if ((eye + m * v).y > height((eye + m * v).xz)) lo = m;
      else t = m;
    }
    tHit = t;
    hitPos = eye + tHit * v;
    float footprint = max(0.0005, tHit / uResolution.y);
    hitN = terrainNormal(hitPos.xz, max(0.018, footprint * 0.72));
    surfaceType = 1;
  }

  float wT; vec3 wN, wC; int wPart = 0;
  if (traceWindthrow(eye, v, tHit, wT, wN, wC, wPart)) {
    tHit = wT;
    hitPos = eye + tHit * v;
    hitN = wN;
    surfaceType = (wPart == 2) ? 3 : 2;
  }

  if (surfaceType > 0) {
    vec2 q = hitPos.xz;
    float open = gapOpenness(q);
    float footprint = max(0.0005, tHit / uResolution.y);
    vec3 albedo = (surfaceType == 1) ? floorMaterial(hitPos, hitN, footprint) : wC;

    if (surfaceType == 1) {
      float bumpFade = 1.0 - band(0.06, 0.45, footprint);
      vec2 bq = q * 4.5;
      hitN = normalize(hitN + bumpFade * 0.24 * vec3(vnoise(bq + vec2(0.14, 0.0)) - vnoise(bq - vec2(0.14, 0.0)),
                                                     0.0,
                                                     vnoise(bq + vec2(0.0, 0.14)) - vnoise(bq - vec2(0.0, 0.14))));
    }

    float vis = 1.0;
    float reach = 0.16;
    for (int i = 0; i < 36; i++) {
      vec3 sp = hitPos + sun * reach;
      float g = sp.y - height(sp.xz);
      vis = min(vis, sat(0.5 + g / (0.04 + reach * 0.06)));
      if (vis < 0.01 || reach > 110.0) break;
      reach += clamp(g * 0.58, reach * 0.12 + 0.06, reach * 0.26 + 1.5);
    }

    vec2 sunProj = q + sun.xz * (8.5 / max(sun.y, 0.28));
    float openSun = gapOpenness(sunProj);
    float fleck = vnoise(sunProj * 1.15 + vec2(0.32 * sin(loopRad), 0.24 * cos(loopRad)));
    float canopyTrans = sat(openSun * 1.18 + 0.22 * (fleck - 0.5));
    if (surfaceType == 1 && vis > 0.05 && length(q - ROOT_BASE) < 12.0) {
      float swT; vec3 swN, swC; int swP;
      if (traceWindthrow(hitPos + hitN * 0.06, sun, 10.0, swT, swN, swC, swP)) vis *= 0.20;
    }
    vis *= mix(0.16, 1.0, band(0.14, 0.72, canopyTrans));

    float nd = max(dot(hitN, sun), 0.0);
    vec3 ambCol = mix(skyAmb * 0.72, skyAmb * vec3(1.12, 1.18, 0.96), open);
    vec3 illum = ambCol * (0.48 + 0.52 * hitN.y) + bounceCol * (0.50 - 0.50 * hitN.y) + sunCol * nd * vis;
    color = albedo * illum;

    float haze = 1.0 - exp(-tHit / HAZE);
    vec3 fogCol = mix(vec3(0.46, 0.52, 0.48), sky(vec3(v.x, 0.05, v.z), sun, loopRad) * 0.85, 0.55);
    color = mix(color, fogCol, haze);

    if (uDebug == 1) {
      vec3 hCol = opennessHeatmap(open);
      float iso = 1.0 - band(0.03, 0.09, abs(fract(open * 5.0) - 0.5));
      float vetRing = 0.0;
      for (int i = 0; i < NUM_VETS; i++) {
        vec4 vet = getVeteran(i);
        vetRing = max(vetRing, 1.0 - band(0.07, 0.18, abs(length(q - vet.xy) - vet.z)));
      }
      color = hCol * (0.48 + 0.52 * sat(dot(hitN, sun)));
      color = mix(color, vec3(0.98), iso * 0.35 + vetRing * 0.75);
      if (surfaceType == 2) color = vec3(0.95, 0.32, 0.18) * (0.45 + 0.55 * sat(dot(hitN, sun)));
      if (surfaceType == 3) color = vec3(0.98, 0.68, 0.16) * (0.45 + 0.55 * sat(dot(hitN, sun)));
    } else if (uDebug == 2) {
      float contour = 1.0 - band(0.03, 0.10, abs(fract(hitPos.y * 0.5) - 0.5));
      vec3 idCol = (surfaceType == 2) ? vec3(0.92, 0.28, 0.18) :
                   (surfaceType == 3) ? vec3(0.96, 0.66, 0.14) : vec3(0.32, 0.38, 0.30);
      color = mix(idCol * (0.42 + 0.58 * sat(dot(hitN, sun))), vec3(0.96), contour * (surfaceType == 1 ? 0.32 : 0.0));
    }
  } else if (uDebug != 0) {
    color = vec3(0.10, 0.12, 0.15);
  }

  float vegT = tHit;
  vec3 vegN = vec3(0.0, 1.0, 0.0), vegC = vec3(0.2);
  int vegMat = 0, vegTag = 0;
  float vegOcc = 1.0, sapAge = 0.0;
  bool hitVeg = false;

  if (traceVeterans(eye, v, tHit, loopRad, false, vegT, vegN, vegC, vegMat, vegOcc, vegTag)) hitVeg = true;
  if (traceSaplings(eye, v, vegT, loopRad, false, vegT, vegN, vegC, vegMat, vegOcc, vegTag, sapAge)) hitVeg = true;

  if (hitVeg) {
    vec3 vp = eye + v * vegT;
    float shVis = 1.0;
    for (int j = 1; j <= 5; j++) {
      float r = float(j * j) * 1.1;
      if ((vp + sun * r).y < height((vp + sun * r).xz)) { shVis = 0.22; break; }
    }
    if (vegTag >= 20) {
      float openHere = gapOpenness(vp.xz + sun.xz * 2.5);
      shVis *= mix(0.26, 1.0, band(0.18, 0.68, openHere));
    }
    float diff = max(0.0, dot(vegN, sun));
    float wrap = sat((dot(vegN, sun) + 0.44) / 1.44);
    float dTerm = (vegMat == 2) ? wrap : diff;
    float back = pow(sat(dot(v, sun)), 2.8) * (vegMat == 2 ? (vegTag >= 20 ? 1.15 : 0.78) : 0.0);
    vec3 sss = vegC * vec3(1.55, 1.65, 0.55) * back * (0.35 + 0.65 * shVis);
    vec3 amb = skyAmb * (0.52 + 0.48 * vegN.y) * vegOcc + bounceCol * (0.50 - 0.50 * vegN.y) * 0.85;
    vec3 vCol = vegC * (amb + sunCol * shVis * (0.12 + 0.88 * dTerm) * vegOcc) + sss;

    float haze = 1.0 - exp(-vegT / HAZE);
    vec3 fogCol = mix(vec3(0.46, 0.52, 0.48), sky(vec3(v.x, 0.05, v.z), sun, loopRad) * 0.85, 0.55);
    color = mix(vCol, fogCol, haze);

    if (uDebug == 1) {
      if (vegTag >= 20) {
        vec3 ageCol = mix(vec3(0.16, 0.48, 0.92), vec3(0.22, 0.86, 0.36), band(0.05, 0.52, sapAge));
        ageCol = mix(ageCol, vec3(1.0, 0.84, 0.16), band(0.52, 0.92, sapAge));
        color = ageCol * (0.45 + 0.55 * wrap);
      } else {
        color = vec3(0.18, 0.22, 0.28) * (0.42 + 0.58 * wrap);
      }
    } else if (uDebug == 2) {
      vec3 idCol = (vegTag == 10) ? vec3(0.52, 0.56, 0.64) :
                   (vegTag == 11) ? vec3(0.10, 0.42, 0.26) : vec3(0.32, 0.90, 0.42);
      color = idCol * (0.42 + 0.58 * wrap);
    }
  }

  if (uDebug == 0) color = aces(color * 1.10);
  vec3 outCol = pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2));
  if (uLightMode == 1 && uDebug == 0) {
    float g = dot(outCol, vec3(0.2126, 0.7152, 0.0722));
    outCol = vec3(g);
  }
  fragColor = vec4(outCol, 1.0);
}
