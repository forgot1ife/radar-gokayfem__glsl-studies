#version 300 es
// Credits:
// Hash without Sine adapted from David Hoskins (MIT, https://www.shadertoy.com/view/4djSRW).
// Polynomial smin/smax and tetrahedral SDF normals adapted from Inigo Quilez (MIT, https://iquilezles.org/).
// ACES fitted RRT/ODT transform by Stephen Hill, Baking Lab (MIT, https://github.com/TheRealMJP/BakingLab).
// Conjugate solution-widened limestone joint network, 3D grike slot SDF, rillenkarren fluting,
// stratified karst escarpment geometry, and joint-connectivity diagnostics are original derivations.
precision highp float;
precision highp int;

// Limestone pavement: solution-widened conjugate joint networks separating pale tabular clints,
// deep real 3D grikes with stratified vertical walls, fluted exposed rillenkarren ridges,
// stepped Malham-Cove / Burren limestone scars, and upland karst valley horizon.
// World coordinates in metres; +Y up. See terrain/README.md.
uniform vec2 uResolution;
uniform float uTime;      // elapsed seconds (3.0s seamless atmospheric loop; hero sampled at t = 1.2)
uniform float uOpen;      // 0.0 = dry weathered pale limestone; > 0.5 = rain-slicked limestone & wet grikes
uniform int uLightMode;   // 0 = Hero, 1 = Neutral Grayscale (R==G==B), 2 = Grazing, 3 = Backlit
uniform int uCamMode;     // 0 = Hero framing, 1 = Macro close-up looking into deep grikes & fluted clints
uniform int uView;        // 0 = Hero, 1 = Close, 2 = Reverse view back across jointed pavement plateau
uniform int uLight;       // 0 = Default sun, 1 = High clear sun, 2 = Low raking alternate sun
uniform int uDebug;       // 0 = Beauty, 1 = Joint connectivity hierarchy + stratification bands, 2 = Karst landform/representation map
uniform float uSlide;     // lateral camera translation in metres
uniform bool uReference;  // finer primary traversal & near-field fluting/grike precision
uniform vec3 uEye, uTarget;
out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

const float FAR  = 560.0;
const float HAZE = 400.0;

// Curated survey cameras (world metres, +Y up)
const vec3 EYE     = vec3( -4.2,  3.75, -15.5);
const vec3 LOOK    = vec3(  2.8,  2.9,   28.0);
const vec3 CLOSE   = vec3( -1.8,  2.30,  -5.6);
const vec3 CLOOK   = vec3(  1.1,  0.60,   4.8);
const vec2 REV_XZ  = vec2( 16.5, 33.5);
const vec3 RLOOK   = vec3( -4.0,  1.8,  -12.0);

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }

// Polynomial smooth min/max (Inigo Quilez, MIT)
float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - 0.25 * h * h * k;
}

float smax(float a, float b, float k) {
  return -smin(-a, -b, k);
}

// Hash without Sine (David Hoskins, MIT)
float hash12(vec2 p) {
  vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  a += dot(a, a.yzx + 33.33);
  return fract((a.x + a.y) * a.z);
}

float hash11(float p) {
  p = fract(p * 0.1031);
  p *= p + 33.33;
  p *= p + p;
  return fract(p);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash12(i);
  float b = hash12(i + vec2(1.0, 0.0));
  float c = hash12(i + vec2(0.0, 1.0));
  float d = hash12(i + vec2(1.0, 1.0));
  return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}

const mat2 R2 = mat2(0.8, 0.6, -0.6, 0.8);

float fbm3(vec2 p) {
  float s = 0.56 * vnoise(p);
  p = R2 * p * 2.04 + vec2(13.1, -8.4);
  s += 0.28 * vnoise(p);
  p = R2 * p * 2.07 + vec2(-5.7, 12.2);
  s += 0.16 * vnoise(p);
  return s;
}

float fbm4(vec2 p) {
  float s = 0.52 * vnoise(p);
  p = R2 * p * 2.03 + vec2(17.1, -8.3);
  s += 0.26 * vnoise(p);
  p = R2 * p * 2.06 + vec2(-6.4, 14.9);
  s += 0.14 * vnoise(p);
  p = R2 * p * 2.04 + vec2(9.2, -12.7);
  s += 0.08 * vnoise(p);
  return s;
}

float ridge(vec2 p) {
  float s = 2.0 * fbm3(p) - 1.0;
  return 1.0 - sqrt(s * s + 0.004);
}

// ============================================================================
// Conjugate Solution-Widened Joint Network (World Metres)
// ============================================================================
const vec2 DIR_A = vec2( 0.9063, -0.4226);
const vec2 DIR_B = vec2( 0.2924,  0.9563);
const float PITCH_A = 2.65;
const float PITCH_B = 2.25;

struct JointData {
  float dNet;
  float dMaster;
  float dCross;
  float dSpur;
  float junction;
  float depth;
  vec2  clintId;
  float fluteCoord;
};

JointData evalJointNetwork(vec2 xz) {
  JointData jd;
  vec2 warp = vec2(
    0.62 * sin(xz.y * 0.056 + 0.3) + 0.28 * cos(xz.x * 0.088 - 0.8),
    0.56 * cos(xz.x * 0.052 - 0.5) + 0.26 * sin(xz.y * 0.082 + 1.1)
  );
  vec2 q = xz + warp;

  // Set A: Persistent master joints
  float uA = dot(q, DIR_A) / PITCH_A;
  float cellA = floor(uA);
  float fracA = uA - cellA;
  float offA0 = 0.16 * (hash11(cellA * 17.3 + 2.1) - 0.5);
  float offA1 = 0.16 * (hash11((cellA + 1.0) * 17.3 + 2.1) - 0.5);
  float dA0 = abs(fracA - offA0) * PITCH_A;
  float dA1 = abs((1.0 - fracA) + offA1) * PITCH_A;
  float dA = min(dA0, dA1);
  float nearMasterId = (dA0 < dA1) ? cellA : (cellA + 1.0);
  float solWaveA = 0.042 * sin(dot(q, DIR_B) * 1.45 + nearMasterId * 3.7)
                 + 0.022 * (vnoise(xz * 1.35 + nearMasterId) - 0.5);
  dA = max(0.0, dA + solWaveA);

  // Set B: Staggered cross-joints T-junctioning against master joints
  float staggerB = hash11(cellA * 31.7 + 9.4) * 0.80;
  float uB = dot(q, DIR_B) / PITCH_B + staggerB;
  float cellB = floor(uB);
  float fracB = uB - cellB;
  float offB0 = 0.16 * (hash12(vec2(cellA, cellB)) - 0.5);
  float offB1 = 0.16 * (hash12(vec2(cellA, cellB + 1.0)) - 0.5);
  float dB0 = abs(fracB - offB0) * PITCH_B;
  float dB1 = abs((1.0 - fracB) + offB1) * PITCH_B;
  float dB = min(dB0, dB1);
  float nearCrossId = (dB0 < dB1) ? cellB : (cellB + 1.0);
  float solWaveB = 0.036 * sin(dot(q, DIR_A) * 1.65 + nearCrossId * 5.1);
  dB = max(0.0, dB + solWaveB);

  float crossSeed = hash12(vec2(cellA * 1.3 + 4.1, nearCrossId * 2.7 - 1.9));
  float crossActive = band(0.18, 0.36, crossSeed);

  // Set C: Tertiary oblique split fractures
  float spurSeed = hash12(vec2(cellA + 19.2, cellB - 7.3));
  float dC = 9.0;
  if (spurSeed > 0.62) {
    vec2 localC = vec2(fracA - 0.5, fracB - 0.5);
    float angC = (spurSeed - 0.80) * 1.5;
    float dLine = abs(localC.x * cos(angC) + localC.y * sin(angC)) * 2.25;
    dC = dLine + 0.035 * sin(xz.x * 2.2 - xz.y * 1.8);
  }

  float karstFlow = 0.78 + 0.50 * fbm3(xz * 0.072 + vec2(3.1, -2.4));
  float wA = (0.15 + 0.095 * hash11(nearMasterId * 11.3 + 6.7)) * karstFlow;
  float wB = (0.09 + 0.072 * crossSeed) * crossActive * karstFlow;
  float wC = 0.052 * band(0.62, 0.76, spurSeed);

  float jNode = (1.0 - band(0.08, 0.56, max(dA, dB))) * crossActive;

  float slotA = dA - wA;
  float slotB = (crossActive > 0.05) ? (dB - wB) : 8.0;
  float slotC = (spurSeed > 0.62) ? (dC - wC) : 8.0;

  float dSlot = smin(slotA, slotB, 0.22);
  dSlot = smin(dSlot, slotC, 0.13);

  float depthA = (1.48 + 0.68 * hash11(nearMasterId * 5.7 + 1.2)) * (0.85 + 0.25 * karstFlow);
  float depthB = (1.05 + 0.60 * crossSeed) * crossActive;
  float depthC = 0.66 * band(0.62, 0.76, spurSeed);

  float winDepth = depthA;
  if (slotB < slotA - 0.02) winDepth = mix(depthA, depthB, band(0.0, 0.25, slotA - slotB));
  if (slotC < min(slotA, slotB) - 0.02) winDepth = depthC;
  winDepth += 0.36 * jNode;

  jd.dNet = dSlot;
  jd.dMaster = dA;
  jd.dCross = dB + (1.0 - crossActive) * 5.0;
  jd.dSpur = dC;
  jd.junction = jNode;
  jd.depth = winDepth;
  jd.clintId = vec2(cellA, cellB);
  jd.fluteCoord = dot(q, DIR_A) * 0.72 + dot(q, DIR_B) * 0.28;
  return jd;
}

// ============================================================================
// Asymmetric Malham Cove / Burren Stratified Karst Escarpment & Valley
// ============================================================================
float strataHeight(vec3 p) {
  float gentleDip = 0.028 * p.x + 0.018 * p.z;
  float warp = 0.42 * sin(p.x * 0.024 + 0.5) * cos(p.z * 0.022 - 0.4);
  return p.y - gentleDip + warp;
}

float macroPavementH(vec2 xz, out float pavementMask, out float scarMask, out float moorMask) {
  float baseSlope = 0.028 * xz.x + 0.022 * xz.y + 0.36 * fbm3(xz * 0.026 + vec2(1.4, -2.1));

  // Asymmetric curved limestone escarpment on right/far-center opening to a glaciated upland karst valley on left!
  float valleyNotch = exp(-sq((xz.x + 26.0) / 26.0)) * 30.0;
  float headlandCurve = 12.0 * sin(xz.x * 0.036 - 0.4) + 7.5 * (fbm3(xz * 0.022 + vec2(2.3, -1.7)) - 0.5);
  float gullyCut = 5.8 * (ridge(xz * 0.055 + vec2(1.4, 3.2)) - 0.5);
  float scarDist = (xz.y - 30.0) + 0.46 * (xz.x - 4.0) - valleyNotch + headlandCurve + gullyCut;

  // Rugged irregular stepped Carboniferous limestone scar tiers
  float tier1 = band( 0.0,  5.0, scarDist) * (4.4 + 1.5 * fbm3(xz * 0.045));
  float tier2 = band(16.0, 23.0, scarDist) * (5.8 + 2.2 * fbm3(xz * 0.038 + 4.1));
  float tier3 = band(38.0, 47.0, scarDist) * (7.0 + 2.6 * fbm3(xz * 0.032 - 2.7));

  // Secondary lower limestone step on foreground-right
  float fgStepDist = (xz.x - 9.2) + 0.24 * xz.y + 3.2 * sin(xz.y * 0.085 + 0.4) + 2.0 * (fbm3(xz * 0.08) - 0.5);
  float fgStep = band(0.0, 2.0, fgStepDist) * 1.25 * (1.0 - band(16.0, 30.0, scarDist));

  // Smooth rolling Pennine / Burren karst moorland hills on horizon (zero artificial step-stripes!)
  float r = length(xz);
  float farMask = band(74.0, 155.0, r);
  float farNoise = fbm4(xz * 0.0062 + vec2(4.6, -2.8));
  float farRidge = ridge(xz * 0.011 - vec2(3.1, 1.9));
  float valleyDip = 0.42 + 0.58 * (1.0 - exp(-sq((xz.x + 26.0) / 58.0)));
  float hillProfile = (12.0 + 36.0 * farNoise + 11.0 * farRidge) * valleyDip;
  // Just TWO natural broad limestone bench breaks on the distant fellside
  hillProfile += 4.2 * band(24.0, 27.5, hillProfile) + 4.8 * band(40.0, 44.0, hillProfile);
  float farHills = farMask * hillProfile;

  float riser1 = band(-0.4, 2.2, scarDist) * (1.0 - band(3.0, 5.8, scarDist));
  float riser2 = band(15.5, 19.0, scarDist) * (1.0 - band(20.0, 24.0, scarDist));
  float riser3 = band(37.5, 42.0, scarDist) * (1.0 - band(43.0, 48.0, scarDist));
  scarMask = sat(riser1 + riser2 + riser3);

  float distFade = 1.0 - band(68.0, 96.0, r);
  pavementMask = sat(distFade * (1.0 - scarMask * 0.90));
  moorMask = sat(band(44.0, 88.0, r) * (1.0 - scarMask * 0.85));

  return baseSlope + tier1 + tier2 + tier3 + fgStep + farHills;
}

// ============================================================================
// Exact 3D Limestone Pavement SDF
// Consistent geometry across primary, normal, AO, and shadow passes!
// ============================================================================
struct KarstInfo {
  float matType;
  float dMaster;
  float dCross;
  float dSpur;
  float junction;
  float fluteCrest;
  float strataZ;
  float grikeDepth;
  float scarMask;
  float moorMask;
  vec2  clintId;
};

float mapScene(vec3 p, bool needMeta, out KarstInfo info) {
  info.matType = 3.0;
  info.dMaster = 9.0;
  info.dCross = 9.0;
  info.dSpur = 9.0;
  info.junction = 0.0;
  info.fluteCrest = 0.5;
  info.strataZ = strataHeight(p);
  info.grikeDepth = 0.0;
  info.scarMask = 0.0;
  info.moorMask = 0.0;
  info.clintId = vec2(0.0);

  float paveMask = 0.0;
  float scarMask = 0.0;
  float moorMask = 0.0;
  float baseH = macroPavementH(p.xz, paveMask, scarMask, moorMask);

  float sz = info.strataZ;
  float bedStep = 0.24 * sin(sz * 3.6) + 0.11 * sin(sz * 8.0 + 1.1);
  float scarJoint = -0.28 * (1.0 - band(0.0, 0.18, abs(fract(dot(p.xz, DIR_A) * 0.16) - 0.5)));
  float dFar = (p.y - (baseH + scarMask * (bedStep + scarJoint))) * 0.68;

  if (needMeta) {
    info.scarMask = scarMask;
    info.moorMask = moorMask;
  }

  if (paveMask < 0.02) {
    return dFar;
  }

  JointData jd = evalJointNetwork(p.xz);

  float clintStep = (hash12(jd.clintId + vec2(4.7, 13.1)) - 0.5) * 0.13;
  float rimRoll = 0.075 * band(0.0, 0.38, max(jd.dNet, 0.0));

  // Smooth distance-weighted Rillenkarren dissolution flutes (evaluated consistently in all passes!)
  float fluteFade = 1.0 - band(32.0, 56.0, length(p.xz));
  float fluteCarve = 0.0;
  float fluteCrest = 0.55;
  if (fluteFade > 0.01) {
    float drainCoord = jd.fluteCoord + 0.14 * sin(p.x * 1.2 - p.z * 0.9);
    float f1 = abs(sin(drainCoord * 17.5 + 0.70 * fbm3(p.xz * 0.95)));
    float f2 = abs(sin(drainCoord * 36.0 - 0.95 * vnoise(p.xz * 2.6)));
    float ridge1 = pow(max(f1, 1e-5), 0.52);
    float ridge2 = pow(max(f2, 1e-5), 0.62);
    float edgeZone = 0.35 + 0.85 * (1.0 - band(0.04, 0.62, max(jd.dNet, 0.0)));
    float patchMod = 0.55 + 0.45 * fbm3(p.xz * 0.55 + vec2(2.1, -3.7));
    fluteCarve = (0.040 * (1.0 - ridge1) + 0.015 * (1.0 - ridge2)) * edgeZone * patchMod * fluteFade;
    fluteCrest = sat(mix(0.55, ridge1 * 0.72 + ridge2 * 0.28, sat(edgeZone * 0.85 * fluteFade)));
  }

  float clintTop = baseH + clintStep + rimRoll - fluteCarve;
  float depthBelowRim = max(0.0, clintTop - p.y);

  // True 3D grike slot with funnel-dissolved upper lip & subtle stratified bedding ledges
  float funnelFlare = 0.095 * exp(-depthBelowRim * 4.2);
  float depthTaper  = -0.045 * min(depthBelowRim, 2.2);
  float wallStrata  = 0.024 * sin(sz * 6.8) + 0.012 * sin(sz * 14.0 + 0.7);
  float dSlot3D = -(jd.dNet - funnelFlare - depthTaper - wallStrata);

  float rimBevel = 0.068;
  float dTop = p.y - clintTop;
  float dClint = smax(dTop, dSlot3D, rimBevel);

  float floorRough = 0.07 * fbm3(p.xz * 2.6) + 0.035 * sin(p.x * 4.8 + p.z * 4.2);
  float grikeFloorH = baseH - jd.depth * paveMask + floorRough;
  float dGrikeFloor = p.y - grikeFloorH;

  float dPavement = min(dClint, dGrikeFloor);
  float dFinal = mix(dFar, dPavement, paveMask);

  if (needMeta) {
    info.dMaster = jd.dMaster;
    info.dCross = jd.dCross;
    info.dSpur = jd.dSpur;
    info.junction = jd.junction;
    info.fluteCrest = fluteCrest;
    info.grikeDepth = depthBelowRim;
    info.clintId = jd.clintId;

    if (paveMask < 0.25) {
      info.matType = 3.0;
    } else if (dGrikeFloor <= dClint + 0.025 && depthBelowRim > 0.25) {
      info.matType = 2.0;
    } else if (dSlot3D > dTop - 0.06 && depthBelowRim > 0.14) {
      info.matType = 1.0;
    } else {
      info.matType = 0.0;
    }
  }
  return dFinal;
}

float mapDist(vec3 p) {
  KarstInfo dummy;
  return mapScene(p, false, dummy);
}

// Unit-sign tetrahedral SDF normal (Inigo Quilez, MIT; prompt.md H.2)
vec3 calcNormal(vec3 p, float eps) {
  const vec2 k = vec2(1.0, -1.0);
  return normalize(
    k.xyy * mapDist(p + k.xyy * eps) +
    k.yyx * mapDist(p + k.yyx * eps) +
    k.yxy * mapDist(p + k.yxy * eps) +
    k.xxx * mapDist(p + k.xxx * eps)
  );
}

// ============================================================================
// Seamless 3.0s Crisp Yorkshire Dales / Burren Atlantic Sky
// ============================================================================
vec3 skyColor(vec3 v, vec3 sun, float phase, bool neutral) {
  float y = max(0.002, v.y);
  float s = max(dot(v, sun), 0.0);

  vec3 zenith  = vec3(0.065, 0.205, 0.50);
  vec3 horizon = mix(vec3(0.58, 0.70, 0.80), vec3(0.92, 0.80, 0.64), pow(max(s, 1e-6), 2.8));
  vec3 col = mix(horizon, zenith, pow(max(sat(y), 1e-6), 0.46));
  col += vec3(0.36, 0.25, 0.13) * pow(max(s, 1e-6), 6.5) * (1.0 - 0.55 * sat(y));

  float ang = TAU * phase;
  vec2 drift = vec2(cos(ang) * 0.45, sin(ang) * 0.36);
  vec2 q = v.xz / (y + 0.062);
  q = R2 * q * vec2(0.72, 1.32) + vec2(11.0, 5.0) + drift;
  float c0 = fbm4(q * 0.72);
  float c1 = fbm3(q * 2.25 - drift * 1.3);
  float cloud = 0.66 * c0 + 0.34 * c1;
  float vapor = band(0.42, 0.70, cloud) * band(0.012, 0.16, y);

  vec3 cDark = mix(vec3(0.36, 0.44, 0.54), vec3(0.58, 0.59, 0.62), pow(max(s, 1e-6), 2.5));
  vec3 cLit  = vec3(1.12, 1.06, 0.96);
  float litMask = band(0.44, 0.68, cloud) * (0.48 + 0.52 * pow(max(s, 1e-6), 2.0));
  col = mix(col, mix(cDark, cLit, litMask), vapor * 0.84);

  float sunGain = neutral ? 0.18 : 1.0;
  col += sunGain * (vec3(0.42, 0.30, 0.15) * pow(max(s, 1e-6), 24.0)
                  + vec3(1.22, 1.06, 0.82) * band(0.9993, 0.99992, s));
  return col;
}

float cloudDapple(vec2 xz, float phase) {
  float ang = TAU * phase;
  vec2 p = xz * 0.020 + vec2(cos(ang) * 0.58, sin(ang) * 0.40);
  float c = fbm3(p) * 0.65 + 0.35 * sin(xz.x * 0.036 + cos(ang) * 1.25 + xz.y * 0.022);
  return 0.76 + 0.32 * band(0.28, 0.78, c);
}

vec3 strataPalette(float sz) {
  float bandIdx = floor(sz * 1.45);
  float h = hash11(bandIdx * 17.3 + 5.1);
  vec3 a = vec3(0.46, 0.48, 0.52);
  vec3 b = vec3(0.30, 0.28, 0.26);
  vec3 c = vec3(1.0, 1.0, 1.0);
  vec3 d = vec3(0.08, 0.34, 0.62);
  return a + b * cos(TAU * (c * h + d));
}

// ACES fitted transform (Stephen Hill, Baking Lab, MIT)
vec3 aces(vec3 x) {
  const mat3 m1 = mat3(
    0.59719, 0.07600, 0.02840,
    0.35458, 0.90834, 0.13383,
    0.04823, 0.01566, 0.83777
  );
  const mat3 m2 = mat3(
     1.60475, -0.10208, -0.00327,
    -0.53108,  1.10813, -0.07276,
    -0.07367, -0.00605,  1.07602
  );
  vec3 v = m1 * x;
  vec3 a = v * (v + 0.0245786) - 0.000090537;
  vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(m2 * (a / b), 0.0, 1.0);
}

void main() {
  float phase = fract(uTime / 3.0);
  float ang = TAU * phase;

  vec3 eye = EYE, look = LOOK;
  if (uView == 1 || (uView == 0 && uCamMode == 1)) {
    eye = CLOSE;
    look = CLOOK;
  } else if (uView == 2) {
    float pm, sm, mm;
    float revGround = macroPavementH(REV_XZ, pm, sm, mm);
    eye = vec3(REV_XZ.x, revGround + 4.4, REV_XZ.y);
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

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / max(1.0, uResolution.y);
  float fovScale = (uCamMode == 1 && uView == 0) ? 0.46 : 0.56;
  vec3 rd = normalize(fwd + fovScale * (uv.x * right + uv.y * up));

  int lightMode = uLightMode;
  bool neutral = (lightMode == 1);
  vec3 sun;
  if (lightMode == 2) {
    sun = normalize(vec3(0.92, 0.18, -0.34));
  } else if (lightMode == 3) {
    sun = normalize(vec3(0.22, 0.25, 0.94));
  } else if (lightMode == 1) {
    sun = normalize(vec3(-0.70, 0.50, -0.50));
  } else {
    if (uLight == 1)      sun = normalize(vec3(-0.32, 0.84, -0.44));
    else if (uLight == 2) sun = normalize(vec3(0.90, 0.20, -0.38));
    else                  sun = normalize(vec3(-0.82, 0.36, -0.44) + vec3(0.055 * sin(ang), 0.022 * (1.0 - cos(ang)), 0.038 * (1.0 - cos(ang))));
  }

  float t = 0.0;
  float lo = 0.0;
  bool hit = false;
  int steps = 0;
  float ceiling = 86.0;
  if (eye.y > ceiling && rd.y >= 0.0) {
    t = FAR + 1.0;
  } else if (eye.y > ceiling && rd.y < 0.0) {
    t = (ceiling - eye.y) / rd.y;
  }

  int maxSteps = uReference ? 280 : 210;
  float stepMul = uReference ? 0.45 : 0.60;

  for (int i = 0; i < 280; i++) {
    steps = i;
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * rd;
    if (p.y > ceiling + 0.2 && rd.y >= 0.0) {
      t = FAR + 1.0;
      break;
    }
    float d = mapDist(p);
    float hitEps = max(0.004, t * (uReference ? 0.00045 : 0.00095));
    if (d <= hitEps || (i == maxSteps - 1 && d < 0.30)) {
      if (d < 0.0) {
        float a = lo, b = t;
        for (int k = 0; k < 5; k++) {
          float m = 0.5 * (a + b);
          if (mapDist(eye + m * rd) > 0.0) a = m;
          else b = m;
        }
        t = b;
      }
      hit = true;
      break;
    }
    lo = t;
    float minStep = 0.35 * hitEps;
    t += max(minStep, min(d * stepMul, max(0.28, t * 0.082)));
  }

  vec3 color = skyColor(rd, sun, phase, neutral);

  if (hit) {
    vec3 p = eye + t * rd;
    float footprint = max(0.0003, t / max(1.0, uResolution.y));
    KarstInfo info;
    mapScene(p, true, info);

    float normEps = max(0.005, footprint * (uReference ? 0.58 : 0.95));
    vec3 N = calcNormal(p, normEps);

    float fade1 = 1.0 - band(0.05, 0.38, footprint);
    float fade2 = 1.0 - band(0.012, 0.12, footprint);
    vec2 gPos = p.xz * 4.2 + vec2(p.y * 2.2, -p.y * 1.4);
    float g0 = fbm3(gPos);
    float gx = fbm3(gPos + vec2(0.06, 0.0)) - g0;
    float gz = fbm3(gPos + vec2(0.0, 0.06)) - g0;
    float pitScale = (info.matType < 0.5) ? 0.18 : (info.matType < 1.5 ? 0.28 : 0.32);
    N = normalize(N + vec3(gx, 0.0, gz) * pitScale * fade1);

    float sz = info.strataZ;
    float fineG = fbm3(p.xz * 7.2 + vec2(p.y * 3.4, 0.0));
    float clintVar = hash12(info.clintId + vec2(8.3, 21.7));

    // 1) Bare weathered pale silver-ivory Carboniferous limestone clints
    vec3 paleLimestone = mix(vec3(0.46, 0.47, 0.44), vec3(0.66, 0.65, 0.60), clintVar * 0.45 + 0.55 * fbm3(p.xz * 0.42));
    vec3 runnelTint = vec3(0.30, 0.31, 0.31);
    vec3 clintCol = mix(runnelTint, paleLimestone, 0.45 + 0.55 * info.fluteCrest);
    float vein = 1.0 - band(0.0, 0.055, abs(fbm3(p.xz * 1.35 + vec2(4.2, -7.1)) - 0.52));
    clintCol = mix(clintCol, vec3(0.76, 0.75, 0.70), vein * 0.30 * fade1);
    float lichen = band(0.64, 0.86, fbm3(p.xz * 1.15 - vec2(5.1, 2.8))) * band(0.75, 0.96, N.y);
    clintCol = mix(clintCol, vec3(0.42, 0.41, 0.28), lichen * 0.28);
    float rimDamp = 1.0 - band(0.04, 0.32, min(info.dMaster, info.dCross));
    clintCol *= mix(1.0, 0.82, rimDamp * 0.50);

    // 2) Vertical stratified grike wall
    float bedTone = 0.5 + 0.5 * sin(sz * 6.8);
    float parting = exp(-sq((mod(sz + 0.3, 0.88) - 0.44) / 0.085));
    vec3 wallCol = mix(vec3(0.24, 0.26, 0.27), vec3(0.46, 0.46, 0.42), bedTone);
    wallCol = mix(wallCol, vec3(0.11, 0.12, 0.12), parting * 0.68);
    wallCol *= mix(0.95, 0.52, band(0.15, 1.5, info.grikeDepth));

    // 3) Deep real grike floor: dark moist calcareous humus + rooted crevice emerald moss tufts
    float mossPatch = band(0.28, 0.68, fbm3(p.xz * 2.8 + vec2(1.9, -4.2)));
    vec3 humusCol = mix(vec3(0.068, 0.064, 0.056), vec3(0.14, 0.13, 0.11), fineG);
    vec3 creviceMoss = mix(vec3(0.052, 0.148, 0.040), vec3(0.115, 0.225, 0.062), fbm3(p.xz * 6.5));
    vec3 floorCol = mix(humusCol, creviceMoss, mossPatch * 0.76);

    // 4) Middle-distance stratified limestone scars & Yorkshire/Burren emerald-olive moorland hills
    float scarBed = 0.5 + 0.5 * sin(sz * 3.6);
    float scarPart = exp(-sq((mod(sz + 0.2, 1.55) - 0.78) / 0.14));
    vec3 scarRock = mix(vec3(0.36, 0.37, 0.36), vec3(0.58, 0.58, 0.53), scarBed);
    scarRock = mix(scarRock, vec3(0.16, 0.17, 0.17), scarPart * 0.60);
    float cliffStreak = band(0.42, 0.74, fbm3(vec2(p.x * 0.22 + p.z * 0.14, p.y * 0.06)));
    scarRock *= 1.0 - 0.34 * cliffStreak * (1.0 - band(0.50, 0.85, N.y));

    // Natural Yorkshire Dales / Burren upland grass & heather moorland (zero artificial hillside stripes!)
    float moorPatch = fbm4(p.xz * 0.022 + vec2(3.1, -1.9));
    vec3 moorGreen  = vec3(0.095, 0.165, 0.055);
    vec3 moorOlive  = vec3(0.18, 0.20, 0.082);
    vec3 moorHeather = vec3(0.20, 0.15, 0.095);
    vec3 uplandTurf = mix(moorGreen, moorOlive, band(0.25, 0.65, moorPatch));
    uplandTurf = mix(uplandTurf, moorHeather, band(0.62, 0.88, moorPatch) * 0.65);

    // Steep scar risers stay bare stratified limestone; gentle benches & distant hillsides are lush Yorkshire/Burren moorland
    // with discontinuous natural pale limestone crags only where slope gets truly steep (N.y < 0.64)!
    float steepRock = 1.0 - band(0.46, 0.66, N.y);
    float cragExposure = band(0.44, 0.72, fbm3(p.xz * 0.032 + vec2(-3.1, 4.7)));
    float distantTurf = info.moorMask * (1.0 - steepRock * (0.45 + 0.55 * cragExposure));
    float benchGrass = band(0.68, 0.88, N.y) * band(26.0, 52.0, length(p.xz));
    float screeRamp = band(0.44, 0.74, fbm3(p.xz * 0.065 + vec2(-2.4, 5.1))) * (1.0 - steepRock);
    float turfWeight = sat(max(distantTurf, benchGrass) * (1.0 - info.scarMask * (0.90 - 0.42 * screeRamp)));
    // Soften high-frequency horizontal stripes on distant moorland hills so hills look authentically grassy & rocky
    vec3 distRock = mix(vec3(0.32, 0.34, 0.33), vec3(0.50, 0.50, 0.47), fbm3(p.xz * 0.09));
    vec3 rockChoice = mix(scarRock, distRock, band(75.0, 140.0, length(p.xz)));
    vec3 farCol = mix(rockChoice, uplandTurf, turfWeight);

    vec3 albedo = (info.matType < 0.5) ? clintCol
                : (info.matType < 1.5) ? wallCol
                : (info.matType < 2.5) ? floorCol
                                       : farCol;
    albedo *= 0.90 + 0.18 * (fineG - 0.5) * fade2;

    float wet = sat(uOpen);
    albedo *= mix(1.0, 0.64, wet * (0.60 + 0.40 * band(0.3, 0.9, N.y)));

    // Consistent soft raymarched shadows (prompt.md H.4) with tight grike-wall occlusion
    float vis = 1.0;
    float shT = 0.035;
    vec3 shOrigin = p + N * 0.025;
    float shK = (lightMode == 2) ? 11.0 : 8.5;
    for (int i = 0; i < 44; i++) {
      float h = mapDist(shOrigin + sun * shT);
      if (h <= 0.002) {
        vis = 0.0;
        break;
      }
      vis = min(vis, shK * h / shT);
      if (vis < 0.005 || shT > 65.0) break;
      shT += clamp(h * 0.50, 0.028 + 0.020 * shT, 0.52 + 0.18 * shT);
    }
    vis = sat(vis);
    // Clean geometric shadow clamp deep inside narrow vertical grikes (prevents any sub-pixel rim leak)
    vis *= 1.0 - band(0.38, 1.05, info.grikeDepth) * (1.0 - band(0.45, 0.80, sun.y));

    // 4-tap consistent SDF cavity AO
    float ao = 0.0;
    float aoScale = 1.0;
    for (int i = 1; i <= 4; i++) {
      float da = 0.11 * float(i) * float(i);
      ao += (da - mapDist(p + N * da)) * aoScale;
      aoScale *= 0.54;
    }
    ao = max(sat(1.0 - ao * 0.78), 0.18);

    float dapple = (lightMode == 1) ? 1.0 : cloudDapple(p.xz, phase);
    float nd = max(dot(N, sun), 0.0);
    vec3 sunCol = neutral          ? vec3(1.52)
                : (lightMode == 2) ? vec3(2.45, 1.56, 0.92)
                : (lightMode == 3) ? vec3(2.20, 1.58, 1.02)
                : (uLight == 1)    ? vec3(1.78, 1.74, 1.66)
                                   : vec3(2.18, 1.74, 1.24);
    vec3 skyAmb = neutral ? vec3(0.36) : vec3(0.24, 0.36, 0.56);
    vec3 bounceCol = neutral ? vec3(0.20) : vec3(0.30, 0.31, 0.28);

    vec3 illum = skyAmb * (0.40 + 0.60 * N.y) * ao
               + bounceCol * (0.55 - 0.45 * N.y) * (0.45 + 0.55 * ao)
               + sunCol * nd * vis * dapple;

    vec3 H = normalize(sun - rd);
    float rough = mix(mix(0.56, 0.85, band(0.5, 2.0, info.matType)), 0.18, wet);
    float specPow = mix(58.0, 12.0, rough);
    float fres = 0.04 + 0.96 * pow(max(1.0 - max(dot(N, -rd), 0.0), 1e-6), 5.0);
    float specGate = vis * ao * (1.0 - band(0.20, 0.70, info.grikeDepth));
    float spec = pow(max(dot(N, H), 0.0), specPow) * specGate * nd * dapple * mix(0.14, 0.90, wet);
    vec3 envSpec = skyColor(reflect(rd, N), sun, phase, neutral) * fres * ao * ao * (1.0 - band(0.25, 0.75, info.grikeDepth)) * mix(0.055, 0.46, wet);

    color = albedo * illum + sunCol * spec + envSpec;

    float haze = 1.0 - exp(-t / HAZE);
    vec3 fogCol = mix(vec3(0.56, 0.64, 0.72), skyColor(vec3(rd.x, 0.04, rd.z), sun, phase, neutral) * 0.92, 0.58);
    color = mix(color, fogCol, haze);

    // Diagnostics
    if (uDebug == 1) {
      float shade = 0.50 + 0.50 * sat(0.35 + 0.65 * dot(N, sun));
      vec3 baseVis = strataPalette(sz);
      float bedLine = 1.0 - band(0.0, 0.09, abs(fract(sz * 1.45) - 0.5));
      baseVis = mix(baseVis, vec3(0.98, 0.98, 1.0), bedLine * 0.42);

      float mMask = 1.0 - band(0.08, 0.30, info.dMaster);
      float cMask = 1.0 - band(0.06, 0.22, info.dCross);
      float sMask = 1.0 - band(0.03, 0.14, info.dSpur);
      vec3 netVis = baseVis;
      netVis = mix(netVis, vec3(0.92, 0.24, 0.78), sMask * 0.78);
      netVis = mix(netVis, vec3(0.98, 0.74, 0.18), cMask * 0.85);
      netVis = mix(netVis, vec3(0.10, 0.88, 0.96), mMask * 0.90);
      netVis = mix(netVis, vec3(1.00, 0.98, 0.68), info.junction * 0.88);
      color = netVis * shade;
    } else if (uDebug == 2) {
      vec3 clintC = mix(vec3(0.36, 0.68, 0.92), vec3(0.92, 0.97, 1.0), info.fluteCrest * 0.65);
      vec3 wallC  = vec3(0.24, 0.20, 0.74);
      vec3 floorC = vec3(0.16, 0.76, 0.42);
      vec3 scarC  = mix(vec3(0.86, 0.56, 0.22), vec3(0.28, 0.58, 0.38), info.moorMask * 0.65);
      vec3 zone = (info.matType < 0.5) ? clintC
                : (info.matType < 1.5) ? wallC
                : (info.matType < 2.5) ? floorC
                                       : scarC;
      float contour = 1.0 - band(0.0, 0.08, abs(fract(p.y * 1.0) - 0.5));
      float shade = 0.45 + 0.55 * sat(dot(N, normalize(vec3(-0.6, 0.7, -0.4))) * 0.5 + 0.5);
      color = mix(zone * shade, vec3(0.98, 0.98, 1.0), contour * 0.32);
    }
  } else if (uDebug == 1 || uDebug == 2) {
    color = vec3(0.08, 0.10, 0.14);
  }

  if (uDebug == 0) {
    color = aces(color * 1.02);
  }

  vec3 outCol = pow(max(color, 0.0), vec3(1.0 / 2.2));
  if (neutral) {
    float l = dot(outCol, vec3(0.2126, 0.7152, 0.0722));
    outCol = vec3(l);
  }
  fragColor = vec4(outCol, 1.0);
}
