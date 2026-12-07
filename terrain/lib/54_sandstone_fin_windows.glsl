#version 300 es
// Credits:
// Hash without Sine adapted from David Hoskins (MIT, https://www.shadertoy.com/view/4djSRW).
// Polynomial smin/smax and tetrahedral SDF normals adapted from Inigo Quilez (MIT, https://iquilezles.org/).
// ACES fitted RRT/ODT transform by Stephen Hill, Baking Lab (MIT, https://github.com/TheRealMJP/BakingLab).
// Sandstone fin maze SDF, inclined resistant bedding relief, through-going arch window CSG,
// dual-sided SDF thickness probe, and diagnostics are original derivations.
precision highp float;
precision highp int;

// Bare sandstone fin maze: parallel tectonic-joint fins, inclined resistant sandstone beds,
// breached fins with true 3D through-going arch windows, thickness-sensitive shading,
// and dual-sided silhouettes.
// World coordinates in metres; +Y up. See terrain/README.md.
uniform vec2 uResolution;
uniform float uTime;      // elapsed seconds (3.0s seamless atmospheric loop; hero sampled at t = 1.2)
uniform float uOpen;      // 0.0 = dry desert sandstone; > 0.5 = post-storm damp sandstone sheen
uniform int uLightMode;   // 0 = Hero, 1 = Neutral Grayscale (R==G==B), 2 = Grazing, 3 = Backlit
uniform int uCamMode;     // 0 = Hero framing, 1 = Macro close-up of breached arch window & inclined beds
uniform int uView;        // 0 = Hero, 1 = Close, 2 = Reverse (opposite-side silhouettes through windows)
uniform int uLight;       // 0 = Default sun, 1 = High midday sun, 2 = Low raking alternate sun
uniform int uDebug;       // 0 = Beauty, 1 = Local fin thickness + inclined beds + arch rims, 2 = Dual-sided face/landform map
uniform float uSlide;     // lateral camera translation in metres
uniform bool uReference;  // finer primary traversal & near-field bedding precision
uniform vec3 uEye, uTarget;
out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

const float FAR  = 660.0;
const float HAZE = 460.0;

// Fin coordinate basis: parallel tectonic joints striking WSW-ENE (~16 deg off X), stacked along ~Z
const float FIN_ANG = 0.28;
const vec2 FIN_ALONG = vec2( cos(FIN_ANG),  sin(FIN_ANG));
const vec2 FIN_PERP  = vec2(-sin(FIN_ANG),  cos(FIN_ANG));
const float FIN_SPACING = 15.8;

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
  p = R2 * p * 2.04 + vec2(11.3, -7.8);
  s += 0.28 * vnoise(p);
  p = R2 * p * 2.06 + vec2(-6.1, 13.2);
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

float finWarpU(float v) {
  return 1.55 * sin(v * 0.036 + 0.4) + 0.65 * cos(v * 0.078 - 1.1);
}

vec2 toFinUV(vec2 xz) {
  float v = dot(xz, FIN_ALONG);
  float u = dot(xz, FIN_PERP) + finWarpU(v);
  return vec2(u, v);
}

vec3 finToWorld(float u, float v, float y) {
  float uRaw = u - finWarpU(v);
  vec2 xz = uRaw * FIN_PERP + v * FIN_ALONG;
  return vec3(xz.x, y, xz.y);
}

// ============================================================================
// Stratigraphic Bedding: Inclined Entrada/Navajo Resistant Sandstone Beds (~14 deg dip)
// Authentic thick-vs-thin sedimentary units instead of uniform periodic stripes
// ============================================================================
float strataCoord(vec3 p) {
  float tilt = 0.23 * p.x + 0.085 * p.z;
  float warp = 1.40 * sin(p.x * 0.028 + 0.4) + 0.90 * cos(p.z * 0.024 - 0.6);
  return p.y - tilt + warp;
}

float resistantBedRelief(float bz, vec2 xz) {
  // Asymmetric geological bed packages: thick massive sandstone cliff units separated by
  // recessed mudstone/shale partings and bold projecting resistant caprock ledges!
  float r = 0.0;
  // Thick-unit modulation (non-periodic sedimentary rhythm)
  r += 0.36 * sin(bz * 0.44 + 0.5) + 0.24 * sin(bz * 1.12 - 0.7);
  // Distinct resistant ledges at irregular stratigraphic horizons
  r += 0.56 * exp(-sq((bz - 13.8) / 1.15)); // strong resistant caprock lintel bed!
  r += 0.48 * exp(-sq((bz -  4.2) / 1.05)); // lower resistant slickrock bench
  r += 0.44 * exp(-sq((bz - 21.5) / 1.10)); // upper tower cap bed
  // Soft recessive Dewey Bridge mudstone undercuts (drive arch breach initiation!)
  r -= 0.48 * exp(-sq((bz -  8.6) / 0.85));
  r -= 0.38 * exp(-sq((bz - 17.6) / 0.75));
  // Subtle eolian cross-bedding sandstone ribs
  float crossPhase = bz * 3.8 + 0.75 * sin(xz.x * 0.22 + xz.y * 0.18);
  r += 0.065 * sin(crossPhase);
  return r;
}

// Smooth wind-rippled desert sand floor, flat angular sandstone talus slabs & distant mesas
float desertFloor(vec2 xz, out float mesaWeight) {
  float r = length(xz);
  float dunes = 0.78 * fbm3(xz * 0.035 + vec2(2.1, -3.4))
              + 0.22 * sin(xz.x * 0.14 + xz.y * 0.10)
              + 0.24 * fbm3(xz * 0.11 - vec2(4.2, 1.7));

  // Subtle flat-topped weathered slickrock ledges emerging through corridor sand (zero pointy humps!)
  float slick = band(0.56, 0.68, fbm3(xz * 0.095 + vec2(-2.3, 5.1))) * 0.42 * (1.0 - band(38.0, 68.0, r));
  float base = 0.25 + dunes + slick;

  // Distant terraced Colorado Plateau sandstone mesas & buttes (r > 94m)
  float mMask = band(94.0, 175.0, r);
  float rawM = fbm3(xz * 0.0068 + vec2(4.8, -2.3));
  float tier1 = band(0.35, 0.46, rawM) * 28.0;
  float tier2 = band(0.53, 0.63, rawM) * 32.0;
  float tier3 = band(0.69, 0.77, rawM) * 20.0;
  float corridorOpen = 1.0 - 0.48 * exp(-sq(xz.x / 120.0));
  float mesaH = mMask * (tier1 + tier2 + tier3) * (0.48 + 0.52 * corridorOpen);
  mesaWeight = sat(mMask * band(4.0, 22.0, mesaH));
  return base + mesaH;
}

// Natural eroded sandstone arch vault opening SDF (negative INSIDE open through-going window)
float archVaultSDF(float v, float y, float vCenter, float yCenter, float halfW, float halfH, float skew) {
  float dv = (v - vCenter) / max(halfW, 0.5);
  float dy = (y - yCenter) / max(halfH, 0.5);
  float archTaper = 1.0 - 0.26 * band(-0.30, 0.85, dy) + skew * dy * 0.18;
  float dvScaled = dv / max(archTaper, 0.50);
  float p = (dy < 0.0) ? 2.45 : 2.05;
  float qx = pow(max(abs(dvScaled), 1e-5), p);
  float qy = pow(max(abs(dy), 1e-5), p);
  float distNorm = pow(qx + qy, 1.0 / p) - 1.0;
  return distNorm * min(halfW, halfH);
}

// Evaluate parallel breached sandstone fin at track index k
float evalFin(vec3 p, vec2 uv, float k,
              out float finThickEst, out float archRimProx, out float sideSign) {
  float uCenter = k * FIN_SPACING;
  float du = uv.x - uCenter;
  float v = uv.y;
  sideSign = (du >= 0.0) ? 1.0 : -1.0;

  float mazeFade = 1.0 - band(68.0, 92.0, abs(v));
  if (k < -2.5 || k > 4.5 || mazeFade < 0.01) {
    finThickEst = 6.0;
    archRimProx = 0.0;
    return 1e5;
  }

  float seed = hash11(k * 13.7 + 4.3);
  float seed2 = hash11(k * 29.1 - 8.7);

  float maxPossibleHalfW = 4.6;
  if (abs(du) > maxPossibleHalfW + 9.5) {
    finThickEst = 6.0;
    archRimProx = 0.0;
    return abs(du) - maxPossibleHalfW;
  }

  float baseH = 18.8 + 5.5 * sin(v * 0.062 + seed * TAU)
              + 3.6 * cos(v * 0.135 - seed2 * TAU)
              + 3.0 * (fbm3(vec2(v * 0.048, k * 3.7)) - 0.5);

  if (abs(k - 0.0) < 0.5) {
    // Hero Fin (k = 0): soaring sculpted twin sandstone spires flanking a lean natural arch bridge (y~15.5m)
    // and breached side saddles so bright desert sky frames the jagged fin maze silhouette!
    baseH = 15.6 + 8.4 * exp(-sq((v + 12.8) / 5.4))
          + 8.2 * exp(-sq((v - 10.6) / 5.8))
          - 0.8 * exp(-sq((v + 0.5) / 5.0))
          - 4.5 * exp(-sq((v - 20.5) / 5.5))
          + 1.8 * sin(v * 0.13 + 0.4);
  } else if (abs(k + 1.0) < 0.5) {
    // Foreground Gateway Fin (k = -1): wide central breach framing dramatic foreground sandstone buttresses
    float gapCenter = exp(-sq((v + 2.5) / 11.4));
    baseH = 21.0 - 23.5 * gapCenter + 3.0 * sin(v * 0.10 + 1.2);
  } else if (abs(k - 1.0) < 0.5) {
    // Secondary Fin (k = +1): rises boldly behind the hero arch with its own sunlit through-window
    baseH = 19.8 + 6.5 * exp(-sq((v - 2.2) / 8.5))
          + 4.2 * sin(v * 0.088 - 0.6);
  } else if (abs(k - 2.0) < 0.5) {
    // Tertiary Fin (k = +2): distant breached blade visible through both aligned windows
    baseH = 21.5 + 6.0 * cos(v * 0.072 + 0.9);
  }

  baseH *= mazeFade;
  if (baseH < 0.5) {
    finThickEst = 6.0;
    archRimProx = 0.0;
    return 1e5;
  }

  float bz = strataCoord(p);
  float bedDisp = resistantBedRelief(bz, p.xz);

  float hFrac = sat(p.y / max(baseH, 4.0));
  float taper = mix(2.85, 0.72, pow(max(hFrac, 1e-5), 0.70));
  if (abs(k - 0.0) < 0.5) {
    taper *= mix(0.76, 0.94, band(4.0, 18.0, abs(v + 0.8)));
  }
  float alongMod = 0.84 + 0.34 * fbm3(vec2(v * 0.085 + k * 5.1, p.y * 0.042));
  // Crisp vertical tectonic fracture clefts scoring the sandstone fin walls
  float jointCrack = -0.28 * (1.0 - band(0.0, 0.22, abs(fract(v * 0.115 + seed) - 0.5)));
  float halfW = max(0.28, taper * alongMod + bedDisp + jointCrack);

  float rockRough = 0.15 * (fbm3(vec2(v * 0.45 + du * 0.32, bz * 0.55)) - 0.5);

  float dSide = abs(du) - halfW + rockRough;
  float dTop  = p.y - baseH + 0.34 * bedDisp + rockRough;
  float dFin  = smax(dSide, dTop, 0.68);

  // ==========================================================================
  // True 3D Through-Going Arch Windows
  // ==========================================================================
  float dArch = 1e5;
  float archRough = 0.18 * resistantBedRelief(bz, p.xz)
                  + 0.22 * (fbm3(vec2(v * 0.40, p.y * 0.45 + k * 7.3)) - 0.5);

  if (abs(k - 0.0) < 0.5) {
    // Hero Primary Arch Window: sweeping 11.8m x 8.8m natural through-window leaving a dramatic ~2.5-3.5m arch bridge!
    float a1 = archVaultSDF(v, p.y, -0.8, 8.6, 5.9, 4.5, 0.42) + archRough;
    float a2 = archVaultSDF(v, p.y, 12.2, 10.2, 3.6, 3.2, -0.32) + archRough;
    float a3 = archVaultSDF(v, p.y, -16.5, 9.0, 3.8, 3.3, 0.30) + archRough;
    dArch = min(a1, min(a2, a3));
  } else if (abs(k - 1.0) < 0.5) {
    // Secondary Fin (k = +1) aligned through-window
    float a1 = archVaultSDF(v, p.y, 1.8, 9.4, 5.4, 4.2, -0.36) + archRough;
    float a2 = archVaultSDF(v, p.y, -12.0, 8.8, 4.2, 3.4, 0.38) + archRough;
    float a3 = archVaultSDF(v, p.y, 16.0, 10.6, 3.7, 3.1, -0.25) + archRough;
    dArch = min(a1, min(a2, a3));
  } else if (abs(k - 2.0) < 0.5) {
    float a1 = archVaultSDF(v, p.y, 4.2, 10.6, 5.6, 4.3, 0.32) + archRough;
    float a2 = archVaultSDF(v, p.y, -9.5, 9.5, 4.4, 3.6, -0.30) + archRough;
    dArch = min(a1, a2);
  } else if (abs(k + 1.0) < 0.5) {
    float a1 = archVaultSDF(v, p.y, 15.0, 8.8, 3.6, 3.1, 0.25) + archRough;
    float a2 = archVaultSDF(v, p.y, -19.0, 9.0, 3.8, 3.3, -0.35) + archRough;
    dArch = min(a1, a2);
  } else {
    float cellV = floor((v + seed * 14.0) / 22.0);
    float vArch = (cellV + 0.5) * 22.0 - seed * 14.0 + (hash12(vec2(cellV, k)) - 0.5) * 5.0;
    float yArch = 8.4 + 4.2 * hash12(vec2(cellV + 3.1, k * 2.3));
    float wArch = 3.4 + 2.2 * hash12(vec2(cellV - 1.7, k * 4.1));
    float hArch = 2.9 + 1.8 * hash12(vec2(cellV + 7.4, k * 1.9));
    dArch = archVaultSDF(v, p.y, vArch, yArch, wArch, hArch, (seed2 - 0.5) * 0.6) + archRough;
  }

  float dBreached = smax(dFin, -dArch, 0.45);

  float archRim = 1.0 - band(0.0, 2.2, max(dArch, 0.0));
  float crestThin = band(0.65, 0.98, hFrac);
  finThickEst = max(0.26, 2.0 * halfW * (1.0 - 0.46 * archRim) * (1.0 - 0.32 * crestThin));
  archRimProx = archRim;

  return dBreached;
}

struct HitMeta {
  float matType;
  float finId;
  float sideSign;
  float thickEst;
  float archRim;
  float strataZ;
};

float mapScene(vec3 p, bool needMeta, out HitMeta meta) {
  meta.matType = 1.0;
  meta.finId = 0.0;
  meta.sideSign = 0.0;
  meta.thickEst = 8.0;
  meta.archRim = 0.0;
  meta.strataZ = strataCoord(p);

  float mesaW = 0.0;
  float floorH = desertFloor(p.xz, mesaW);
  float dFloor = (p.y - floorH) * 0.72;

  if (dot(p.xz, p.xz) > 98.0 * 98.0) {
    if (needMeta) meta.matType = (mesaW > 0.25) ? 2.0 : 1.0;
    return dFloor;
  }

  vec2 uv = toFinUV(p.xz);
  float kCenter = floor(uv.x / FIN_SPACING + 0.5);

  float dFins = 1e5;
  float winK = kCenter;
  float winThick = 6.0;
  float winArch = 0.0;
  float winSide = 1.0;

  for (int i = -1; i <= 1; i++) {
    float k = kCenter + float(i);
    float th, ar, ss;
    float df = evalFin(p, uv, k, th, ar, ss);
    if (df < dFins) {
      dFins = df;
      winK = k;
      winThick = th;
      winArch = ar;
      winSide = ss;
    }
  }

  float dCombined = smin(dFins, dFloor, 0.68);

  if (needMeta) {
    if (dFins < dFloor + 0.35) {
      meta.matType = 0.0;
      meta.finId = winK;
      meta.sideSign = winSide;
      meta.thickEst = winThick;
      meta.archRim = winArch;
    } else {
      meta.matType = (mesaW > 0.25) ? 2.0 : 1.0;
      meta.thickEst = 8.0;
    }
  }
  return dCombined;
}

float mapDist(vec3 p) {
  HitMeta dummy;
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

// Direct 3D SDF thickness probe along inward normal -N (metres)
float probeWallThickness(vec3 p, vec3 N, float structuralEst) {
  float solidAccum = 0.0;
  const float depths[4] = float[4](0.50, 1.30, 2.50, 4.10);
  const float weights[4] = float[4](0.75, 1.00, 1.35, 1.80);
  for (int i = 0; i < 4; i++) {
    float dIn = mapDist(p - N * depths[i]);
    float occ = 1.0 - band(-0.12, 0.28, dIn);
    solidAccum += occ * weights[i];
  }
  return mix(structuralEst, solidAccum, 0.62);
}

// ============================================================================
// Seamless 3.0s High-Desert Sky
// ============================================================================
vec3 skyColor(vec3 v, vec3 sun, float phase, bool neutral) {
  float y = max(0.002, v.y);
  float s = max(dot(v, sun), 0.0);

  vec3 zenith  = vec3(0.052, 0.195, 0.55);
  vec3 horizon = mix(vec3(0.68, 0.72, 0.79), vec3(0.95, 0.74, 0.50), pow(max(s, 1e-6), 2.4));
  vec3 col = mix(horizon, zenith, pow(max(sat(y), 1e-6), 0.45));
  col += vec3(0.42, 0.26, 0.11) * pow(max(s, 1e-6), 6.5) * (1.0 - 0.55 * sat(y));

  float ang = TAU * phase;
  vec2 drift = vec2(cos(ang) * 0.48, sin(ang) * 0.34);
  vec2 q = v.xz / (y + 0.065);
  q = R2 * q * vec2(0.55, 1.65) + vec2(9.0, -4.0) + drift;
  float c0 = fbm4(q * 0.62);
  float c1 = fbm3(q * 2.1 - drift * 1.2);
  float cloud = 0.70 * c0 + 0.30 * c1;
  float vapor = band(0.49, 0.75, cloud) * band(0.015, 0.18, y);

  vec3 cCol = mix(vec3(0.66, 0.64, 0.66), vec3(1.14, 1.03, 0.88),
                  band(0.48, 0.72, cloud) * (0.50 + 0.50 * pow(max(s, 1e-6), 2.0)));
  col = mix(col, cCol, vapor * 0.74);

  float sunGain = neutral ? 0.18 : 1.0;
  col += sunGain * (vec3(0.46, 0.31, 0.14) * pow(max(s, 1e-6), 24.0)
                  + vec3(1.25, 1.05, 0.74) * band(0.9993, 0.99992, s));
  return col;
}

float cloudDapple(vec2 xz, float phase) {
  float ang = TAU * phase;
  vec2 p = xz * 0.018 + vec2(cos(ang) * 0.55, sin(ang) * 0.42);
  float c = fbm3(p) * 0.65 + 0.35 * sin(xz.x * 0.032 + cos(ang) * 1.15 - xz.y * 0.025);
  return 0.80 + 0.28 * band(0.28, 0.78, c);
}

vec3 thicknessPalette(float thMetres) {
  float t = sat((thMetres - 0.35) / 4.4);
  vec3 thinC = vec3(0.98, 0.92, 0.42);
  vec3 midC  = vec3(0.92, 0.38, 0.24);
  vec3 deepC = vec3(0.20, 0.18, 0.58);
  return (t < 0.45) ? mix(thinC, midC, t / 0.45) : mix(midC, deepC, (t - 0.45) / 0.55);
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

  vec3 eye, look;
  if (uView == 1 || (uView == 0 && uCamMode == 1)) {
    eye  = finToWorld( -9.8, -5.0,  8.4);
    look = finToWorld(  4.5,  0.4,  9.8);
  } else if (uView == 2) {
    eye  = finToWorld( 24.4,  6.2,  8.8);
    look = finToWorld( -5.0, -2.0,  9.6);
  } else {
    eye  = finToWorld(-24.2, -5.2,  7.4);
    look = finToWorld(  4.5,  0.6, 10.6);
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
  float fovScale = (uCamMode == 1 && uView == 0) ? 0.48 : 0.60;
  vec3 rd = normalize(fwd + fovScale * (uv.x * right + uv.y * up));

  // Hero sun rakes obliquely from front-left across the inclined sandstone beds & fires sunbeams
  // right through the arch windows onto the secondary fin behind!
  int lightMode = uLightMode;
  bool neutral = (lightMode == 1);
  vec3 sun;
  if (lightMode == 2) {
    sun = normalize(vec3(0.93, 0.17, -0.32));
  } else if (lightMode == 3) {
    sun = normalize(vec3(0.20, 0.24, 0.95));
  } else if (lightMode == 1) {
    sun = normalize(vec3(-0.72, 0.50, -0.48));
  } else {
    if (uLight == 1)      sun = normalize(vec3( 0.24, 0.88, -0.41));
    else if (uLight == 2) sun = normalize(vec3( 0.91, 0.19,  0.37));
    else                  sun = normalize(vec3(-0.82, 0.42, -0.38) + vec3(0.055 * sin(ang), 0.022 * (1.0 - cos(ang)), 0.042 * (1.0 - cos(ang))));
  }

  float t = 0.0;
  float lo = 0.0;
  bool hit = false;
  int steps = 0;
  float ceiling = 84.0;
  if (eye.y > ceiling && rd.y >= 0.0) {
    t = FAR + 1.0;
  } else if (eye.y > ceiling && rd.y < 0.0) {
    t = (ceiling - eye.y) / rd.y;
  }

  int maxSteps = uReference ? 260 : 185;
  float stepMul = uReference ? 0.48 : 0.68;

  for (int i = 0; i < 260; i++) {
    steps = i;
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * rd;
    if (p.y > ceiling + 0.2 && rd.y >= 0.0) {
      t = FAR + 1.0;
      break;
    }
    float d = mapDist(p);
    float hitEps = max(0.004, t * (uReference ? 0.00045 : 0.00085));
    if (d <= hitEps) {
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
    t += max(minStep, min(d * stepMul, max(0.36, t * 0.085)));
  }

  vec3 color = skyColor(rd, sun, phase, neutral);

  if (hit) {
    vec3 p = eye + t * rd;
    float footprint = max(0.0003, t / max(1.0, uResolution.y));
    HitMeta meta;
    mapScene(p, true, meta);

    float normEps = max(0.007, footprint * (uReference ? 0.65 : 1.10));
    vec3 N = calcNormal(p, normEps);

    float localThick = (meta.matType < 0.5)
                     ? probeWallThickness(p, N, meta.thickEst)
                     : 8.0;
    float thinness = sat(1.0 - (localThick - 0.50) / 3.3);

    float fade1 = 1.0 - band(0.06, 0.48, footprint);
    float fade2 = 1.0 - band(0.015, 0.16, footprint);
    float bz = meta.strataZ;
    if (meta.matType < 0.5 || meta.matType > 1.5) {
      float crossPhase = bz * 6.8 + 1.8 * fbm3(p.xz * 0.32);
      float lamD = cos(crossPhase) * 0.13 * fade1;
      vec2 gp = vec2(dot(p.xz, FIN_ALONG) * 1.9, bz * 2.4);
      float g0 = fbm3(gp);
      float gx = fbm3(gp + vec2(0.07, 0.0)) - g0;
      float gy = fbm3(gp + vec2(0.0, 0.07)) - g0;
      N = normalize(N + vec3(gx * 0.30 * fade1, lamD + gy * 0.28 * fade1, -gx * 0.16 * fade1));
    } else {
      float ripPhase = dot(p.xz, vec2(0.85, 0.52)) * 5.8 + 2.4 * fbm3(p.xz * 0.35);
      float ripD = cos(ripPhase) * 0.16 * fade1;
      N = normalize(N + vec3(ripD * 0.85, 0.0, ripD * 0.52));
    }

    // Authentic Colorado Plateau thick-unit sandstone stratigraphy (Navajo orange, Wingate red, buff caprock, dark shale!)
    float unitWave = fbm3(vec2(bz * 0.19, dot(p.xz, FIN_ALONG) * 0.025))
                   + 0.16 * sin(bz * 0.52) + 0.08 * sin(bz * 1.45);
    float resistLedge = exp(-sq((bz - 13.8) / 1.15)) + 0.85 * exp(-sq((bz - 4.2) / 1.10)) + 0.80 * exp(-sq((bz - 21.5) / 1.15));
    float recessShale = exp(-sq((bz - 8.6) / 0.85)) + 0.85 * exp(-sq((bz - 17.6) / 0.78));
    float fineCross   = 0.5 + 0.5 * sin(bz * 5.6 + 2.2 * fbm3(p.xz * 0.18));

    vec3 wingateRed   = vec3(0.34, 0.10, 0.048);
    vec3 entradaCoral = vec3(0.62, 0.23, 0.098);
    vec3 navajoOchre  = vec3(0.76, 0.42, 0.21);
    vec3 buffCaprock  = vec3(0.79, 0.59, 0.38);

    vec3 finAlb = mix(wingateRed, entradaCoral, band(0.22, 0.62, unitWave));
    finAlb = mix(finAlb, navajoOchre, band(0.58, 0.90, unitWave));
    finAlb = mix(finAlb, buffCaprock, sat(resistLedge) * 0.52);
    finAlb = mix(finAlb, vec3(0.24, 0.072, 0.046), sat(recessShale) * 0.55);
    finAlb *= 0.92 + 0.14 * (fineCross - 0.5) * fade1;

    // Thickness-sensitive patina + vertical manganese desert varnish streaks on massive fin cores
    finAlb = mix(finAlb, vec3(0.80, 0.47, 0.24), thinness * 0.34);
    float steep = 1.0 - band(0.45, 0.84, N.y);
    float varnishStreak = band(0.44, 0.74, fbm3(vec2(dot(p.xz, FIN_ALONG) * 0.36, p.y * 0.032)));
    float varnishMask = steep * varnishStreak * (1.0 - 0.68 * thinness) * (1.0 - 0.65 * meta.archRim);
    finAlb = mix(finAlb, vec3(0.085, 0.062, 0.060), varnishMask * 0.60);
    finAlb = mix(finAlb, vec3(0.70, 0.46, 0.28), band(0.72, 0.94, N.y) * 0.45);

    // Corridor wind-rippled red desert sand & weathered slickrock patches
    float sandVar = fbm3(p.xz * 0.15 + vec2(3.2, -1.9));
    vec3 sandCol = mix(vec3(0.54, 0.26, 0.13), vec3(0.72, 0.44, 0.25), sandVar);
    float scree = band(0.42, 0.78, fbm3(p.xz * 0.95)) * (1.0 - band(1.0, 5.5, p.y));
    sandCol = mix(sandCol, vec3(0.42, 0.19, 0.095), scree * 0.34);

    vec3 albedo = (meta.matType < 0.5) ? finAlb
                : (meta.matType > 1.5) ? mix(finAlb, vec3(0.58, 0.31, 0.17), 0.35)
                                       : sandCol;
    float fineG = fbm3(p.xz * 4.2 + vec2(p.y * 2.4, 0.0));
    albedo *= 0.89 + 0.20 * (fineG - 0.5) * fade2;

    float wet = sat(uOpen);
    albedo *= mix(1.0, 0.66, wet);

    // Soft raymarched shadows passing straight through the arch windows! (prompt.md H.4)
    float vis = 1.0;
    float shT = 0.10;
    vec3 shOrigin = p + N * 0.06;
    float shK = (lightMode == 2) ? 10.0 : 7.5;
    for (int i = 0; i < 46; i++) {
      float h = mapDist(shOrigin + sun * shT);
      if (h <= 0.002) {
        vis = 0.0;
        break;
      }
      vis = min(vis, shK * h / shT);
      if (vis < 0.005 || shT > 95.0) break;
      shT += clamp(h * 0.65, 0.06 + 0.025 * shT, 0.75 + 0.18 * shT);
    }
    vis = sat(vis);

    // 3-tap consistent SDF cavity AO
    float ao = 0.0;
    float aoScale = 1.0;
    for (int i = 1; i <= 3; i++) {
      float da = 0.24 * float(i) * float(i);
      ao += (da - mapDist(p + N * da)) * aoScale;
      aoScale *= 0.50;
    }
    ao = sat(1.0 - ao * 0.56);

    float dapple = (lightMode == 1) ? 1.0 : cloudDapple(p.xz, phase);
    float nd = max(dot(N, sun), 0.0);
    vec3 sunCol = neutral          ? vec3(1.68)
                : (lightMode == 2) ? vec3(2.80, 1.52, 0.74)
                : (lightMode == 3) ? vec3(2.60, 1.50, 0.82)
                : (uLight == 1)    ? vec3(1.98, 1.88, 1.72)
                                   : vec3(2.42, 1.70, 1.02);
    vec3 skyAmb = neutral ? vec3(0.34) : vec3(0.18, 0.31, 0.56);
    vec3 bounceCol = neutral ? vec3(0.24) : vec3(0.56, 0.22, 0.085);

    vec3 illum = skyAmb * (0.36 + 0.64 * N.y) * ao
               + bounceCol * (0.58 - 0.42 * N.y) * (0.50 + 0.50 * ao)
               + sunCol * nd * vis * dapple;

    // Thickness-sensitive warm rim/edge radiance on thin breached arch bridges & blade crests
    float backAlign = pow(max(sat(dot(rd, sun) * 0.55 + 0.45), 1e-6), 2.2);
    float viewRim = pow(max(1.0 - max(dot(N, -rd), 0.0), 1e-6), 2.3);
    float wrapSun = sat(dot(N, sun) * 0.45 + 0.55);
    float thinGlow = thinness * (0.35 + 0.65 * meta.archRim)
                   * (0.45 * viewRim + 0.55 * backAlign * wrapSun)
                   * (lightMode == 3 ? 1.48 : 0.72);
    vec3 thinScatterCol = neutral ? vec3(0.32) : vec3(0.96, 0.39, 0.14);

    vec3 H = normalize(sun - rd);
    float specPow = mix(18.0, 44.0, wet);
    float spec = pow(max(dot(N, H), 0.0), specPow) * vis * nd * dapple * mix(0.09, 0.48, wet);

    color = albedo * illum + thinScatterCol * thinGlow * (0.35 + 0.65 * dapple) + sunCol * spec;

    float haze = 1.0 - exp(-t / HAZE);
    vec3 fogCol = mix(vec3(0.72, 0.56, 0.46), skyColor(vec3(rd.x, 0.04, rd.z), sun, phase, neutral) * 0.90, 0.55);
    color = mix(color, fogCol, haze);

    // Diagnostics
    if (uDebug == 1) {
      float shade = 0.50 + 0.50 * sat(0.35 + 0.65 * dot(N, sun));
      vec3 thCol = thicknessPalette(localThick);
      if (meta.matType > 0.5) {
        thCol = mix(vec3(0.24, 0.28, 0.34), vec3(0.16, 0.22, 0.32), band(0.5, 1.5, meta.matType));
      }
      float bedLine = 1.0 - band(0.0, 0.10, abs(fract(bz * 0.45) - 0.5));
      thCol = mix(thCol, vec3(0.98, 0.98, 1.0), bedLine * 0.38 * (meta.matType < 0.5 ? 1.0 : 0.15));
      thCol = mix(thCol, vec3(0.15, 0.95, 0.98), meta.archRim * 0.55 * (meta.matType < 0.5 ? 1.0 : 0.0));
      color = thCol * shade;
    } else if (uDebug == 2) {
      vec3 posSide = vec3(0.92, 0.44, 0.20);
      vec3 negSide = vec3(0.18, 0.62, 0.88);
      vec3 soffitC = vec3(0.98, 0.86, 0.24);
      vec3 floorC  = vec3(0.24, 0.58, 0.50);
      vec3 mesaC   = vec3(0.46, 0.34, 0.72);
      vec3 zone = (meta.sideSign > 0.0) ? posSide : negSide;
      zone *= 0.84 + 0.26 * mod(abs(meta.finId), 2.0);
      zone = mix(zone, soffitC, band(0.45, 0.85, meta.archRim));
      if (meta.matType > 0.5 && meta.matType < 1.5) zone = floorC;
      else if (meta.matType >= 1.5) zone = mesaC;
      float contour = 1.0 - band(0.0, 0.07, abs(fract(p.y * 0.4) - 0.5));
      float shade = 0.45 + 0.55 * sat(dot(N, normalize(vec3(-0.6, 0.7, 0.4))) * 0.5 + 0.5);
      color = mix(zone * shade, vec3(0.96, 0.98, 1.0), contour * 0.30);
    }
  } else if (uDebug == 1 || uDebug == 2) {
    color = vec3(0.07, 0.09, 0.13);
  }

  if (uDebug == 0) {
    color = aces(color * 1.04);
  }

  vec3 outCol = pow(max(color, 0.0), vec3(1.0 / 2.2));
  if (neutral) {
    float l = dot(outCol, vec3(0.2126, 0.7152, 0.0722));
    outCol = vec3(l);
  }
  fragColor = vec4(outCol, 1.0);
}
