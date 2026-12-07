#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-62-raised-beach-staircase
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// Polynomial smooth minimum adapted from Inigo Quilez (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Postglacial raised beaches on a bare sub-arctic headland (inspired by Jura / Varanger / Svalbard).
// An asymmetric glaciated rocky promontory stepped by four isostatically uplifted wave-cut benches
// at discrete paleo sea levels, each crowned by concentric strandline cobble storm ridges and backed
// by craggy notched paleo-cliff risers, transitioning above the marine limit into frost-shattered
// bedrock tors and below into a wet shingle foreshore and active foaming swash zone (3.0s loop).
// World coordinates in metres; +Y up. See terrain/README.md.

uniform vec2 uResolution;
uniform float uTime;      // elapsed seconds (3.0s seamless loop; hero sampled at t = 1.2)
uniform float uOpen;      // 0.0 = present sea level; > 0.5 = Bench 2 paleo-transgression sea level (+8.4 m)
uniform int uLightMode;   // 0 = Hero/uLight, 1 = Neutral Grayscale (R==G==B), 2 = Grazing, 3 = Backlit
uniform int uCamMode;     // 0 = Hero coastal panorama, 1 = Close-up swash & lower strandline cobble ridges
uniform int uView;        // 0 = Hero, 1 = Close, 2 = Reverse (upper marine-limit bench looking seaward)
uniform int uLight;       // 0 = Default sun, 1 = High sun, 2 = Grazing sun (when uLightMode == 0)
uniform int uDebug;       // 0 = Beauty, 1 = Paleo sea-level epochs & strandlines, 2 = Landform/clast process map
uniform float uSlide;     // lateral camera translation in metres
uniform bool uReference;  // finer primary traversal for intersection checks
uniform vec3 uEye, uTarget;
out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

const float FAR  = 1400.0;
const float HAZE = 1550.0;

// Discrete postglacial paleo sea levels (metres above present MSL)
const float BENCH1_Y = 3.8;
const float BENCH2_Y = 8.4;
const float BENCH3_Y = 13.6;
const float BENCH4_Y = 19.4;

// Camera presets (world metres, +Y up)
// Hero looks diagonally along the sweeping amphitheatre of raised beaches from the foreground swash zone
const vec3 EYE     = vec3(42.0, 18.5, -58.0);
const vec3 LOOK    = vec3(-12.0, 10.5, 42.0);
const vec3 CLOSE   = vec3(19.5, 4.2, -16.0);
const vec3 CLOOK   = vec3(-8.0, 3.8, 16.0);
const vec3 REVERSE = vec3(-46.0, 29.0, 58.0);
const vec3 RLOOK   = vec3(18.0, 3.5, -24.0);

// Sun directions (low crisp high-latitude cross-light to sculpt every cobble ridge & paleo-cliff riser)
const vec3 SUN_HERO    = vec3(0.76, 0.30, 0.58);
const vec3 SUN_HIGH    = vec3(0.36, 0.85, 0.38);
const vec3 SUN_GRAZING = vec3(0.92, 0.135, 0.37);
const vec3 SUN_BACKLIT = vec3(-0.30, 0.21, 0.93);

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }

float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - 0.25 * h * h * k;
}

float smax(float a, float b, float k) {
  return -smin(-a, -b, k);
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

float fbm(vec2 p) {
  float s = 0.54 * vnoise(p);
  p = R2 * p * 2.03 + vec2(17.1, -9.4);
  s += 0.27 * vnoise(p);
  p = R2 * p * 2.05 + vec2(-11.3, 14.7);
  s += 0.13 * vnoise(p);
  p = R2 * p * 2.02 + vec2(5.9, -13.2);
  s += 0.06 * vnoise(p);
  return s;
}

float fbm2(vec2 p) {
  return 0.66 * vnoise(p) + 0.34 * vnoise(R2 * p * 2.07 + vec2(13.2, -7.8));
}

float ridge2(vec2 p) {
  return 1.0 - abs(2.0 * fbm2(p) - 1.0);
}

float ridge3(vec2 p) {
  float r = 0.58 * (1.0 - abs(2.0 * vnoise(p) - 1.0));
  p = R2 * p * 2.08 + vec2(9.1, -5.3);
  r += 0.28 * (1.0 - abs(2.0 * vnoise(p) - 1.0));
  p = R2 * p * 2.04 + vec2(-7.4, 11.8);
  r += 0.14 * (1.0 - abs(2.0 * vnoise(p) - 1.0));
  return r;
}

// Deterministic rounded cobble Voronoi cells: x = center dist, y = edge dist, z = id hash
vec3 cobbleCells(vec2 p) {
  vec2 b = floor(p);
  float d1 = 8.0, d2 = 9.0, id = 0.0;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 g = b + vec2(float(i), float(j));
      vec2 h = hash2(g);
      vec2 v = g + 0.15 + 0.70 * h - p;
      float d = dot(v, v);
      if (d < d1) {
        d2 = d1;
        d1 = d;
        id = h.x;
      } else if (d < d2) {
        d2 = d;
      }
    }
  }
  float s1 = sqrt(d1);
  return vec3(s1, sqrt(d2) - s1, id);
}

float animPhase() {
  return fract(uTime / 3.0) * TAU;
}

float seaDatum() {
  return uOpen > 0.5 ? (BENCH2_Y - 0.15) : 0.0;
}

// Asymmetric sweeping coastal headland signed inland distance (positive inland towards -X, negative seaward towards +X).
// Creates an authentic curved rocky peninsula with embayments & promontory noses instead of a symmetric cone.
float headlandCoord(vec2 p, out float promontory, out float farMask) {
  // Sweeping coastal peninsula shoreline xShore(z): curves out into a bold promontory around z = 25..75
  // and pulls back into a curving shingle cove around z = -30..+5, then terminates cleanly around z = 145
  float coveCurve = 12.0 * sin(p.y * 0.028 + 0.4) - 8.5 * cos(p.y * 0.055 - 0.6) +
                    10.0 * (fbm2(p * 0.012 + vec2(3.1, -1.7)) - 0.5);
  // Headland terminates seaward past z = 130 so open fjord/sound stretches beyond the promontory nose!
  float tipWrap = max(p.y - 115.0, 0.0);
  float shoreX = 6.0 + coveCurve - 0.011 * tipWrap * tipWrap;

  // Signed distance inland (-X is inland/uphill, +X is offshore sea)
  float dMain = shoreX - p.x;

  // Secondary lower rocky spur jutting out into the midground sound around (22, 92)
  float dSpur = 19.0 - length((p - vec2(12.0, 96.0)) * vec2(0.88, 0.56)) +
                3.8 * (fbm2(p * 0.032 + 5.0) - 0.5);
  float dNear = smax(dMain, dSpur, 9.0);

  // Subtle craggy offshore rock skerry in the midground bay (angular bedrock ridge, not round pancake)
  vec2 skRel = p - vec2(44.0, 48.0);
  float dSkerry = 7.2 - length(skRel * vec2(0.72, 1.15) + vec2(3.2 * (fbm2(p * 0.08) - 0.5), 0.0)) +
                  3.2 * (ridge2(p * 0.09) - 0.5);
  dNear = smax(dNear, dSkerry, 3.5);

  // Promontory exposure factor (higher on projecting headland noses, lower inside sheltered shingle coves)
  promontory = band(-6.0, 14.0, coveCurve) * (1.0 - band(130.0, 175.0, p.y));

  // Distant rugged fjord mountain range across the sound (z > 320 m)
  farMask = band(235.0, 340.0, p.y);
  return dNear;
}

// Distant rugged glacial mountain headland across the sound
float distantFjordHeight(vec2 p) {
  float dFar = (p.y - 430.0) - 95.0 * sin(p.x * 0.0042 + 0.8) - 52.0 * (fbm2(p * 0.0035) - 0.5);
  float rise = band(-30.0, 210.0, dFar);
  float peaks = 22.0 + 38.0 * fbm(p * 0.0055 + vec2(2.4, -1.8)) + 26.0 * ridge3(p * 0.0075 + vec2(-1.3, 4.1));
  return mix(-8.0, peaks, rise);
}

struct StairData {
  float h;
  float benchIdx;     // 0 = active shore/seabed, 1..4 = paleo benches, 5 = above marine limit
  float cliffMask;    // 1 on steep wave-cut paleo-cliff risers
  float ridgeCrest;   // 1 on concentric strandline cobble ridge crests
  float notchLine;    // 1 along exact paleo-shoreline cliff-foot notch
  float dCoast;       // signed inland distance
  float isDistant;
};

StairData evalStaircase(vec2 p, bool detailed) {
  StairData s;
  float prom = 0.0, farM = 0.0;
  float d = headlandCoord(p, prom, farM);
  s.dCoast = d;
  s.isDistant = farM;

  if (farM > 0.995) {
    s.h = distantFjordHeight(p);
    s.benchIdx = s.h > 20.0 ? 5.0 : (s.h > 10.0 ? 3.0 : (s.h > 2.0 ? 1.0 : 0.0));
    s.cliffMask = band(2.0, 18.0, s.h) * 0.5;
    s.ridgeCrest = 0.0;
    s.notchLine = 0.0;
    return s;
  }

  float macroN = fbm2(p * 0.022);
  float medN   = detailed ? fbm(p * 0.085) : fbm2(p * 0.085);

  // Vary bench width organically along the coast (wider sweeping shingle flats in coves, narrower steeper steps on promontories)
  float widthScale = mix(1.12, 0.84, prom) + 0.14 * (macroN - 0.5);
  float dw = d * widthScale + 2.2 * (macroN - 0.5) + 0.65 * (medN - 0.5);

  // Base continuous glacially scoured subsea slope -> wet foreshore shingle ramp
  float h = -6.8 + 6.3 * band(-32.0, -3.2, dw) + 1.95 * band(-4.2, 4.6, dw);
  // Subtle submerged boulder shoal offshore
  h += 0.42 * exp(-sq((dw + 10.0) / 4.5)) * (0.55 + 0.45 * medN);
  // Active present storm shingle berm (just above swash limit)
  h += 0.62 * exp(-sq((dw - 5.4) / 2.0)) * (0.8 + 0.2 * medN);

  // --- Four isostatically uplifted wave-cut benches ---
  // Organic riser steepness: crisper on exposed promontory bedrock, slightly softer shingle-draped in coves
  float rw = mix(3.6, 2.2, prom);
  float s1 = band(9.5 - rw * 0.5,  9.5 + rw * 0.5,  dw);   // Riser 1 -> Bench 1 (~3.8 m)
  float s2 = band(23.5 - rw * 0.5, 23.5 + rw * 0.5, dw);   // Riser 2 -> Bench 2 (~8.4 m)
  float s3 = band(38.0 - rw * 0.5, 38.0 + rw * 0.5, dw);   // Riser 3 -> Bench 3 (~13.6 m)
  float s4 = band(53.0 - rw * 0.5, 53.0 + rw * 0.5, dw);   // Riser 4 -> Bench 4 (~19.4 m)
  float s5 = band(67.5, 76.0, dw);                         // Upper marine-limit cliff -> frost-shattered bedrock massif

  // Gently seaward-tilted wave-cut abrasion platforms (~4% abrasion slope)
  float tilt1 = 0.62 * band(11.0, 22.0, dw);
  float tilt2 = 0.68 * band(25.0, 36.5, dw);
  float tilt3 = 0.72 * band(39.5, 51.5, dw);
  float tilt4 = 0.74 * band(54.5, 66.5, dw);

  h += s1 * 2.55 + tilt1;
  h += s2 * 4.00 + tilt2;
  h += s3 * 4.55 + tilt3;
  h += s4 * 5.10 + tilt4;

  // Craggy glaciated frost-shattered bedrock summit ridge above marine limit (NOT a flat cone!)
  float summitMask = s5;
  float torRidges = 8.5 * ridge3(p * 0.026 + vec2(1.7, -3.4)) + 4.2 * fbm2(p * 0.055) +
                    0.16 * max(dw - 72.0, 0.0);
  h += summitMask * (4.2 + torRidges);

  // Subtle cross-gullies / meltwater nicks incising the upper paleo-cliff risers
  float gullyPattern = ridge2(vec2(p.y * 0.032, p.x * 0.010));
  float gullyCut = pow(sat(gullyPattern - 0.58) / 0.42, 2.0) * band(20.0, 62.0, dw);
  h -= 1.65 * gullyCut * (0.4 + 0.6 * s5);

  // Cliff riser mask (gradient peak of each paleo-sea-cliff)
  float c1 = 4.0 * s1 * (1.0 - s1);
  float c2 = 4.0 * s2 * (1.0 - s2);
  float c3 = 4.0 * s3 * (1.0 - s3);
  float c4 = 4.0 * s4 * (1.0 - s4);
  float c5 = 4.0 * s5 * (1.0 - s5);
  s.cliffMask = sat(c1 + c2 + c3 + c4 + c5);

  // Exact paleo-shoreline cliff-foot notches at the landward rear of each wave-cut bench
  float n0 = exp(-sq((dw - 7.8)  / 0.65));
  float n1 = exp(-sq((dw - 21.8) / 0.65));
  float n2 = exp(-sq((dw - 36.2) / 0.65));
  float n3 = exp(-sq((dw - 51.2) / 0.70));
  float n4 = exp(-sq((dw - 66.8) / 0.75));
  s.notchLine = sat(n0 + n1 + n2 + n3 + n4);
  h -= 0.26 * s.notchLine;

  // --- Sweeping Concentric Strandline Cobble Storm Ridges on Every Raised Bench ---
  float b1Mask = band(11.2, 13.0, dw) * (1.0 - band(20.0, 21.8, dw));
  float b2Mask = band(25.2, 27.0, dw) * (1.0 - band(34.4, 36.2, dw));
  float b3Mask = band(39.7, 41.5, dw) * (1.0 - band(49.4, 51.2, dw));
  float b4Mask = band(54.7, 56.5, dw) * (1.0 - band(64.8, 66.6, dw));
  float benchInterior = sat(b1Mask + b2Mask + b3Mask + b4Mask);

  // 4-5 rhythmic parallel storm-shingle ridges per bench curving faithfully with each paleo-shoreline
  float ridgePhase = dw * 2.15 + 1.15 * sin(p.y * 0.055 + macroN * 2.4);
  float stormWave = pow(sat(0.5 + 0.5 * sin(ridgePhase)), 1.55);
  // Subtle secondary double-crest storm harmonic
  float subWave = 0.25 * pow(sat(0.5 + 0.5 * sin(ridgePhase * 2.0 + 0.8)), 2.0);
  float ridgeProfile = sat(stormWave * 0.85 + subWave);
  float ridgeAmp = (0.46 * b1Mask + 0.52 * b2Mask + 0.46 * b3Mask + 0.38 * b4Mask) *
                   (0.76 + 0.24 * medN);
  h += ridgeProfile * ridgeAmp;
  s.ridgeCrest = sat(ridgeProfile * benchInterior + exp(-sq((dw - 5.4) / 1.45)) * 0.82);

  // Angular frost-shattered bedrock strike ledges on steep cliff risers & upper massif
  float strike = sin(p.x * 0.32 + p.y * 0.18 + 2.6 * macroN);
  float rockRelief = (0.34 * strike + 0.58 * (ridge3(p * 0.16) - 0.5)) *
                     sat(s.cliffMask * 0.95 + summitMask * 1.15);
  h += rockRelief;

  // Talus apron at rear base of each paleo-cliff riser
  float talus = sat(exp(-sq((dw - 20.8) / 1.7)) + exp(-sq((dw - 35.2) / 1.7)) +
                    exp(-sq((dw - 50.2) / 1.7)) + exp(-sq((dw - 65.5) / 1.8)));
  h += talus * 0.38 * (0.45 + 0.55 * medN);

  // Subtle physical cobble micro-relief on close-up detail pass
  if (detailed) {
    float cobbleZone = sat(benchInterior + band(-2.0, 8.0, dw) * (1.0 - s1));
    vec3 cb = cobbleCells(p * 2.35);
    float dome = sq(1.0 - band(0.14, 0.56, cb.x));
    h += cobbleZone * (0.028 + 0.032 * s.ridgeCrest) * (dome * (0.65 + 0.35 * cb.z) - 0.24);
    h += s.cliffMask * 0.12 * (ridge2(p * 0.95) - 0.5);
  }

  // Blend smoothly into distant fjord mountain range beyond the midground sound
  if (farM > 0.005) {
    h = mix(h, distantFjordHeight(p), farM);
  }

  s.benchIdx = 0.0;
  if (dw > 9.5)  s.benchIdx = 1.0;
  if (dw > 23.5) s.benchIdx = 2.0;
  if (dw > 38.0) s.benchIdx = 3.0;
  if (dw > 53.0) s.benchIdx = 4.0;
  if (dw > 69.0) s.benchIdx = 5.0;
  s.h = h;
  return s;
}

float terrainHeight(vec2 p) {
  return evalStaircase(p, false).h;
}

float terrainHeightHi(vec2 p) {
  return evalStaircase(p, true).h;
}

// Refracted swell + surging active swash sheet (seamless 3.0s loop)
float waterLevel(vec2 p, out float swashPhase, out float swashPulse) {
  float ph = animPhase();
  float datum = seaDatum();
  float prom = 0.0, farM = 0.0;
  float d = headlandCoord(p, prom, farM);

  // Multi-directional refracted coastal swell advancing shoreward (+d)
  float groupMod = 0.68 + 0.32 * vnoise(p * 0.025 + vec2(0.0, 2.3));
  float arg1 = -d * 0.30 + 0.055 * p.y + 1.6 * vnoise(p * 0.032) + ph;
  float arg2 = -d * 0.52 - 0.095 * p.y + 1.4 * vnoise(p * 0.048 + 7.0) + 2.0 * ph;
  float offshore = 1.0 - band(-16.0, 2.0, d);
  float swell = (0.22 * sin(arg1) + 0.09 * sin(arg2)) * groupMod * (0.32 + 0.68 * offshore);

  // Active translucent swash run-up/backwash surging across lower shingle ramp
  swashPulse = 0.5 + 0.5 * sin(ph - d * 0.24 + 1.1 * sin(p.y * 0.075));
  float swashSheet = (0.30 * swashPulse + 0.06) * band(-9.0, 1.5, d) * (1.0 - band(3.6, 7.2, d));
  if (uOpen > 0.5) {
    swashSheet = 0.16 * swashPulse * band(20.0, 24.0, d) * (1.0 - band(27.0, 31.0, d));
  }
  swashPhase = arg1;
  return datum + swell + swashSheet * (1.0 - farM);
}

float waterHeight(vec2 p) {
  float sp, su;
  return waterLevel(p, sp, su);
}

// Crisp sub-arctic North Atlantic sky with layered marine stratocumulus
vec3 skyColor(vec3 rd, vec3 sunDir, vec3 sunCol) {
  float y = max(0.001, rd.y);
  float s = max(dot(rd, sunDir), 0.0);
  float ph = animPhase();

  vec3 zenith  = vec3(0.08, 0.21, 0.45);
  vec3 horizon = mix(vec3(0.58, 0.70, 0.80), vec3(0.95, 0.80, 0.60), pow(s, 2.6));
  if (uLightMode == 2) {
    zenith  = vec3(0.07, 0.16, 0.34);
    horizon = mix(vec3(0.50, 0.58, 0.68), vec3(1.04, 0.68, 0.36), pow(s, 2.1));
  } else if (uLightMode == 3) {
    zenith  = vec3(0.085, 0.18, 0.36);
    horizon = mix(vec3(0.52, 0.63, 0.74), vec3(1.12, 0.76, 0.44), pow(s, 1.9));
  }
  vec3 col = mix(horizon, zenith, pow(sat(y), 0.46));
  col += sunCol * 0.20 * pow(s, 7.0) * (1.0 - 0.55 * sat(y));

  vec2 q = rd.xz / (y + 0.065);
  q = R2 * q * vec2(0.65, 1.35) + vec2(18.0, -7.0);
  vec2 drift = vec2(0.08 * sin(ph), 0.05 * cos(ph));
  float cl = 0.62 * fbm(q * 0.65 + drift) + 0.26 * fbm(q * 2.3 - drift * 1.4) + 0.12 * vnoise(q * 7.6);
  float clMask = band(0.46, 0.72, cl) * band(0.015, 0.17, y);
  float clLit = band(0.44, 0.69, cl + 0.09 * pow(s, 2.0));
  vec3 cShadow = mix(vec3(0.32, 0.40, 0.52), vec3(0.58, 0.54, 0.54), pow(s, 2.4));
  vec3 cBright = mix(vec3(0.96, 0.98, 1.02), sunCol * 0.74, 0.34 + 0.36 * pow(s, 2.0));
  col = mix(col, mix(cShadow, cBright, clLit), clMask * 0.85);

  col += sunCol * (0.26 * pow(s, 24.0) + 0.62 * band(0.9985, 0.9999, s));
  return col;
}

// ACES fitted filmic tonemap (Stephen Hill, Baking Lab, MIT)
vec3 aces(vec3 x) {
  const mat3 m1 = mat3(0.59719, 0.07600, 0.02840,
                       0.35458, 0.90834, 0.13383,
                       0.04823, 0.01566, 0.83777);
  const mat3 m2 = mat3(1.60475, -0.10208, -0.00327,
                      -0.53108,  1.10813, -0.07276,
                      -0.07367, -0.00605,  1.07602);
  vec3 v = m1 * x;
  vec3 a = v * (v + 0.0245786) - 0.000090537;
  vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(m2 * (a / b), 0.0, 1.0);
}

// Realistic sorted beach cobble/shingle + fractured quartzite bedrock + chronosequence lichen patina
void evalMaterial(vec3 p, vec3 N, StairData st, float px, float waterY,
                  out vec3 albedo, out float wetMask, out vec3 microN) {
  vec2 q = p.xz;
  float macro = fbm(q * 0.065);
  float med   = fbm(q * 0.34);
  float fine  = fbm2(q * 1.8);

  // Cleanly filtered dual-scale beach cobbles (zero salt-and-pepper aliasing at mid/far distance!)
  float fadeBig = 1.0 - band(0.035, 0.22, px);
  float fadeMed = 1.0 - band(0.012, 0.085, px);

  // Macro-filtered pale bleached quartzite shingle bands (luminous storm-berm crests, darker damp swales)
  vec3 shingleCrest = mix(vec3(0.46, 0.45, 0.42), vec3(0.58, 0.55, 0.49), med);
  vec3 shingleSwale = mix(vec3(0.24, 0.25, 0.26), vec3(0.34, 0.33, 0.30), med);
  vec3 cobbleCol = mix(shingleSwale, shingleCrest, sat(0.20 + 0.72 * st.ridgeCrest + 0.14 * (macro - 0.5)));

  // Individual sorted rounded cobbles resolve smoothly in foreground & macro close-up
  vec3 bump = vec3(0.0);
  if (fadeBig > 0.01 && st.isDistant < 0.5) {
    vec3 cBig = cobbleCells(q * 2.35);
    vec3 stonePalette = mix(vec3(0.32, 0.34, 0.36), vec3(0.58, 0.55, 0.49), cBig.z);
    // Warm rose-granite & iron-stained quartzite pebbles mixed in
    stonePalette = mix(stonePalette, vec3(0.46, 0.37, 0.31), band(0.68, 0.90, hash(floor(q * 2.35) + 41.0)) * 0.55);
    float crevice = 0.76 + 0.24 * band(0.02, 0.16, cBig.y);
    cobbleCol = mix(cobbleCol, stonePalette * crevice, fadeBig * (0.48 + 0.36 * st.ridgeCrest));

    float e = 0.045;
    float h0 = sq(1.0 - band(0.14, 0.56, cBig.x));
    float hx = sq(1.0 - band(0.14, 0.56, cobbleCells((q + vec2(e, 0.0)) * 2.35).x));
    float hz = sq(1.0 - band(0.14, 0.56, cobbleCells((q + vec2(0.0, e)) * 2.35).x));
    bump += vec3(h0 - hx, 0.0, h0 - hz) * (1.85 * fadeBig);
  }
  if (fadeMed > 0.01 && st.isDistant < 0.5) {
    vec3 cMed = cobbleCells(q * 5.8 + vec2(9.2, -4.1));
    float mCrev = 0.84 + 0.16 * band(0.02, 0.18, cMed.y);
    cobbleCol *= mix(1.0, (0.90 + 0.20 * cMed.z) * mCrev, fadeMed * 0.65);
  }

  // Fractured dark grey-brown metamorphic bedrock on steep paleo-cliff risers & craggy summit tors
  float strata = mix(0.5 + 0.5 * sin(p.y * 2.2 + 2.1 * macro + 0.25 * q.x), 0.5, st.isDistant);
  vec3 bedrock = mix(vec3(0.088, 0.098, 0.112), vec3(0.25, 0.23, 0.20), 0.52 * med + 0.48 * strata);
  bedrock *= mix(0.82 + 0.30 * ridge2(q * 0.85 + vec2(p.y * 0.5, 0.0)), 0.92 + 0.16 * macro, st.isDistant);

  float slopeRock = 1.0 - band(0.68, 0.90, N.y);
  float summitMask = band(BENCH4_Y + 0.8, BENCH4_Y + 4.5, p.y);
  float cobbleCover = (1.0 - sat(slopeRock * 1.25 + st.cliffMask * 0.68)) * (1.0 - summitMask) * (1.0 - st.isDistant);
  cobbleCover = sat(cobbleCover + st.ridgeCrest * 0.58 * (1.0 - summitMask) * (1.0 - st.isDistant));

  vec3 base = mix(bedrock, cobbleCol, cobbleCover);

  // --- Paleo-chronosequence patina: older upper benches weather with olive-grey map lichen & sparse swale moss ---
  float age = band(BENCH1_Y + 1.5, BENCH4_Y + 2.5, p.y);
  float swale = (1.0 - st.ridgeCrest) * band(0.74, 0.95, N.y) * (1.0 - st.cliffMask);
  float mapLichen = age * band(0.42, 0.72, fbm(q * 0.24 + 5.0)) * band(0.55, 0.90, N.y);
  vec3 lichenCol = mix(vec3(0.24, 0.26, 0.15), vec3(0.34, 0.31, 0.16), med);
  base = mix(base, lichenCol, mapLichen * 0.46);

  // Sparse sub-arctic crowberry / russet heath cushions strictly in sheltered upper swales & summit crevices
  float tundraMask = band(BENCH2_Y + 1.5, BENCH4_Y + 3.0, p.y) * sat(swale + summitMask * band(0.72, 0.94, N.y)) *
                     band(0.45, 0.74, fbm(q * 0.14 - 3.0));
  vec3 tundraCol = mix(vec3(0.105, 0.14, 0.062), vec3(0.24, 0.165, 0.072), fbm(q * 0.45));
  base = mix(base, tundraCol, tundraMask * 0.70);

  // Subtle spray-zone golden-orange Xanthoria lichen on rocky cliff ledges 1.8..5.5 m above sea
  float sprayBand = band(waterY + 1.5, waterY + 2.8, p.y) * (1.0 - band(waterY + 4.8, waterY + 6.8, p.y));
  float orangeLichen = sprayBand * (1.0 - cobbleCover * 0.75) * band(0.58, 0.82, fbm(q * 0.75));
  base = mix(base, vec3(0.44, 0.28, 0.075), orangeLichen * 0.48);

  // Dark seaweed/kelp wrack line right along the present high-tide storm line
  float wrack = exp(-sq((p.y - (waterY + 1.15)) / 0.36)) * band(0.44, 0.74, fbm(q * 0.85 + 2.0)) * (1.0 - st.isDistant);
  base = mix(base, vec3(0.065, 0.054, 0.032), wrack * 0.58);

  // Active wet swash saturation band
  float swashReach = waterY + 1.45 + 0.40 * (med - 0.5);
  wetMask = (1.0 - band(waterY - 0.12, swashReach, p.y)) * (1.0 - st.isDistant);
  base *= mix(1.0, 0.44, wetMask);

  // Fine rock micro-bump on exposed bedrock cliffs
  float rockBumpFade = (1.0 - band(0.04, 0.35, px)) * (1.0 - cobbleCover);
  if (rockBumpFade > 0.01) {
    vec2 bp = q * 2.2 + vec2(p.y * 1.1, 0.0);
    float b0 = vnoise(bp);
    bump += vec3(vnoise(bp + vec2(0.12, 0.0)) - b0, 0.0, vnoise(bp + vec2(0.0, 0.12)) - b0) * (0.72 * rockBumpFade);
  }
  microN = normalize(N + bump * mix(1.0, cobbleCover, 0.5));
  albedo = base;
}

// uDebug == 1: Paleo Sea-Level Epochs & Concentric Strandline Chronosequence
vec3 debugPalette1(vec3 p, vec3 N, StairData st, float waterY, float depth) {
  vec3 c;
  if (depth > 0.02) {
    c = mix(vec3(0.14, 0.66, 0.78), vec3(0.06, 0.20, 0.44), band(0.0, 5.5, depth));
  } else if (st.benchIdx < 0.5) {
    c = vec3(0.28, 0.74, 0.76); // Active intertidal & storm berm
  } else if (st.benchIdx < 1.5) {
    c = vec3(0.22, 0.70, 0.52); // Bench 1 (+3.8 m)
  } else if (st.benchIdx < 2.5) {
    c = vec3(0.46, 0.78, 0.30); // Bench 2 (+8.4 m)
  } else if (st.benchIdx < 3.5) {
    c = vec3(0.86, 0.68, 0.22); // Bench 3 (+13.6 m)
  } else if (st.benchIdx < 4.5) {
    c = vec3(0.88, 0.42, 0.24); // Bench 4 (+19.4 m)
  } else {
    c = vec3(0.46, 0.48, 0.56); // Glaciated bedrock summit above marine limit
  }
  float shade = 0.44 + 0.56 * sat(dot(N, normalize(vec3(0.65, 0.62, 0.44))));
  if (depth <= 0.02) c *= shade;
  // Concentric strandline cobble ridge crests in warm gold
  c = mix(c, vec3(0.98, 0.92, 0.40), st.ridgeCrest * 0.56 * (1.0 - band(0.0, 0.08, depth)));
  // Paleo-shoreline cliff-foot notches in crisp white
  c = mix(c, vec3(0.96, 0.98, 1.0), st.notchLine * 0.80 * (1.0 - band(0.0, 0.08, depth)));
  // Active shoreline contour strictly along terrain-water intersection (st.h == waterY)
  float shoreLine = exp(-sq((st.h - waterY) / 0.22));
  c = mix(c, vec3(0.96, 1.0, 1.0), shoreLine * 0.90);
  return c;
}

// uDebug == 2: Landform Process & Representation Diagnostic
vec3 debugPalette2(vec3 p, vec3 N, StairData st, float depth, float t) {
  float slopeSteep = 1.0 - band(0.68, 0.92, N.y);
  float rChan = sat(st.cliffMask * 0.85 + slopeSteep * 0.75);
  float gChan = sat((1.0 - rChan) * (0.35 + 0.65 * st.ridgeCrest)) * (1.0 - band(0.0, 0.08, depth));
  float bChan = sat(depth / 4.5 + 0.35 * band(0.0, 0.15, depth));
  vec3 c = vec3(0.14 + 0.78 * rChan, 0.14 + 0.76 * gChan, 0.14 + 0.80 * bChan);
  float shade = 0.52 + 0.48 * sat(dot(N, normalize(vec3(0.55, 0.74, 0.38))));
  if (depth <= 0.02) c *= shade;
  float elevLine = 1.0 - band(0.04, 0.14, abs(fract(st.h / 5.0 + 0.5) - 0.5) * 5.0);
  float gridX = 1.0 - band(0.12, 0.32, abs(fract(p.x / 20.0 + 0.5) - 0.5) * 20.0);
  float gridZ = 1.0 - band(0.12, 0.32, abs(fract(p.z / 20.0 + 0.5) - 0.5) * 20.0);
  float grid = max(gridX, gridZ) * (1.0 - band(160.0, 480.0, t));
  c = mix(c, vec3(0.95, 0.96, 0.98), max(elevLine * 0.55 * (1.0 - band(0.0, 0.08, depth)), grid * 0.25));
  return c;
}

void main() {
  vec3 eye = EYE, look = LOOK;
  int viewSel = uView;
  if (viewSel == 0 && uCamMode == 1) viewSel = 1;
  if (viewSel == 1) {
    eye = CLOSE;
    look = CLOOK;
  } else if (viewSel == 2) {
    eye = REVERSE;
    look = RLOOK;
  }
  if (length(uEye - uTarget) > 0.001) {
    eye = uEye;
    look = uTarget;
  }

  vec3 fwd = normalize(look - eye);
  vec3 right = normalize(cross(fwd, abs(fwd.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0)));
  vec3 up = cross(right, fwd);
  eye += uSlide * right;
  if (length(uEye - uTarget) <= 0.001) {
    float floorY = max(terrainHeight(eye.xz), waterHeight(eye.xz)) + 0.85;
    eye.y = max(eye.y, floorY);
  }

  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  vec3 rd = normalize(fwd + 0.52 * (uv.x * right + uv.y * up));

  vec3 sunDir = normalize(SUN_HERO);
  vec3 sunCol = vec3(2.25, 1.98, 1.62);
  vec3 skyAmb = vec3(0.26, 0.38, 0.54);
  if (uLightMode == 0) {
    if (uLight == 1) {
      sunDir = normalize(SUN_HIGH);
      sunCol = vec3(2.15, 2.08, 1.96);
      skyAmb = vec3(0.30, 0.44, 0.60);
    } else if (uLight == 2) {
      sunDir = normalize(SUN_GRAZING);
      sunCol = vec3(2.55, 1.70, 1.04);
      skyAmb = vec3(0.22, 0.32, 0.48);
    }
  } else if (uLightMode == 1) {
    sunDir = normalize(vec3(0.74, 0.38, 0.55));
    sunCol = vec3(2.05);
    skyAmb = vec3(0.36);
  } else if (uLightMode == 2) {
    sunDir = normalize(SUN_GRAZING);
    sunCol = vec3(2.65, 1.64, 0.95);
    skyAmb = vec3(0.22, 0.31, 0.47);
  } else if (uLightMode == 3) {
    sunDir = normalize(SUN_BACKLIT);
    sunCol = vec3(2.55, 1.82, 1.15);
    skyAmb = vec3(0.24, 0.34, 0.50);
  }

  float ceiling = 96.0;
  float t = 0.0, tPrev = 0.0;
  bool hit = false;
  if (eye.y > ceiling) {
    if (rd.y < -1e-4) t = (ceiling - eye.y) / rd.y;
    else t = FAR + 1.0;
  }

  int maxSteps = uReference ? 500 : 280;
  float stepScale = uReference ? 0.30 : 0.46;
  for (int i = 0; i < 500; i++) {
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * rd;
    if (p.y > ceiling + 0.5 && rd.y >= 0.0) {
      t = FAR + 1.0;
      break;
    }
    float surfY = max(terrainHeight(p.xz), waterHeight(p.xz));
    float gap = p.y - surfY;
    if (gap <= 0.0025 * (1.0 + 0.025 * t)) {
      hit = true;
      break;
    }
    tPrev = t;
    float dtMin = (uReference ? 0.04 : 0.09) + t * (uReference ? 0.0018 : 0.0042);
    float dt = max(dtMin, min(gap * stepScale, 11.0));
    t += dt;
  }

  vec3 col = skyColor(rd, sunDir, sunCol);

  if (hit) {
    float lo = tPrev, hi = t;
    for (int i = 0; i < 6; i++) {
      float m = 0.5 * (lo + hi);
      vec3 pm = eye + m * rd;
      if (pm.y > max(terrainHeight(pm.xz), waterHeight(pm.xz))) lo = m;
      else hi = m;
    }
    t = hi;
    vec3 p = eye + t * rd;
    vec2 q = p.xz;
    float footprint = max(0.0005, t / uResolution.y);

    StairData st = evalStaircase(q, true);
    float swashPhase = 0.0, swashPulse = 0.0;
    float wY = waterLevel(q, swashPhase, swashPulse);
    float depth = max(0.0, wY - st.h);

    float eps = max(0.055, footprint * 0.88);
    float hx = terrainHeightHi(q + vec2(eps, 0.0)) - terrainHeightHi(q - vec2(eps, 0.0));
    float hz = terrainHeightHi(q + vec2(0.0, eps)) - terrainHeightHi(q - vec2(0.0, eps));
    vec3 N = normalize(vec3(-hx, 2.0 * eps, -hz));

    if (uDebug == 1) {
      col = debugPalette1(p, N, st, wY, depth);
    } else if (uDebug == 2) {
      col = debugPalette2(p, N, st, depth, t);
    } else {
      float vis = 1.0;
      float reach = max(0.28, footprint * 2.0);
      for (int i = 0; i < 36; i++) {
        vec3 sp = p + sunDir * reach;
        if (sp.y > ceiling) break;
        float g = sp.y - terrainHeight(sp.xz);
        vis = min(vis, sat(0.5 + g / (0.14 + reach * 0.055)));
        if (vis < 0.005) { vis = 0.0; break; }
        reach += clamp(g * 0.55, 0.28 + reach * 0.08, 5.5 + reach * 0.22);
      }

      vec3 albedo, microN;
      float wet = 0.0;
      evalMaterial(vec3(q.x, st.h, q.y), N, st, footprint, wY, albedo, wet, microN);

      float ndl = max(dot(microN, sunDir), 0.0);
      float hemi = 0.44 + 0.56 * microN.y;
      float ao = 1.0 - 0.26 * st.notchLine - 0.14 * st.cliffMask * (1.0 - microN.y);
      vec3 bounce = vec3(0.14, 0.16, 0.19) * sat(-microN.y * 0.5 + 0.5) * 0.34;
      vec3 illum = (skyAmb * hemi + bounce) * ao + sunCol * ndl * vis;
      col = albedo * illum;

      vec3 H = normalize(sunDir - rd);
      float specPow = mix(18.0, 96.0, wet);
      float specGain = mix(0.05, 0.62, wet);
      col += sunCol * pow(max(dot(microN, H), 0.0), specPow) * specGain * vis;
      if (wet > 0.05) {
        float fresWet = 0.03 + 0.35 * pow(1.0 - sat(dot(-rd, microN)), 4.0) * wet;
        col = mix(col, skyColor(reflect(rd, microN), sunDir, sunCol) * 0.68, fresWet * 0.42);
      }

      if (depth > 0.002) {
        float ph = animPhase();
        float amp = 1.0 - band(0.15, 1.8, footprint);
        vec2 wuv = q * 0.52;
        vec2 capGrad = vec2(
          vnoise(wuv * 3.1 + vec2(sin(ph), cos(ph)) * 0.45) - vnoise(wuv * 3.1 + vec2(0.18, 0.0) + vec2(sin(ph), cos(ph)) * 0.45),
          vnoise(wuv * 3.4 + vec2(cos(ph), -sin(ph)) * 0.45) - vnoise(wuv * 3.4 + vec2(0.0, 0.18) + vec2(cos(ph), -sin(ph)) * 0.45)
        );
        float swellTilt = 0.068 * cos(swashPhase);
        vec3 wn = normalize(vec3((swellTilt + 0.13 * capGrad.x) * amp, 1.0,
                                 (0.032 * cos(swashPhase * 1.4) + 0.13 * capGrad.y) * amp));

        vec3 refr = refract(rd, wn, 1.0 / 1.333);
        float pathLen = depth / max(0.35, -refr.y);
        vec3 tr = exp(-pathLen * vec3(0.56, 0.22, 0.17));
        vec3 waterBody = mix(vec3(0.024, 0.125, 0.135), vec3(0.011, 0.050, 0.088), band(0.9, 7.5, pathLen));
        float sss = pow(sat(dot(rd, sunDir)), 3.0) * (0.35 + 0.65 * vis);
        waterBody += vec3(0.03, 0.16, 0.15) * sss * (1.0 - band(1.5, 8.0, depth));

        vec3 underCol = albedo * illum * 0.78 * tr + waterBody * (1.0 - tr);
        vec3 reflDir = reflect(rd, wn);
        vec3 reflSky = skyColor(reflDir, sunDir, sunCol);
        float fres = 0.025 + 0.90 * pow(1.0 - sat(dot(-rd, wn)), 5.0);
        vec3 waterCol = mix(underCol, reflSky * (0.68 + 0.32 * vis), fres);
        waterCol += sunCol * pow(max(dot(reflDir, sunDir), 0.0), 280.0) * vis * 0.88;

        // Delicate translucent reticulated swash lace & crisp breaking surf line (never solid white snow!)
        float foamCells = ridge2(q * 1.45 + vec2(0.5 * sin(ph), 0.5 * cos(ph)));
        float foamWeb   = fbm(q * 0.85 - vec2(0.35 * cos(ph), 0.35 * sin(ph)));
        // Crisp narrow leading lip of the active swash tongue (depth 0.02..0.24 m)
        float swashLip  = exp(-sq((depth - 0.11) / 0.12)) * band(0.32, 0.70, foamWeb + 0.24 * swashPulse);
        // Translucent lacy foam trails behind the swash lip (depth 0.15..0.95 m)
        float swashLace = (1.0 - band(0.18, 1.05, depth)) * pow(sat(foamCells), 2.2) *
                          band(0.38, 0.74, foamWeb + 0.18 * sin(swashPhase)) * 0.72;
        // Thin curling offshore breaker line (depth ~0.75 m)
        float breaker   = exp(-sq((depth - 0.78) / 0.26)) * band(0.45, 0.76, foamWeb + 0.28 * sin(swashPhase));
        float foamMask  = sat(swashLip * 0.88 + swashLace * 0.65 + breaker * 0.82);

        vec3 foamCol = vec3(0.86, 0.90, 0.93) * (skyAmb * 0.68 + sunCol * 0.40 * vis);
        waterCol = mix(waterCol, foamCol, foamMask);

        col = mix(col, waterCol, band(0.0, 0.055, depth));
      }

      // Cool maritime atmospheric depth
      float haze = 1.0 - exp(-t / HAZE);
      float lowMist = (1.0 - band(-1.0, 16.0, p.y)) * (1.0 - exp(-t / 520.0)) * 0.22;
      vec3 fogCol = mix(vec3(0.48, 0.60, 0.70), skyColor(vec3(rd.x, 0.04, rd.z), sunDir, sunCol) * 0.88, 0.58);
      col = mix(col, fogCol, sat(haze + lowMist));
    }
  } else if (rd.y < 0.0 && uDebug == 0) {
    float openT = (seaDatum() - eye.y) / rd.y;
    float fres = 0.025 + 0.90 * pow(1.0 - sat(-rd.y), 5.0);
    vec3 deepSea = mix(vec3(0.011, 0.050, 0.088), skyColor(reflect(rd, vec3(0.0, 1.0, 0.0)), sunDir, sunCol), fres);
    vec3 fogCol = skyColor(vec3(rd.x, 0.035, rd.z), sunDir, sunCol) * 0.88;
    col = mix(deepSea, fogCol, 1.0 - exp(-openT / HAZE));
  }

  if (uDebug == 0) {
    col = aces(col * 1.08);
  }
  col = pow(max(col, 0.0), vec3(1.0 / 2.2));

  if (uLightMode == 1 && uDebug == 0) {
    float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = vec3(lum);
  }

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
