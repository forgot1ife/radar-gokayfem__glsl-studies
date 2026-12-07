#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-58-waterfall-plunge-amphitheater
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// Polynomial smooth minimum and tetrahedral SDF gradient adapted from Inigo Quilez (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Hanging-valley waterfall plunge amphitheater: true 3D overhanging SDF contrasting a notched
// resistant columnar basalt caprock lip over a deeply undercut soft-shale retreat face, scoured
// impact plunge pool with mossy fallen caprock collapse boulders, braided ballistic waterfall
// curtain, terrain-bounded Beer-Lambert recirculating spray vortex, and rooted boreal conifers.
// World coordinates in metres; +Y up. See terrain/README.md.

uniform vec2 uResolution;
uniform float uTime;      // elapsed seconds (3.0s seamless loop; hero sampled at t = 1.2)
uniform float uOpen;      // 0.0 = normal alpine cascade; > 0.5 = high spring-melt discharge
uniform int uLightMode;   // 0 = Hero, 1 = Neutral Grayscale, 2 = Grazing, 3 = Backlit
uniform int uCamMode;     // 0 = Hero gorge view, 1 = Close-up on caprock lip & undercut amphitheater
uniform int uView, uLight, uDebug;
uniform float uSlide;     // lateral camera translation in metres
uniform bool uReference;  // finer primary traversal & volumetric spray sampling
uniform vec3 uEye, uTarget;
out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }

// Polynomial smooth minimum & maximum (Inigo Quilez, MIT)
float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - 0.25 * h * h * k;
}
float smax(float a, float b, float k) { return -smin(-a, -b, k); }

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
float hash3(vec3 p) {
  p = fract(p * vec3(0.1031, 0.1030, 0.0973));
  p += dot(p, p.yxz + 33.33);
  return fract((p.x + p.y) * p.z);
}
float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float vnoise3(vec3 p) {
  vec3 i = floor(p);
  vec3 f = p - i;
  vec3 u = f * f * (3.0 - 2.0 * f);
  float n000 = hash3(i + vec3(0, 0, 0));
  float n100 = hash3(i + vec3(1, 0, 0));
  float n010 = hash3(i + vec3(0, 1, 0));
  float n110 = hash3(i + vec3(1, 1, 0));
  float n001 = hash3(i + vec3(0, 0, 1));
  float n101 = hash3(i + vec3(1, 0, 1));
  float n011 = hash3(i + vec3(0, 1, 1));
  float n111 = hash3(i + vec3(1, 1, 1));
  float nx00 = mix(n000, n100, u.x);
  float nx10 = mix(n010, n110, u.x);
  float nx01 = mix(n001, n101, u.x);
  float nx11 = mix(n011, n111, u.x);
  return mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
}
const mat2 R2 = mat2(0.8, 0.6, -0.6, 0.8);
float fbm(vec2 p) {
  float v = 0.54 * vnoise(p);
  p = R2 * p * 2.03 + vec2(17.1, 9.3);
  v += 0.27 * vnoise(p);
  p = R2 * p * 2.05 + vec2(-8.4, 13.7);
  v += 0.13 * vnoise(p);
  p = R2 * p * 2.02 + vec2(5.2, -11.1);
  v += 0.06 * vnoise(p);
  return v;
}
float fbm3(vec2 p) {
  float v = 0.58 * vnoise(p);
  p = R2 * p * 2.04 + vec2(11.3, 6.7);
  v += 0.28 * vnoise(p);
  p = R2 * p * 2.02 + vec2(-7.1, 12.2);
  v += 0.14 * vnoise(p);
  return v;
}
float fbmVol(vec3 p) {
  float v = 0.55 * vnoise3(p);
  p = p * 2.03 + vec3(11.3, 7.1, -5.4);
  v += 0.30 * vnoise3(p);
  p = p * 2.05 + vec3(-6.2, 13.7, 9.1);
  v += 0.15 * vnoise3(p);
  return v;
}
float ridge(vec2 p) { return 1.0 - abs(2.0 * fbm(p) - 1.0); }
float ridge3(vec2 p) { return 1.0 - abs(2.0 * fbm3(p) - 1.0); }

// --- Amphitheater, Hanging Valley & Caprock Geometry Constants (metres) ---
const vec2 POOL_CTR = vec2(0.0, 26.0);
const float LIP_Y   = 22.4;   // Elevation of resistant caprock lip notch
const float CAP_BOT = 17.4;   // Underside of resistant columnar basalt caprock slab
const float CAP_TOP = 24.6;   // Upper caprock bench elevation

// Exact curving caprock lip Z-coordinate matching the amphitheater wall arc at the headwall!
float lipZ(float x) {
  float rAmp = 19.6;
  float x2 = min(x * x, rAmp * rAmp * 0.85);
  return POOL_CTR.y + sqrt(rAmp * rAmp - x2) + 0.45 * sin(x * 0.55);
}

// True 3D horizontal retreat distance (m) of the soft underlying shale beneath the overhanging caprock!
float undercutProfile(vec3 p) {
  vec2 rel = p.xz - POOL_CTR;
  float arcMask = band(-6.0, 14.0, rel.y) * (1.0 - band(18.0, 32.0, abs(rel.x)));
  // Deepest grotto recess (~10.5 m!) spans y = 2..14 m, tightening cleanly up to CAP_BOT (17.4 m)
  float yBell = band(-1.5, 4.0, p.y) * (1.0 - band(13.2, CAP_BOT + 0.4, p.y));
  float centerFocus = 0.68 + 0.32 * exp(-sq(p.x / 15.0));
  return 10.6 * arcMask * yBell * centerFocus;
}

// Organic angular fallen caprock collapse boulders resting solidly around the pool threshold & foreground banks
float sdFallenBoulders(vec3 p) {
  if (p.y > 6.5 || p.y < -3.5 || abs(p.x) > 26.0 || p.z < -20.0 || p.z > 30.0) return 99.0;
  float d = 99.0;
  const int NB = 9;
  const vec4 BLKS[NB] = vec4[NB](
    vec4(-11.2, 0.35,  6.8, 3.0),
    vec4(-14.6, 0.85, 13.4, 3.4),
    vec4( 11.4, 0.40,  8.5, 2.9),
    vec4( 14.8, 0.90, 16.0, 3.3),
    vec4( -8.6, 0.15, -1.8, 2.5),
    vec4(  8.8, 0.25, -2.6, 2.6),
    vec4( -4.2, -0.35, 8.8, 1.9),
    vec4(  5.2, -0.30, 5.2, 1.8),
    vec4( 12.6, 0.65,  1.4, 2.7)
  );
  for (int i = 0; i < NB; i++) {
    vec4 b = BLKS[i];
    vec3 q = p - b.xyz;
    // Rotate each boulder deterministically for natural angular talus posture
    float ang = float(i) * 1.15;
    float ca = cos(ang), sa = sin(ang);
    q.xz = mat2(ca, -sa, sa, ca) * q.xz;
    vec3 sc = vec3(b.w * 1.15, b.w * 0.64, b.w * 0.92);
    // Faceted rock boulder via displaced ellipsoid + plane cleavage
    float ell = (length(q / sc) - 1.0) * min(sc.x, min(sc.y, sc.z));
    float facet = (ridge3(q.xz * 0.55 + q.y * 0.45 + float(i) * 5.7) - 0.5) * 0.62
                + (fbm3(q.xz * 1.4 - q.y * 0.9) - 0.5) * 0.24;
    d = min(d, ell + facet);
  }
  return d;
}

// Base gorge + hanging-valley + overhanging amphitheater 3D rock SDF
float mapTerrainEx(vec3 p, out float outUndercut, out float outIsCaprock, out float outIsBoulder) {
  vec2 q = p.xz;
  vec2 rel = q - POOL_CTR;
  float rPool = length(rel);

  // Open lower gorge (widened cleanly so Hero camera has a commanding unobstructed vista!)
  float streamAxis = 1.8 * sin(q.y * 0.055) - 0.8 * sin(q.y * 0.11);
  float dStream = abs(q.x - streamAxis);

  float amphRadius = 19.6 + 1.3 * (fbm3(q * 0.085) - 0.5);
  float cavityAmp = rPool - amphRadius;
  float gorgeHalfW = 15.8 + 3.4 * band(12.0, -24.0, q.y) + 1.5 * (fbm3(q * 0.065) - 0.5);
  float cavityGorge = (q.y < POOL_CTR.y)
                    ? (dStream - gorgeHalfW)
                    : length(vec2(max(0.0, dStream - gorgeHalfW), q.y - POOL_CTR.y));
  float dWall2D = smin(cavityAmp, cavityGorge, 6.5);

  // Genuine 3D horizontal retreat inside the undercut shale zone beneath the caprock
  float recess = undercutProfile(p);
  outUndercut = sat(recess / 9.8);
  float dWall3D = dWall2D - recess;

  // Crisp vertical columnar basalt ribs on the resistant caprock vs horizontal shale ledges below
  float isCap = band(CAP_BOT - 0.5, CAP_BOT + 0.7, p.y) * (1.0 - band(CAP_TOP + 0.3, CAP_TOP + 1.9, p.y));
  outIsCaprock = isCap;
  float colAngle = atan(rel.x, rel.y);
  float colRibs = (abs(fract(colAngle * 16.0 + 0.28 * vnoise(q * 0.18)) - 0.5) - 0.24) * 0.92 * isCap;
  float shaleLedge = (sin(p.y * 2.1 + fbm3(q * 0.16) * 3.2) * 0.44 + (ridge3(q * 0.14 + p.y * 0.08) - 0.5) * 0.65)
                   * (1.0 - isCap) * band(0.5, 17.4, p.y);
  float wallNoise = 1.35 * (fbm3(q * 0.10 + vec2(0.0, p.y * 0.045)) - 0.5);

  // Hanging-valley upper river channel & gentle U-shaped alpine valley behind the caprock lip
  float upperAxis = 2.6 * sin(max(0.0, q.y - 44.0) * 0.045);
  float dUpperChan = abs(q.x - upperAxis);
  float hangWall = band(7.2, 42.0, dUpperChan) * (10.0 + 18.0 * fbm(q * 0.028));
  float upperSlope = max(0.0, q.y - 44.0) * 0.042;
  float notchCut = -2.45 * (1.0 - band(4.0, 7.6, dUpperChan));
  float upperFloor = CAP_TOP + notchCut + upperSlope + hangWall;

  // Outer valley slopes & distant glaciated alpine peaks framing the horizon with ~24% sky!
  float sideHigh = band(18.0, 66.0, abs(q.x)) * (14.0 + 24.0 * fbm(q * 0.022));
  float farMtn = band(95.0, 290.0, q.y) * (24.0 + 62.0 * ridge(q * 0.0062 + vec2(1.7, -2.3)));
  float southMtn = band(-55.0, -260.0, q.y) * (18.0 + 44.0 * ridge(q * 0.0082));
  float topSurface = upperFloor + sideHigh * band(18.0, 58.0, q.y + 38.0) + farMtn + southMtn
                   + 1.3 * (fbm(q * 0.065) - 0.5);

  // Scoured impact plunge-pool basin & rocky boulder threshold sill with an open central outlet channel!
  float boilDist = length(q - vec2(0.0, 35.8));
  float poolScour = -4.8 * exp(-sq(boilDist / 13.5)) - 1.6 * (1.0 - band(8.0, 17.5, rPool));
  float sill = 0.85 * exp(-sq((q.y - 7.5) / 4.8)) * band(3.2, 8.2, abs(q.x - streamAxis)) * (1.0 - band(10.0, 16.0, abs(q.x)));
  float downSlope = min(0.0, q.y - 6.0) * 0.045;
  float bankRise = 2.8 * band(5.2, 13.5, dStream) * band(16.0, -4.0, q.y);
  float lowerFloor = poolScour + sill + downSlope + bankRise + 0.46 * (fbm3(q * 0.24) - 0.5);

  // Compose overhanging 3D rock solid + fallen boulders
  float dTop = p.y - topSurface;
  float dWall = -(dWall3D + colRibs + shaleLedge + wallNoise);
  float dCliff = smax(dTop, dWall, 1.3);
  float dFloor = p.y - lowerFloor;
  float dRock = smin(dCliff, dFloor, 2.2);

  float dBoulders = sdFallenBoulders(p);
  outIsBoulder = (dBoulders < dRock) ? 1.0 : 0.0;
  dRock = smin(dRock, dBoulders, 0.35);

  return dRock * 0.44;
}

float mapTerrainFast(vec3 p) {
  float a, b, c;
  return mapTerrainEx(p, a, b, c);
}

// --- Braided Ballistic Free-Falling Waterfall Curtain SDF ---
// Parabolic trajectory z(x, y) = lipZ(x) - v0 * sqrt(2 * (LIP_Y - y) / g)
float waterfallZ(float x, float y) {
  float fallH = max(0.0, LIP_Y + 0.35 - y);
  float v0 = mix(3.70, 4.65, step(0.5, uOpen));
  float tFall = sqrt(2.0 * fallH / 9.81);
  return lipZ(x) - v0 * tFall;
}

float mapWaterfall(vec3 p, float phase, out float fallFrac, out float streakTex, out float chuteCore) {
  fallFrac = sat((LIP_Y + 0.35 - p.y) / (LIP_Y + 0.8));
  streakTex = 0.5;
  chuteCore = 0.5;
  if (p.y > LIP_Y + 1.2 || p.y < -0.5 || abs(p.x) > 10.5 || p.z < 30.0 || p.z > 48.0) return 99.0;

  float halfW = mix(5.4, 7.2, step(0.5, uOpen)) * (0.94 + 0.14 * fallFrac);
  float zTarget = waterfallZ(p.x, p.y);

  // Dual-phase seamless 3.0s gravity-accelerated downward advection along the ballistic curtain
  float p0 = fract(phase);
  float p1 = fract(phase + 0.5);
  float wb = 1.0 - abs(2.0 * p0 - 1.0);
  // Stretched gravity vertical coordinate so falling ribbons elongate as speed increases downward!
  float yAccel = p.y * 0.28 + sqrt(max(0.0, LIP_Y + 0.5 - p.y)) * 0.62;
  float st0 = fbm3(vec2(p.x * 0.95, yAccel + p0 * 6.4));
  float st1 = fbm3(vec2(p.x * 0.95 + 3.7, yAccel + p1 * 6.4));
  float rib0 = vnoise(vec2(p.x * 2.4, yAccel * 0.82 + p0 * 8.0));
  float rib1 = vnoise(vec2(p.x * 2.4 - 2.3, yAccel * 0.82 + p1 * 8.0));
  streakTex = mix(st1, st0, wb) * 0.62 + mix(rib1, rib0, wb) * 0.38;

  // Natural multi-chute braided silhouette (3 primary plunging water lobes + wispy outer strands!)
  float chuteWave = 0.55 + 0.45 * cos(p.x * 1.15 + 0.6 * sin(p.x * 0.42));
  chuteCore = sat(chuteWave * 0.65 + streakTex * 0.55);
  float raggedEdge = (streakTex - 0.5) * mix(0.65, 2.2, fallFrac);
  float billow = (chuteWave - 0.5) * 0.72 + (streakTex - 0.5) * mix(0.45, 1.55, fallFrac);

  // Thickens slightly at top lip roll-over and expands organically into aerated plumes near bottom boil
  float thick = mix(0.46, 1.15, fallFrac) * (0.65 + 0.65 * chuteCore) + 0.25 * step(0.5, uOpen);
  float dx = max(0.0, abs(p.x) - (halfW + raggedEdge));
  float dz = abs(p.z - (zTarget + billow)) - thick;
  float dy = max(p.y - (LIP_Y + 0.35), -0.45 - p.y);
  float dSheet = length(vec2(dx, max(dz, 0.0))) + min(max(dx, dz), 0.0);
  dSheet = max(dSheet, dy);
  return dSheet * 0.58;
}

// Lower plunge pool, frothy impact boil dome & downstream outlet river surface
float lowerWaterY(vec2 q, float phase) {
  float downSlope = min(0.0, q.y - 6.0) * 0.045;
  float boilD = length(q - vec2(0.0, 36.2));
  // Churning aerated impact boil cushion hiding the base of the falling curtain organically!
  float boilWave = 0.92 * exp(-sq(boilD / 5.4)) *
                   (0.78 + 0.22 * sin(boilD * 2.4 - TAU * phase * 2.0) + 0.18 * (vnoise(q * 0.85) - 0.5));
  return 0.0 + downSlope + boilWave;
}

// --- Deterministic Rooted Boreal Conifers & Mossy Gorge Shrubs ---
struct VegHit {
  float t;
  vec3 N;
  vec3 albedo;
  float species; // 0 = mossy cliff/bank shrub, 1 = boreal alpine spruce
  float age;
};

float approxGroundY(vec2 q) {
  float y = (q.y > 38.0 || abs(q.x) > 19.0) ? 31.0 : 4.2;
  for (int k = 0; k < 6; k++) {
    float d = mapTerrainFast(vec3(q.x, y, q.y));
    y -= d * 1.25;
  }
  return y;
}

bool traceTreeCell(vec3 ro, vec3 rd, vec2 cellId, float cellSz, inout VegHit vh) {
  vec2 rnd = hash2(cellId + vec2(27.1, 11.9));
  float spawnRnd = hash(cellId * 1.31 + 4.3);
  vec2 rootXZ = (cellId + 0.18 + 0.64 * rnd) * cellSz;

  float rPool = length(rootXZ - POOL_CTR);
  if (rPool < 21.8 && rootXZ.y > 8.0) return false;
  if (rootXZ.y < 14.0 && abs(rootXZ.x) < 13.5) return false;
  if (rootXZ.y > 38.0 && abs(rootXZ.x) < 7.6) return false;
  if (length(rootXZ - ro.xz) < 7.0) return false;

  vec2 toCol = rootXZ - ro.xz;
  float proj = dot(toCol, rd.xz) / max(dot(rd.xz, rd.xz), 1e-5);
  if (proj < -4.0 || proj > vh.t + 4.0) return false;
  vec2 perp = toCol - rd.xz * proj;
  if (dot(perp, perp) > 18.0) return false;

  if (spawnRnd > 0.68) return false;

  float ry = approxGroundY(rootXZ);
  if (ry < 1.2 || (ry > 7.5 && ry < 22.8)) return false;
  float hX = approxGroundY(rootXZ + vec2(1.2, 0.0));
  float hZ = approxGroundY(rootXZ + vec2(0.0, 1.2));
  if (sq((hX - ry) / 1.2) + sq((hZ - ry) / 1.2) > 0.55) return false;

  float age = hash(cellId + vec2(61.4, 23.7));
  bool isSpruce = (ry > 21.0) || (hash(cellId + 89.2) > 0.30);
  float treeH = isSpruce ? mix(6.8, 13.8, age) : mix(1.5, 2.9, age);
  float baseR = isSpruce ? mix(2.2, 3.8, age) : mix(1.3, 2.3, age);

  vec3 center = vec3(rootXZ.x, ry + treeH * 0.52, rootXZ.y);
  vec3 radii = vec3(baseR, treeH * 0.54, baseR);

  float phase = fract(uTime / 3.0);
  float sway = sin(TAU * phase + rootXZ.x * 0.23 + rootXZ.y * 0.19) * 0.055;
  vec2 lean = vec2(sway, -sway * 0.5);

  vec3 o = ro - center;
  vec3 d = rd;
  o.xz -= lean * max(0.0, o.y + treeH * 0.5);
  d.xz -= lean * d.y;
  vec3 a = d / radii;
  vec3 b = o / radii;
  float aa = dot(a, a), bb = dot(a, b);
  float disc = bb * bb - aa * (dot(b, b) - 1.0);
  if (disc <= 0.0) return false;

  float mid = -bb / aa;
  float halfS = sqrt(disc) / aa;
  float tNear = max(0.05, mid - halfS);
  float tFar = min(vh.t, mid + halfS);
  if (tFar <= tNear) return false;

  float stride = max(0.07, (tFar - tNear) / 11.0);
  float at = tNear;
  for (int s = 0; s < 12; s++) {
    if (at >= tFar) break;
    vec3 rad = b + at * a;
    vec3 pos = ro + at * rd;
    float hNorm = sat((rad.y + 1.0) * 0.5);
    float coneR = isSpruce ? (1.0 - 0.86 * hNorm) * (0.82 + 0.24 * sin(hNorm * 22.0 + age * 8.0))
                           : sqrt(max(0.0, 1.0 - sq(rad.y)));
    float az = atan(rad.z, rad.x);
    float boughs = 0.5 + 0.5 * cos(az * 6.0 + hNorm * 10.0 + age * 12.0);
    float needles = 0.56 * vnoise(pos.xz * 2.8 + pos.y * 2.2 + age * 13.0)
                  + 0.44 * vnoise(pos.xy * 7.5 + pos.z * 5.2);
    float rH = length(rad.xz);
    float fill = coneR - rH - 0.26 * (1.0 - boughs) * rH;
    if (fill > 0.04 + (needles - 0.48) * 0.65) {
      vh.t = at;
      vh.N = normalize(vec3(rad.x, 0.35 + 0.45 * rad.y, rad.z) +
                       0.48 * vec3(needles - 0.5, 0.25, vnoise(pos.zy * 5.8) - 0.5));
      vec3 spDark = vec3(0.036, 0.088, 0.042);
      vec3 spLit  = vec3(0.082, 0.158, 0.062);
      vec3 shMoss = vec3(0.095, 0.185, 0.052);
      vec3 col = isSpruce ? mix(spDark, spLit, age * 0.6 + hNorm * 0.4) : shMoss;
      vh.albedo = col * (0.58 + 0.72 * needles) * (0.55 + 0.45 * hNorm);
      vh.species = isSpruce ? 1.0 : 0.0;
      vh.age = age;
      return true;
    }
    at += stride;
  }
  return false;
}

void traceVegetation(vec3 ro, vec3 rd, float maxT, inout VegHit vh) {
  vh.t = maxT;
  vh.species = -1.0;
  float maxRange = min(maxT, 180.0);
  if (maxRange < 2.0) return;
  const float CELL = 7.5;
  vec3 hitP = ro + rd * maxRange;
  vec2 cHit = floor(hitP.xz / CELL);
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      traceTreeCell(ro, rd, cHit + vec2(float(i), float(j)), CELL, vh);
    }
  }
  // Check rim/skyline corridor around z ~ 45..65 so hanging-valley rim conifers silhouette cleanly against sky!
  if (rd.z > 0.15) {
    float tRim = (52.0 - ro.z) / rd.z;
    if (tRim > 4.0 && tRim < maxRange) {
      vec3 rimP = ro + rd * tRim;
      vec2 cRim = floor(rimP.xz / CELL);
      if (length(cRim - cHit) > 1.5) {
        for (int j = -1; j <= 1; j++) {
          for (int i = -1; i <= 1; i++) {
            traceTreeCell(ro, rd, cRim + vec2(float(i), float(j)), CELL, vh);
          }
        }
      }
    }
  }
}

// --- Material Response: Columnar Basalt Caprock, Wet Laminated Shale Retreat Face & Mossy Boulders ---
vec3 rockMaterial(vec3 p, vec3 N, float undercut, float isCap, float isBoulder, float footprint) {
  vec2 q = p.xz;
  float macro = fbm(q * 0.14);
  float fine = fbm3(q * 0.85 + p.y * 0.45);

  // 1) Resistant columnar basalt/dolostone caprock: weathered slate-charcoal with warm ochre-iron oxidation
  vec3 capDark = vec3(0.115, 0.122, 0.132);
  vec3 capRust = vec3(0.32, 0.24, 0.175);
  vec3 capCol = mix(capDark, capRust, band(0.28, 0.76, macro) * 0.68 + 0.24 * fine);

  // 2) Soft laminated shale/siltstone retreat face beneath caprock: wet dark slate-umber horizontal bands
  float beds = 0.5 + 0.5 * sin(p.y * 3.8 + fbm3(q * 0.18) * 3.4);
  vec3 shaleDark = vec3(0.085, 0.090, 0.098);
  vec3 shaleBand = vec3(0.225, 0.190, 0.155);
  vec3 shaleCol = mix(shaleDark, shaleBand, beds * 0.72 + 0.28 * fine);

  vec3 col = mix(shaleCol, capCol, sat(isCap + isBoulder * 0.85));

  // 3) Lush spray-fed emerald moss & alpine meadow turf on ledges, hanging-valley rim & wet boulders!
  float sprayZone = 1.0 - band(16.0, 50.0, length(q - POOL_CTR));
  float mossNoise = fbm(q * 0.20 + vec2(3.1, -1.7));
  float upMask = band(0.42, 0.82, N.y);
  float notSubmerged = band(0.22, 1.30, p.y);
  float mossMask = upMask * notSubmerged * band(0.22, 0.64, mossNoise + 0.25 * sprayZone) *
                   (1.0 - 0.88 * undercut);
  vec3 lushMoss   = mix(vec3(0.055, 0.145, 0.032), vec3(0.155, 0.265, 0.055), fbm3(q * 0.72));
  vec3 alpineTurf = mix(vec3(0.088, 0.155, 0.056), vec3(0.185, 0.215, 0.082), macro);
  vec3 greenCol = mix(alpineTurf, lushMoss, sat(sprayZone + isBoulder));
  col = mix(col, greenCol, sat(mossMask * 0.90));

  // 4) Wet glossy darkening inside the dripping spray zone, undercut grotto & channel lip (never pure black!)
  float wetSpray = sat(undercut * 1.15 + (1.0 - band(12.0, 28.0, length(q - vec2(0.0, 36.0)))) * (1.0 - band(19.0, 24.5, p.y)));
  float wetShore = 1.0 - band(0.0, 1.8, p.y);
  float wetUpper = (1.0 - band(4.5, 7.2, abs(q.x))) * band(34.0, 46.0, q.y) * (1.0 - band(22.2, 24.0, p.y));
  float wet = sat(max(wetSpray, max(wetShore, wetUpper)));
  col *= mix(1.0, 0.56, wet);

  float grit = (vnoise(q * 5.2 + p.y * 3.4) - 0.5) * (1.0 - band(0.03, 0.35, footprint));
  return col * (0.92 + 0.20 * grit);
}

// --- Terrain-Bounded Recirculating Spray & Mist Plume (Beer-Lambert + Henyey-Greenstein) ---
float sampleSprayDensity(vec3 p, float phase, out float vortexUp) {
  vortexUp = 0.0;
  vec3 rel = p - vec3(0.0, 0.8, 36.2);
  float rHoriz = length(rel.xz);
  if (rHoriz > 23.0 || p.y < -0.2 || p.y > 21.0) return 0.0;

  // Strictly bounded by terrain SDF: fades to zero smoothly against the curving amphitheater walls & floor!
  float dTerr = mapTerrainFast(p);
  float wallBound = band(0.0, 2.2, dTerr);
  if (wallBound <= 0.001) return 0.0;

  // Toroidal recirculation vortex: intense billowing mist cushion around impact boil, rolling outward & upward
  float ringR = 8.2;
  float dTor = length(vec2(rHoriz - ringR, (p.y - 4.4) * 0.85));
  float boilCore = exp(-sq(rHoriz / 7.8)) * exp(-sq(max(0.0, p.y - 1.0) / 4.8));
  float plumeShell = exp(-sq(dTor / 7.0)) * band(-0.2, 1.8, p.y) * (1.0 - band(11.5, 18.8, p.y));
  float grottoMist = band(36.0, 44.0, p.z) * (1.0 - band(49.0, 56.0, p.z)) *
                     exp(-sq(p.x / 11.5)) * band(0.0, 3.0, p.y) * (1.0 - band(13.0, 18.0, p.y));

  float envelope = sat(boilCore * 0.92 + plumeShell * 0.62 + grottoMist * 0.48);
  if (envelope < 0.02) return 0.0;

  // Seamless 3.0s toroidal recirculation streamlines (outward at base, upward along walls, curling back inward)
  vec2 radDir = (rHoriz > 0.05) ? (rel.xz / rHoriz) : vec2(0.0, -1.0);
  float vRadial = (p.y < 6.0) ? 1.0 : -0.65;
  float vVert   = (rHoriz > 4.2) ? 0.95 : -0.85;
  vortexUp = sat(0.5 + 0.5 * vVert);
  vec3 flowVec = vec3(radDir.x * vRadial, vVert, radDir.y * vRadial);

  float p0 = fract(phase);
  float p1 = fract(phase + 0.5);
  float wb = 1.0 - abs(2.0 * p0 - 1.0);
  vec3 q0 = p * 0.25 - flowVec * p0 * 2.8;
  vec3 q1 = p * 0.25 - flowVec * p1 * 2.8 + vec3(4.7, 2.3, -3.1);
  float turb = mix(fbmVol(q1), fbmVol(q0), wb);

  float floodBoost = mix(1.0, 1.38, step(0.5, uOpen));
  return envelope * band(0.30, 0.80, turb) * wallBound * 0.125 * floodBoost;
}

// --- Sky & Alpine Valley Atmosphere ---
vec3 sky(vec3 v, vec3 sun, float phase) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  vec3 zenith = vec3(0.075, 0.22, 0.50);
  vec3 horizon = mix(vec3(0.66, 0.78, 0.88), vec3(0.98, 0.85, 0.68), pow(s, 2.5));
  vec3 c = mix(horizon, zenith, pow(sat(y), 0.46));
  c += vec3(0.44, 0.31, 0.16) * pow(s, 6.5) * (1.0 - 0.52 * sat(y));

  vec2 q = v.xz / (y + 0.065);
  q = R2 * q * vec2(0.70, 1.32) + vec2(31.0, 14.0);
  float drift = 0.075 * sin(TAU * phase);
  float cloud = 0.66 * fbm(q * 0.72 + vec2(drift, 0.0)) + 0.24 * fbm(q * 2.5 - vec2(0.0, drift)) + 0.10 * vnoise(q * 8.5);
  float vapor = band(0.44, 0.72, cloud) * band(0.015, 0.18, y);
  vec3 cDark = mix(vec3(0.50, 0.58, 0.68), vec3(0.80, 0.76, 0.72), pow(s, 2.5));
  vec3 cLit = vec3(1.25, 1.17, 1.03);
  c = mix(c, mix(cDark, cLit, band(0.44, 0.70, cloud) * (0.55 + 0.45 * pow(s, 2.0))), vapor * 0.84);
  c += vec3(0.52, 0.38, 0.20) * pow(s, 26.0) + vec3(2.8, 2.3, 1.7) * band(0.9996, 0.99995, s);
  return c;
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

// Unit-sign tetrahedral SDF normal (Inigo Quilez, MIT)
vec3 calcTerrainNormal(vec3 p, float eps) {
  const vec2 k = vec2(1.0, -1.0);
  return normalize(
    k.xyy * mapTerrainFast(p + k.xyy * eps) +
    k.yyx * mapTerrainFast(p + k.yyx * eps) +
    k.yxy * mapTerrainFast(p + k.yxy * eps) +
    k.xxx * mapTerrainFast(p + k.xxx * eps)
  );
}

float calcShadow(vec3 p, vec3 sun) {
  float vis = 1.0;
  float t = 0.35;
  for (int i = 0; i < 44; i++) {
    vec3 a = p + sun * t;
    if (a.y > 140.0) break;
    float h = mapTerrainFast(a);
    vis = min(vis, sat(0.5 + 7.5 * h / max(t, 0.35)));
    if (vis < 0.006) break;
    t += clamp(h * 0.82, 0.28 + t * 0.06, 16.0);
    if (t > 240.0) break;
  }
  return vis;
}

vec2 raySphere(vec3 ro, vec3 rd, vec3 ctr, float rad) {
  vec3 oc = ro - ctr;
  float b = dot(oc, rd);
  float c = dot(oc, oc) - rad * rad;
  float d = b * b - c;
  if (d < 0.0) return vec2(1e9, -1e9);
  float s = sqrt(d);
  return vec2(-b - s, -b + s);
}

void main() {
  float phase = fract(uTime / 3.0);

  // Camera contract:
  // Hero: Unobstructed vantage in the open mossy downstream gorge looking up-valley into the full
  // curving plunge amphitheater — framing foreground mossy fallen boulders & foaming emerald stream,
  // turbulent impact pool, sunlit terrain-bounded mist, braided ballistic waterfall, notched columnar
  // caprock lip, deep undercut retreat grotto, rooted rim conifers, and misty alpine ridge horizon!
  vec3 EYE     = vec3(-6.2,  9.4, -12.5);
  vec3 LOOK    = vec3( 0.8, 14.2,  41.5);
  // Close: Clean 3/4 oblique close-up on the overhanging columnar caprock lip, ballistic water
  // separation, dark dripping undercut retreat face & recirculating spray vortex!
  vec3 CLOSE   = vec3(11.8, 16.2,  16.5);
  vec3 CLOOK   = vec3(-1.2, 13.6,  43.0);
  // Reverse: Elevated upper hanging-valley overlook looking cleanly down across the notched channel
  // lip, plunging waterfall curtain, emerald plunge pool, boulder threshold, and forested gorge!
  vec3 REVERSE = vec3( 5.8, 36.2,  59.5);
  vec3 RLOOK   = vec3(-1.0,  7.5,  14.0);

  vec3 eye = EYE, look = LOOK;
  bool wantClose = (uView == 1) || (uView == 0 && uCamMode == 1);
  if (wantClose) {
    eye = CLOSE;
    look = CLOOK;
  }
  if (uView == 2) {
    eye = REVERSE;
    look = RLOOK;
  }
  if (length(uEye - uTarget) > 0.001) {
    eye = uEye;
    look = uTarget;
  }

  vec3 fwd = normalize(look - eye);
  vec3 right = normalize(cross(abs(fwd.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), fwd));
  vec3 up = cross(fwd, right);
  eye += uSlide * right;

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  float fovScale = wantClose ? 0.54 : 0.62;
  vec3 rd = normalize(fwd + fovScale * (uv.x * right + uv.y * up));

  // Lighting modes: Hero warm afternoon cross-light raking across columnar caprock, moss & waterfall spray
  vec3 sunHero = normalize(vec3(-0.74, 0.54, -0.40));
  vec3 sun = sunHero;
  vec3 sunCol = vec3(2.35, 1.92, 1.38);
  vec3 skyAmb = vec3(0.32, 0.44, 0.60);

  if (uLightMode == 2 || (uLightMode == 0 && uLight == 2)) {
    sun = normalize(vec3(0.88, 0.22, -0.42));
    sunCol = vec3(2.50, 1.58, 0.94);
    skyAmb = vec3(0.28, 0.38, 0.54);
  } else if (uLightMode == 3) {
    sun = normalize(vec3(0.16, 0.32, 0.93));
    sunCol = vec3(2.50, 1.80, 1.16);
    skyAmb = vec3(0.30, 0.42, 0.58);
  } else if (uLightMode == 0 && uLight == 1) {
    sun = normalize(vec3(0.25, 0.94, 0.22));
    sunCol = vec3(1.90, 1.85, 1.68);
    skyAmb = vec3(0.34, 0.46, 0.62);
  }

  // Primary 3D Raymarch: Terrain SDF + Braided Ballistic Waterfall SDF + Water Surfaces
  const float FAR = 950.0;
  float t = 0.15, tPrev = 0.15;
  bool hit = false;
  int hitType = 0; // 0 = sky, 1 = rock/terrain, 2 = ballistic waterfall, 3 = lower pool/stream, 4 = upper hanging channel
  int maxSteps = uReference ? 420 : 280;
  float stepMul = uReference ? 0.48 : 0.72;

  float hitUndercut = 0.0, hitCap = 0.0, hitBoulder = 0.0;
  float wfFrac = 0.0, wfStreak = 0.5, wfCore = 0.5;

  for (int i = 0; i < 420; i++) {
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * rd;
    if (p.y > 190.0 && rd.y > 0.02) {
      t = FAR + 1.0;
      break;
    }

    float dRock = mapTerrainEx(p, hitUndercut, hitCap, hitBoulder);
    float dWF   = mapWaterfall(p, phase, wfFrac, wfStreak, wfCore);

    // Lower plunge pool & downstream outlet stream surface
    float dPool = 999.0;
    if (p.z < 47.0 && abs(p.x) < 22.0) {
      dPool = p.y - lowerWaterY(p.xz, phase);
    }
    // Upper hanging-valley river strictly bounded BEHIND curving lipZ(x) and inside the channel notch
    float dUpperW = 999.0;
    float upperAxis = 2.6 * sin(max(0.0, p.z - 44.0) * 0.045);
    if (p.z >= lipZ(p.x) + 0.25 && abs(p.x - upperAxis) < 5.0 && p.y > 20.5) {
      float uwY = LIP_Y + 0.26 + max(0.0, p.z - 44.5) * 0.042;
      dUpperW = p.y - uwY;
    }

    float dScene = min(min(dRock, dWF), min(dPool, dUpperW));
    float hitEps = max(0.022, t * (uReference ? 0.0006 : 0.0015));
    if (dScene <= hitEps) {
      hit = true;
      if (dWF <= dRock && dWF <= dPool && dWF <= dUpperW) hitType = 2;
      else if (dPool <= dRock && dPool <= dUpperW) hitType = 3;
      else if (dUpperW <= dRock) hitType = 4;
      else hitType = 1;
      break;
    }

    tPrev = t;
    float localMul = mix(0.50, stepMul, band(18.0, 75.0, t));
    float minStep = max(0.032, t * (uReference ? 0.0010 : 0.0024));
    t += clamp(dScene * localMul, minStep, 16.0);
  }
  // Grazing-silhouette safety catch: if ray ran out of steps right beside a cliff rib, snap to rock!
  if (!hit && t < FAR) {
    vec3 pEnd = eye + t * rd;
    float dEnd = mapTerrainEx(pEnd, hitUndercut, hitCap, hitBoulder);
    if (dEnd < 0.65) {
      hit = true;
      hitType = 1;
    }
  }

  // Binary bisection refinement
  if (hit) {
    float a = tPrev, b = t;
    for (int k = 0; k < 5; k++) {
      float mid = 0.5 * (a + b);
      vec3 pm = eye + mid * rd;
      float uT, cT, bT, ff, fs, fc;
      float dR = mapTerrainEx(pm, uT, cT, bT);
      float dW = mapWaterfall(pm, phase, ff, fs, fc);
      float dP = (pm.z < 47.0 && abs(pm.x) < 22.0) ? (pm.y - lowerWaterY(pm.xz, phase)) : 999.0;
      float uAx = 2.6 * sin(max(0.0, pm.z - 44.0) * 0.045);
      float dU = (pm.z >= lipZ(pm.x) + 0.25 && abs(pm.x - uAx) < 5.0 && pm.y > 20.5)
                 ? (pm.y - (LIP_Y + 0.26 + max(0.0, pm.z - 44.5) * 0.042)) : 999.0;
      if (min(min(dR, dW), min(dP, dU)) > 0.0) a = mid;
      else b = mid;
    }
    t = b;
    vec3 pf = eye + t * rd;
    float dR = mapTerrainEx(pf, hitUndercut, hitCap, hitBoulder);
    float dW = mapWaterfall(pf, phase, wfFrac, wfStreak, wfCore);
    float dP = (pf.z < 47.0 && abs(pf.x) < 22.0) ? (pf.y - lowerWaterY(pf.xz, phase)) : 999.0;
    float uAx = 2.6 * sin(max(0.0, pf.z - 44.0) * 0.045);
    float dU = (pf.z >= lipZ(pf.x) + 0.25 && abs(pf.x - uAx) < 5.0 && pf.y > 20.5)
               ? (pf.y - (LIP_Y + 0.26 + max(0.0, pf.z - 44.5) * 0.042)) : 999.0;
    if (dW <= dR + 0.02 && dW <= dP + 0.02 && dW <= dU + 0.02) hitType = 2;
    else if (dP <= dR + 0.02 && dP <= dU + 0.02) hitType = 3;
    else if (dU <= dR + 0.02) hitType = 4;
    else hitType = 1;
  }

  // Deterministic rooted boreal conifers & mossy shrubs along upper hanging-valley rim & lower gorge banks
  VegHit vh;
  traceVegetation(eye, rd, hit ? t : FAR, vh);
  bool hitVeg = (vh.species >= 0.0 && vh.t < (hit ? t : FAR));
  float tSolid = hitVeg ? vh.t : (hit ? t : FAR);

  vec3 color = sky(rd, sun, phase);

  if (hitVeg) {
    vec3 p = eye + vh.t * rd;
    float vis = calcShadow(p + vec3(0.0, 0.35, 0.0), sun);
    float nd = sat(dot(vh.N, sun));
    float backLit = pow(sat(dot(rd, sun)), 3.0) * 0.45 * vis;
    color = vh.albedo * (skyAmb * (0.58 + 0.42 * vh.N.y) + sunCol * (nd * vis + backLit));

    if (uDebug == 1) {
      color = vec3(0.18, 0.72, 0.34) * (0.5 + 0.5 * nd);
    } else if (uDebug == 2) {
      color = vec3(0.12, 0.94, 0.36) * (0.55 + 0.45 * vh.age);
    }
  } else if (hit) {
    vec3 p = eye + t * rd;
    float footprint = max(0.001, t / uResolution.y);

    if (hitType == 1) {
      // --- 3D Rock: Resistant Caprock, Overhanging Undercut Retreat Face & Fallen Boulders ---
      float eps = max(0.045, footprint * 0.85);
      vec3 N = calcTerrainNormal(p, eps);
      vec3 albedo = rockMaterial(p, N, hitUndercut, hitCap, hitBoulder, footprint);

      float fade = 1.0 - band(0.04, 0.45, footprint);
      if (fade > 0.01) {
        vec2 b = p.xz * 0.78 + vec2(p.y * 0.58, 0.0);
        vec3 bump = vec3(vnoise(b + vec2(0.15, 0.0)) - vnoise(b - vec2(0.15, 0.0)),
                         0.0,
                         vnoise(b + vec2(0.0, 0.15)) - vnoise(b - vec2(0.0, 0.15)));
        N = normalize(N + fade * 0.30 * bump);
      }

      float vis = calcShadow(p + N * 0.25, sun);
      float nd = max(dot(N, sun), 0.0);
      // Cool luminous emerald-cyan bounce light from the sunlit plunge pool illuminating the undercut grotto!
      float poolGlow = (1.0 - band(10.0, 38.0, length(p.xz - vec2(0.0, 34.0)))) *
                       (1.0 - band(4.0, 22.5, p.y)) * (0.52 + 0.48 * sat(-N.y + 0.4));
      vec3 bounceCol = vec3(0.14, 0.32, 0.35) * poolGlow * 0.92 + vec3(0.06, 0.08, 0.10);
      float ao = sat(0.46 + 0.54 * N.y) * (1.0 - 0.26 * hitUndercut);
      vec3 illum = skyAmb * ao + bounceCol + sunCol * nd * vis;
      color = albedo * illum;

      float wetZone = sat(hitUndercut + (1.0 - band(0.0, 2.0, p.y)) + (1.0 - band(14.0, 28.0, length(p.xz - vec2(0.0, 36.0)))) * 0.65);
      vec3 hv = normalize(sun - rd);
      color += sunCol * pow(max(dot(N, hv), 0.0), 54.0) * (0.04 + 0.46 * wetZone) * vis;

      if (uDebug == 1) {
        float shade = 0.44 + 0.56 * max(dot(N, sun), 0.0);
        vec3 baseD = vec3(0.36, 0.42, 0.48);
        baseD = mix(baseD, vec3(0.95, 0.68, 0.12), hitCap);
        float isLip = hitCap * (1.0 - band(5.5, 9.5, abs(p.x))) * (1.0 - band(1.5, 5.5, abs(p.z - lipZ(p.x))));
        baseD = mix(baseD, vec3(1.0, 0.96, 0.42), isLip);
        baseD = mix(baseD, vec3(0.72, 0.14, 0.88), sat(hitUndercut * 1.15));
        baseD = mix(baseD, vec3(0.88, 0.38, 0.16), hitBoulder);
        color = baseD * shade;
      } else if (uDebug == 2) {
        float elevLine = 1.0 - band(0.0, 0.14, abs(fract(p.y / 2.5) - 0.5) * 2.5);
        vec3 normCol = N * 0.5 + 0.5;
        color = mix(normCol * 0.80, vec3(0.05, 0.05, 0.06), elevLine * 0.65);
        float overhang = band(0.02, -0.25, N.y);
        color = mix(color, vec3(1.0, 0.18, 0.72), overhang * 0.75);
      }
    } else if (hitType == 2) {
      // --- Braided Ballistic Free-Falling Waterfall Curtain ---
      float e = 0.16;
      float f1, s1, c1;
      vec3 wfN = normalize(vec3(
        mapWaterfall(p + vec3(e, 0, 0), phase, f1, s1, c1) - mapWaterfall(p - vec3(e, 0, 0), phase, f1, s1, c1),
        mapWaterfall(p + vec3(0, e, 0), phase, f1, s1, c1) - mapWaterfall(p - vec3(0, e, 0), phase, f1, s1, c1),
        mapWaterfall(p + vec3(0, 0, e), phase, f1, s1, c1) - mapWaterfall(p - vec3(0, 0, e), phase, f1, s1, c1)
      ));
      float vis = calcShadow(p + vec3(0.0, 0.3, -0.3), sun);
      // High-contrast translucent emerald-glass core near the lip breaking into sculpted aerated white plumes!
      float aeration = sat(0.18 + 0.55 * wfFrac + 0.68 * (wfStreak - 0.36) + 0.25 * wfCore);
      vec3 glassWater = vec3(0.16, 0.38, 0.44);
      vec3 foamWhite  = vec3(0.95, 0.97, 0.99);
      vec3 wfAlbedo = mix(glassWater, foamWhite, aeration);
      // Sculpted shadow troughs between braided water lobes
      float lobeShade = 0.62 + 0.38 * wfCore;
      float nd = sat(dot(wfN, sun) * 0.72 + 0.28);
      float rimBack = pow(sat(dot(rd, sun)), 3.5) * 0.68 * vis;
      vec3 wfLit = wfAlbedo * lobeShade * (skyAmb * 1.10 + sunCol * (0.34 + 0.66 * nd) * (0.42 + 0.58 * vis) + sunCol * rimBack);
      vec3 hv = normalize(sun - rd);
      wfLit += sunCol * pow(max(dot(wfN, hv), 0.0), 95.0) * 0.62 * vis;
      color = wfLit;

      if (uDebug == 1) {
        float vBand = 0.55 + 0.45 * cos(p.y * 1.4 + TAU * phase * 2.0);
        color = mix(vec3(0.06, 0.78, 0.96), vec3(0.95, 1.0, 1.0), vBand * 0.55);
      } else if (uDebug == 2) {
        color = vec3(0.10, 0.88, 1.0) * (0.65 + 0.35 * wfFrac);
      }
    } else {
      // --- Lower Impact Plunge Pool / Outlet Stream (hitType==3) OR Upper Hanging Channel (hitType==4) ---
      float p0 = fract(phase);
      float p1 = fract(phase + 0.5);
      float wb = 1.0 - abs(2.0 * p0 - 1.0);
      float vis = calcShadow(p + vec3(0.0, 0.25, 0.0), sun);

      vec3 wn;
      float foam = 0.0;
      float depth = 2.4;

      if (hitType == 3) {
        vec2 relB = p.xz - vec2(0.0, 36.2);
        float boilR = length(relB);
        vec2 outDir = (boilR > 0.1) ? (relB / boilR) : vec2(0.0, -1.0);
        vec2 flowDir = mix(vec2(0.0, -1.0), outDir, band(4.0, 16.0, p.z));
        vec2 u0 = p.xz * 0.48 - flowDir * p0 * 4.6;
        vec2 u1 = p.xz * 0.48 - flowDir * p1 * 4.6 + vec2(5.1, 3.7);
        float r0 = fbm3(u0) - 0.5;
        float r1 = fbm3(u1) - 0.5;
        float rx0 = fbm3(u0 + vec2(0.18, 0.0)) - 0.5;
        float rx1 = fbm3(u1 + vec2(0.18, 0.0)) - 0.5;
        float rz0 = fbm3(u0 + vec2(0.0, 0.18)) - 0.5;
        float rz1 = fbm3(u1 + vec2(0.0, 0.18)) - 0.5;
        float ringWave = 0.09 * cos(boilR * 2.2 - TAU * phase * 2.0) * exp(-boilR * 0.085);
        wn = normalize(vec3(mix(rx1 - r1, rx0 - r0, wb) * 1.45 + outDir.x * ringWave,
                            1.0,
                            mix(rz1 - r1, rz0 - r0, wb) * 1.45 + outDir.y * ringWave));

        float boilFoam = exp(-sq(boilR / 6.8));
        float radialStreaks = band(0.46, 0.78, mix(fbm3(u1 * 1.25), fbm3(u0 * 1.25), wb)) *
                              (exp(-sq(boilR / 15.5)) * 0.88 + exp(-sq((p.z - 7.5) / 5.8)) * 0.68);
        foam = sat(boilFoam * 0.98 + radialStreaks);
        depth = max(0.2, 4.6 * exp(-sq(boilR / 14.0)) + 0.85);
      } else {
        vec2 u0 = vec2(p.x * 0.65, p.z * 0.45 + p0 * 5.2);
        vec2 u1 = vec2(p.x * 0.65 + 3.1, p.z * 0.45 + p1 * 5.2);
        float r0 = fbm3(u0) - 0.5;
        float r1 = fbm3(u1) - 0.5;
        wn = normalize(vec3((r0 - r1) * 0.45, 1.0, 0.12 * cos(p.z * 1.4 + TAU * phase * 2.0)));
        foam = band(48.5, 44.5, p.z) * 0.65;
        depth = 1.4;
      }

      vec3 refl = reflect(rd, wn);
      vec3 reflected = sky(refl, sun, phase);
      float rt = 0.8;
      for (int ri = 0; ri < 28; ri++) {
        vec3 rp = p + refl * rt;
        if (rp.y > 46.0) break;
        float uT, cT, bT;
        float dr = mapTerrainEx(rp, uT, cT, bT);
        if (dr < 0.22) {
          vec3 rn = calcTerrainNormal(rp, 0.45);
          reflected = rockMaterial(rp, rn, uT, cT, bT, footprint * 2.5) *
                      (skyAmb * (0.48 + 0.52 * rn.y) + sunCol * max(0.0, dot(rn, sun)) * 0.85);
          break;
        }
        rt += clamp(dr * 0.9, 0.55, 8.0);
        if (rt > 80.0) break;
      }

      float fres = 0.04 + 0.88 * pow(1.0 - sat(dot(-rd, wn)), 5.0);
      vec3 poolTint = vec3(0.028, 0.165, 0.175);
      vec3 waterBody = poolTint * (skyAmb * 1.35 + sunCol * (0.38 + 0.62 * vis));
      float spec = pow(max(dot(refl, sun), 0.0), 260.0) * vis * 1.65;
      color = mix(waterBody, reflected * (0.65 + 0.35 * vis), fres) + sunCol * spec;
      vec3 foamCol = vec3(0.92, 0.95, 0.98) * (skyAmb * 0.95 + sunCol * (0.38 + 0.62 * vis));
      color = mix(color, foamCol, sat(foam * 0.86));

      if (uDebug == 1) {
        float boilR = length(p.xz - vec2(0.0, 36.2));
        float wave = 0.55 + 0.45 * cos(boilR * 1.6 - TAU * phase * 2.0);
        color = mix(vec3(0.06, 0.48, 0.72), vec3(0.96, 1.0, 1.0), sat(exp(-sq(boilR / 7.5)) + wave * 0.35));
      } else if (uDebug == 2) {
        color = vec3(0.08, 0.42, 0.85) * (0.55 + 0.45 * sat(depth / 4.0));
      }
    }
  } else if (uDebug == 2) {
    color = vec3(0.14, 0.16, 0.20);
  }

  // --- Volumetric Beer-Lambert Recirculating Spray Plume Strictly Bounded by Terrain & tSolid ---
  vec2 spBounds = raySphere(eye, rd, vec3(0.0, 6.5, 36.5), 24.5);
  float tNear = max(0.25, spBounds.x);
  float tFar  = min(tSolid, spBounds.y);
  if (tFar > tNear) {
    int vSteps = uReference ? 48 : 32;
    float dt = (tFar - tNear) / float(vSteps);
    float jOff = (hash(gl_FragCoord.xy) - 0.5) * 0.24 * dt;
    float trans = 1.0;
    vec3 mistAccum = vec3(0.0);
    float diagRecirc = 0.0;
    float diagOpt = 0.0;

    // Henyey-Greenstein forward scattering phase function (g = 0.56 for water mist droplets)
    float cosTheta = dot(rd, sun);
    float g = 0.56;
    float hg = (1.0 - g * g) / (4.0 * PI * pow(max(1.0 + g * g - 2.0 * g * cosTheta, 0.05), 1.5));
    float phaseScatter = 0.48 + 1.45 * sat(hg);

    float tv = tNear + 0.5 * dt + jOff;
    for (int s = 0; s < 48; s++) {
      if (s >= vSteps || tv >= tFar || trans < 0.02) break;
      vec3 vp = eye + tv * rd;
      float vUp;
      float dens = sampleSprayDensity(vp, phase, vUp);
      if (dens > 0.001) {
        float sunVis = sat(0.35 + 0.65 * band(-0.5, 4.0, mapTerrainFast(vp + sun * 5.5)));
        float dummyUp;
        float sunDens = sampleSprayDensity(vp + sun * 3.8, phase, dummyUp);
        float beerSun = exp(-sunDens * 5.5) * sunVis;

        vec3 mistCol = skyAmb * 1.12 + sunCol * beerSun * phaseScatter * 0.72;
        if (uLightMode == 1) dens *= 0.55;
        float stepExt = exp(-dens * dt);
        mistAccum += trans * (1.0 - stepExt) * mistCol;
        diagRecirc += trans * (1.0 - stepExt) * vUp;
        diagOpt += trans * (1.0 - stepExt);
        trans *= stepExt;
      }
      tv += dt;
    }

    if (uDebug == 0) {
      color = color * trans + mistAccum;
    } else if (uDebug == 1) {
      vec3 vCol = mix(vec3(0.10, 0.85, 0.95), vec3(0.18, 0.98, 0.42), sat(diagRecirc / max(diagOpt, 0.01)));
      color = mix(color, vCol, sat(diagOpt * 1.35));
    } else if (uDebug == 2) {
      color = mix(color, vec3(1.0, 0.92, 0.35), sat(diagOpt * 1.45));
    }
  }

  // Valley atmospheric depth
  if (uDebug == 0 && (hit || hitVeg)) {
    float haze = 1.0 - exp(-tSolid / 720.0);
    vec3 fogCol = mix(sky(vec3(rd.x, 0.05, rd.z), sun, phase) * 0.92, vec3(0.68, 0.78, 0.84), 0.25);
    color = mix(color, fogCol, haze);
  }

  if (uDebug == 0) {
    color = aces(color * 1.04);
  }

  // Strict neutral grayscale (R == G == B) for uLightMode == 1
  if (uLightMode == 1) {
    float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = vec3(lum);
  }

  vec3 outCol = pow(max(color, 0.0), vec3(1.0 / 2.2));
  if (uLightMode == 1) {
    outCol = vec3(outCol.r);
  }
  fragColor = vec4(outCol, 1.0);
}
