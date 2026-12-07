#version 300 es
// Study 42: Post-Fire Snag Woodland on Ash Terraces — World-Anchored Crossed Alpha-Tested Silhouette Planes
// Hash functions adapted from David Hoskins, Hash without Sine (MIT): https://www.shadertoy.com/view/4djSRW
// ACES fitted transform by Stephen Hill, Baking Lab (MIT): https://github.com/TheRealMJP/BakingLab
// Procedural shader-time analog of alpha-tested cross-card foliage/snag proxies; no baked textures or hardware instancing.
precision highp float;
precision highp int;

// World coordinates in metres; +Y up.
// Uniforms:
//   uResolution : viewport pixels (standalone hero renders when only uResolution is set)
//   uTime       : seconds; seamless 3.0s loop (twig tremor, drifting ash wisps, veil clouds; hero at t=1.2)
//   uOpen       : >0.5 splits screen left=world-anchored cross-cards / right=3D charred stem reference
//   uView       : 0=hero ash terrace draw, 1=close-up charred stem & cross-card detail, 2=reverse look-back
//   uCamMode    : 1=close-up when uView==0
//   uLight      : 0=low amber late-day mountain sun, 1=high daylight, 2=low grazing side light
//   uLightMode  : 0=default, 1=strict neutral grayscale (R==G==B), 2=grazing, 3=backlit
//   uDebug      : 0=beauty,
//                 1=cross-card mechanism (Plane 0=red, Plane 1=green, Plane 2=blue, 3D near stem=gold, card bounds & grazing fade),
//                 2=placement & landform (ash/riser/char strata contours, DDA grid, root markers, 3D-vs-crosscard LOD ring)
//   uSlide      : lateral camera translation in metres
//   uReference  : !=0 upgrades mid-field snags to 3D analytical stems & finer terrain traversal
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
const float FAR = 650.0;
const float SLOPE = 2.6;
const float HAZE = 320.0;
const float CELL = 5.4;
const float STEM_REF_DIST = 19.5;

const vec3 EYE = vec3(-1.2, 2.25, -4.5);
const vec3 LOOK = vec3(2.8, 2.75, 28.0);
const vec3 CLOSE_EYE = vec3(-0.6, 1.80, 3.6);
const vec3 CLOSE_LOOK = vec3(-4.2, 2.70, 9.8);
const vec3 REV_EYE = vec3(6.2, 4.2, 49.0);
const vec3 REV_LOOK = vec3(-1.5, 2.6, 10.0);

const vec3 SUN_HERO = vec3(-0.74, 0.30, 0.60);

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
float ridge2(vec2 p) { return 1.0 - abs(2.0 * fbm(p) - 1.0); }

float terraceStep(float h, float stepH, float sharpness) {
  float k = h / stepH;
  float f = floor(k);
  float r = k - f;
  float s = smoothstep(0.5 - sharpness, 0.5 + sharpness, r);
  return (f + s) * stepH;
}

// Post-fire ash-draped volcanic hillside with stepped erosional ash terraces & rain-rill gully
float gullyCenterX(float z) {
  return 2.5 + 7.2 * sin(z * 0.038 + 0.3) + 3.2 * sin(z * 0.085 - 1.0);
}

float height(vec2 p) {
  float gx = p.x - gullyCenterX(p.y);
  // Shallow sinuous erosional ash draw flanked by stepped terraced slopes
  float draw = 2.4 * (1.0 - exp(-sq(gx) * 0.0085));
  float hillSlope = 0.068 * clamp(p.y, -20.0, 115.0) + 0.032 * abs(gx)
                    + 3.2 * fbm(p * 0.024 + vec2(2.1, 5.4));
  float rawH = draw + hillSlope;
  // Stepped ash & pumice erosional benches (stronger on flanking slopes, washed softer inside rill draw)
  float benchStrength = 0.62 * band(2.5, 16.0, abs(gx)) + 0.28;
  float tiered = mix(rawH, terraceStep(rawH, 1.45, 0.26), benchStrength);

  // Post-fire stormwater erosion rills cutting down across ash terraces
  float rillField = ridge2(vec2(gx * 0.24 + 0.8 * fbm(p * 0.09), p.y * 0.055));
  float rills = -0.34 * sq(sat(rillField - 0.52) / 0.48) * band(0.0, 18.0, abs(gx) + 6.0);

  // Subtle ash hummocks, charred root-mound pillows & pumice micro-undulation
  float hummock = 0.26 * fbm(p * 0.28) + 0.07 * fbm(p * 1.15);

  // Sweeping distant burned volcanic Cascade ridges on the horizon
  float farZone = band(105.0, 245.0, p.y) + band(65.0, 175.0, abs(gx)) * 0.65;
  float mountains = 0.0;
  if (farZone > 0.001) {
    float ridgeH = 56.0 * sq(fbm(p * 0.0058 + vec2(4.1, 1.8)))
                 + 34.0 * ridge2(p * vec2(0.011, 0.0082) + 2.5);
    mountains = sat(farZone) * (12.0 + ridgeH);
  }
  return tiered + rills + hummock + mountains;
}

// Ash-terrace material: pale silver wood-ash pools, matte soot charcoal crust, scorched ochre risers & pioneer fireweed
vec3 terrainMaterial(vec3 p, vec3 N, float footprint, float tauPhase, out float rough, out float ashMaskOut) {
  vec2 q = p.xz;
  float fMacro = fbm(q * 0.14 + 3.7);
  float fMid = fbm(q * 0.62 - 2.1);
  float fFine = fbm(q * 3.4 + vec2(p.y * 0.8, 0.0));
  float gx = q.x - gullyCenterX(q.y);

  // Deep matte charcoal duff & burned pumice base
  vec3 charcoal = mix(vec3(0.055, 0.052, 0.050), vec3(0.115, 0.105, 0.096), fFine);
  // Chalky silver-white mineral wood ash pooled on flat terrace treads and inside rill bottoms
  float flatMask = band(0.76, 0.96, N.y);
  float treadPos = fract(p.y / 1.45);
  float hollowPool = band(0.42, 0.76, fMacro + 0.25 * (1.0 - band(0.0, 14.0, abs(gx))));
  float ashPool = sat((hollowPool * 0.85 + (1.0 - band(0.15, 0.55, abs(treadPos - 0.5))) * 0.35) * flatMask);
  ashPool *= band(0.32, 0.72, fMid + 0.32 * ashPool);
  vec3 paleAsh = mix(vec3(0.44, 0.43, 0.41), vec3(0.72, 0.70, 0.66), fFine * 0.75 + 0.25 * fMid);

  // Scorched warm rust-ochre volcanic mineral subsoil exposed on steep eroded terrace risers & rill cuts
  float steepRiser = 1.0 - band(0.58, 0.88, N.y);
  vec3 scorchOchre = mix(vec3(0.28, 0.15, 0.085), vec3(0.46, 0.26, 0.14), fFine);
  // Fine granular ash crust, wind-scoured ripples & crisp micro-charcoal grit (multi-scale, no blotches)
  float ashRipples = 0.5 + 0.5 * sin(q.x * 5.8 + q.y * 2.2 + 3.8 * fMid);
  paleAsh *= 0.88 + 0.16 * ashRipples + 0.14 * (fFine - 0.5);
  float fineFade = 1.0 - band(0.03, 0.28, footprint);
  float microGrit = band(0.56, 0.82, vnoise(q * 22.0 + 1.4) * vnoise(q * 48.0 - 3.7)) * fineFade;
  float ashCrust = fbm(q * 6.5 + 4.2);

  vec3 col = mix(charcoal, paleAsh, ashPool * 0.88);
  col = mix(col, scorchOchre, steepRiser * (0.65 + 0.35 * fMid));
  col = mix(col, vec3(0.06, 0.055, 0.052), (microGrit * 0.65 + band(0.62, 0.86, ashCrust) * 0.22) * ashPool);

  // Subtle first-year post-fire pioneer shoots (emerald bracken & crimson-rose fireweed in damp rill margins)
  vec2 windQ = q + 0.04 * vec2(sin(tauPhase + q.x * 0.8), cos(tauPhase + q.y * 0.7));
  float dampRill = band(14.0, 2.5, abs(gx)) * flatMask * band(0.56, 0.78, fbm(windQ * 0.45 + 9.2));
  float tuft = band(0.55, 0.82, vnoise(windQ * 4.6));
  float bloom = band(0.76, 0.90, vnoise(windQ * 7.8 + 4.3));
  vec3 shootCol = mix(vec3(0.11, 0.20, 0.075), vec3(0.52, 0.14, 0.22), bloom);
  col = mix(col, shootCol, dampRill * tuft * 0.78);

  ashMaskOut = ashPool;
  rough = mix(0.86, 0.97, ashPool);
  return col;
}

// Hazy post-fire montane sky with golden sunlit high veil clouds (exact 3.0s periodic loop)
vec3 skyColor(vec3 v, vec3 sun, float tauPhase, int lightMode) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  vec3 zenith = lightMode == 3 ? vec3(0.09, 0.14, 0.26) : vec3(0.11, 0.20, 0.38);
  vec3 horizon = lightMode == 3 ? vec3(0.92, 0.62, 0.36) : vec3(0.78, 0.70, 0.62);
  if (lightMode == 2) {
    zenith = vec3(0.08, 0.13, 0.26);
    horizon = vec3(0.88, 0.60, 0.38);
  }
  vec3 c = mix(horizon, zenith, pow(sat(y), 0.46));
  c += vec3(0.74, 0.42, 0.16) * pow(s, 4.5) * (1.0 - 0.50 * sat(y));

  vec2 q = v.xz / (y + 0.08);
  vec2 drift = vec2(0.06 * sin(tauPhase), 0.035 * cos(tauPhase));
  vec2 cq = ROT2 * q * vec2(0.58, 1.32) + vec2(22.0, 9.0) + drift;
  float cloud = 0.58 * fbm(cq * 0.65) + 0.28 * fbm(cq * 2.0 + 4.1) + 0.14 * vnoise(cq * 6.2);
  float cLit = 0.58 * fbm((cq + sun.xz * 0.11) * 0.65) + 0.28 * fbm((cq + sun.xz * 0.11) * 2.0 + 4.1);
  float veil = band(0.46, 0.74, cloud) * band(0.015, 0.19, y);
  float lit = sat(0.48 + 1.7 * (cloud - cLit) + 0.38 * s * s);
  vec3 cDark = lightMode == 3 ? vec3(0.52, 0.40, 0.36) : vec3(0.42, 0.44, 0.52);
  vec3 cLight = lightMode == 3 ? vec3(1.22, 0.84, 0.48) : vec3(1.16, 0.98, 0.78);
  c = mix(c, mix(cDark, cLight, lit), veil * 0.72);

  c += vec3(0.48, 0.28, 0.12) * pow(s, 26.0) + vec3(1.85, 1.40, 0.90) * band(0.99945, 0.99992, s);
  if (lightMode == 1) {
    float g = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = vec3(g);
  }
  return c;
}

// --- Deterministic Post-Fire Snag Phenotype ---
struct SnagSpec {
  vec3 root;
  float h;         // standing height (m)
  float width;     // max skeletal branch half-width (m)
  float trunkR;    // basal stem radius (m)
  float yaw;       // world azimuth of Plane 0
  vec2 lean;       // world-space top lean offset (m)
  float severity;  // 0=total char skeleton, 0.5=silver-checked snag, 1=fringe tree with dead russet needles
  float seed;
};

bool getSnag(vec2 id, out SnagSpec sp) {
  vec2 rand = hash22(id + vec2(11.7, 29.3));
  float seed = hash12(id + vec2(63.1, 19.7));
  vec2 root = (id + 0.16 + 0.68 * rand) * CELL;

  // Deterministic foreground hero charred snags framing the ash draw
  bool isHeroLeft = (abs(id.x + 1.0) < 0.2 && abs(id.y - 1.0) < 0.2);
  bool isHeroRight = (abs(id.x - 1.0) < 0.2 && abs(id.y - 2.0) < 0.2);
  bool isHeroMid = (abs(id.x - 0.0) < 0.2 && abs(id.y - 4.0) < 0.2);
  if (isHeroLeft) {
    root = vec2(-4.4, 9.6);
    seed = 0.86;
    rand = vec2(0.41, 0.62);
  } else if (isHeroRight) {
    root = vec2(5.4, 13.8);
    seed = 0.71;
    rand = vec2(0.73, 0.28);
  } else if (isHeroMid) {
    root = vec2(-1.4, 22.8);
    seed = 0.92;
    rand = vec2(0.26, 0.81);
  }

  // Keep camera tripods unobstructed
  if (length(root - EYE.xz) < 5.6 || length(root - REV_EYE.xz) < 5.6 || length(root - CLOSE_EYE.xz) < 3.6)
    return false;
  if (root.y < -18.0 || root.y > 148.0 || abs(root.x) > 85.0)
    return false;

  float standN = fbm(root * 0.048 + vec2(3.1, 7.2));
  float gx = abs(root.x - gullyCenterX(root.y));
  // Slightly more open along center ash wash so view corridor reads clearly into the ghost woodland
  float corridor = 0.42 + 0.58 * band(1.5, 9.0, gx);
  float prob = (0.38 + 0.48 * band(0.24, 0.68, standN)) * corridor;
  if (!isHeroLeft && !isHeroRight && !isHeroMid && hash12(id + vec2(91.3, 47.1)) > prob)
    return false;

  float baseY = height(root);
  float h = isHeroLeft ? 10.6 : (isHeroRight ? 9.4 : (isHeroMid ? 12.8 : (4.8 + 10.4 * pow(seed, 1.35))));
  float trunkR = (0.12 + 0.19 * seed) * clamp(h / 10.0, 0.65, 1.35);
  float width = clamp(h * (0.20 + 0.14 * rand.x), 1.0, 3.1);

  sp.root = vec3(root.x, baseY, root.y);
  sp.h = h;
  sp.width = width;
  sp.trunkR = trunkR;
  sp.yaw = rand.y * PI;
  sp.lean = (hash22(id + vec2(5.3, 41.2)) - 0.5) * vec2(1.3, 1.3) * (0.35 + 0.65 * seed);
  if (isHeroLeft) sp.lean = vec2(0.55, 0.18);
  // Fringe snags on outer ridges retain occasional scorched russet needle clusters
  float fringe = band(10.0, 28.0, gx) * hash12(id + vec2(14.2, 77.5));
  sp.severity = sat(0.25 + 0.55 * rand.x + 0.45 * fringe);
  sp.seed = seed;
  return true;
}

// Trunk centerline crook at normalized height v in [0, 1]
float trunkCrook(float v, float seed, float planeBias) {
  return 0.14 * sin(v * 5.2 + seed * TAU + planeBias) * v + 0.06 * sin(v * 11.5 + seed * 17.0) * v;
}

struct SnagHit {
  bool hit;
  float t;
  vec3 norm;
  vec3 albedo;
  float ao;
  int matId;       // 1=charred/silver wood, 2=scorched russet needles
  bool is3D;       // true=near analytical 3D charred stem, false=world-anchored cross-card
  int planeIdx;    // 0, 1, or 2 for cross-card plane ID
  float grazing;   // card facing factor (for debug)
  float cardEdge;  // card bounding-frame wireframe mask (for debug)
};

// --- Procedural World-Anchored Alpha-Tested Silhouette Plane Evaluator ---
// Evaluates a single world-anchored snag card at local (u in [-width, width], v in [0, 1]).
void evalSnagCard(float u, float v, int pIdx, SnagSpec sp, float tauPhase, float pxFoot,
                  out float alpha, out vec3 albedo, out float ao, out int matId, out float cylU, out float barkCrack) {
  alpha = 0.0;
  albedo = vec3(0.06);
  ao = 1.0;
  matId = 1;
  cylU = 0.0;
  barkCrack = 0.0;

  if (v < -0.02 || v > 1.02 || abs(u) > sp.width) return;

  float pSeed = sp.seed + float(pIdx) * 0.371;
  float h = sp.h;
  float aa = max(0.014, pxFoot * 1.15);

  // 1. Crooked tapered charred stem with root buttress flare & jagged snapped splinter top
  float cx = trunkCrook(v, sp.seed, float(pIdx) * 1.1);
  float rootFlare = 1.0 + 0.65 * exp(-v * 11.0);
  // Broken top taper: snaps abruptly near v = 0.82..0.98 with splinter notch
  float breakH = 0.84 + 0.14 * hash12(vec2(sp.seed * 19.0, 3.7));
  float topTaper = 1.0 - 0.72 * pow(sat(v / breakH), 0.85);
  float rStem = sp.trunkR * rootFlare * topTaper * (0.90 + 0.18 * vnoise(vec2(v * 14.0, pSeed * 9.0)));
  // Splintered jagged break cap
  float capCut = (v - breakH) * h - 0.25 * (vnoise(vec2(u * 12.0, pSeed * 13.0)) - 0.35);
  float dStem = max(abs(u - cx) - rStem, capCut);

  float dBest = dStem;
  float uLocal = (u - cx) / max(rStem, 0.015);
  bool hitNeedle = false;
  float branchHeightV = v;

  // 2. Whorled skeletal fire-hardened branches (asymmetric per planeIdx for full 3D crossed volume!)
  float sway = 0.045 * sin(tauPhase + sp.root.x * 0.23 + sp.root.z * 0.19 + float(pIdx) * 1.7);
  int numLimbs = 10;
  for (int i = 0; i < 10; i++) {
    float fi = float(i);
    float bV = 0.16 + 0.76 * (fi + 0.45 * hash12(vec2(pSeed * 23.0, fi))) / float(numLimbs);
    if (bV > breakH - 0.03) continue;
    float side = (mod(fi + float(pIdx), 2.0) < 0.5) ? 1.0 : -1.0;
    float bHash = hash12(vec2(fi * 3.7 + pSeed * 41.0, sp.seed * 17.0));
    if (bHash < 0.18) continue; // missing burned-off limb gap!

    float bLen = sp.width * (0.95 - 0.62 * bV) * (0.55 + 0.52 * bHash);
    // Slight droop on lower branches, crooked upward snags near top
    float droop = mix(-0.14, 0.16, bV) * bLen + 0.18 * (hash12(vec2(fi + 9.0, pSeed * 31.0)) - 0.5) * bLen;
    vec2 p0 = vec2(trunkCrook(bV, sp.seed, float(pIdx) * 1.1), bV * h);
    vec2 pMid = p0 + vec2(side * bLen * 0.55, droop * 0.45 + 0.12 * bLen * (bHash - 0.5));
    vec2 p1 = p0 + vec2(side * bLen + sway * bV, droop + 0.05 * sway * side);

    vec2 pt = vec2(u, v * h);
    // Quick vertical prune
    float yMin = min(p0.y, min(pMid.y, p1.y)) - 0.45;
    float yMax = max(p0.y, max(pMid.y, p1.y)) + 0.45;
    if (pt.y < yMin || pt.y > yMax) continue;

    // Two-segment crooked skeletal bough
    vec2 e0 = pMid - p0;
    float t0 = sat(dot(pt - p0, e0) / max(dot(e0, e0), 1e-4));
    float rB0 = sp.trunkR * mix(0.28, 0.12, t0) * (1.0 - 0.45 * bV);
    float d0 = length(pt - (p0 + e0 * t0)) - rB0;

    vec2 e1 = p1 - pMid;
    float t1 = sat(dot(pt - pMid, e1) / max(dot(e1, e1), 1e-4));
    float rB1 = sp.trunkR * mix(0.12, 0.032, t1) * (1.0 - 0.45 * bV);
    float d1 = length(pt - (pMid + e1 * t1)) - rB1;

    // Forked secondary twig spur off mid-branch
    vec2 twigEnd = pMid + vec2(side * bLen * 0.34, bLen * 0.24 * (bHash > 0.5 ? 1.0 : -0.7));
    vec2 e2 = twigEnd - pMid;
    float t2 = sat(dot(pt - pMid, e2) / max(dot(e2, e2), 1e-4));
    float d2 = length(pt - (pMid + e2 * t2)) - sp.trunkR * mix(0.08, 0.024, t2);

    float dLimb = min(d0, min(d1, d2));
    if (dLimb < dBest) {
      dBest = dLimb;
      uLocal = clamp((pt.y - p0.y) / max(rB0 * 2.5, 0.04), -1.0, 1.0);
      branchHeightV = bV;
      hitNeedle = false;
    }

    // Occasional ragged scorched copper-umber dead conifer sprays clinging along upper fringe boughs
    if (sp.severity > 0.78 && bV > 0.42 && bHash > 0.54) {
      vec2 tuftC = mix(pMid, p1, 0.52);
      vec2 dt = pt - tuftC;
      // Draped elongated conifer spray shape rather than round disc
      float sprayR = 0.16 + 0.20 * bHash;
      float tn1 = vnoise(pt * 10.5 + pSeed * 21.0);
      float tn2 = vnoise(pt * 28.0 - pSeed * 13.0);
      float dTuft = length(vec2(dt.x * 0.58, (dt.y + 0.08 * abs(dt.x)) * 1.65)) - sprayR * (0.42 + 0.62 * tn1 + 0.38 * tn2);
      if (dTuft < dBest) {
        dBest = dTuft;
        hitNeedle = true;
        branchHeightV = bV;
      }
    }
  }

  // Screen-footprint-aware alpha test coverage
  alpha = smoothstep(aa, -aa, dBest);
  if (alpha < 0.02) return;

  cylU = clamp(uLocal, -1.0, 1.0);
  if (hitNeedle) {
    float nDetail = 0.55 * vnoise(vec2(u * 16.0, v * h * 16.0) + pSeed * 11.0) + 0.45 * vnoise(vec2(u * 38.0, v * h * 38.0));
    albedo = mix(vec3(0.14, 0.062, 0.028), vec3(0.32, 0.14, 0.055), nDetail);
    ao = 0.42 + 0.58 * nDetail;
    matId = 2;
    barkCrack = nDetail;
  } else {
    // Alligator-checked black charcoal bark vs silver-gray sun-bleached dead heartwood checks
    vec2 barkUV = vec2(u * 8.5 + pSeed * 7.0, v * h * 2.4);
    float checks = 0.55 * vnoise(barkUV * 2.6) + 0.45 * vnoise(barkUV * 7.5);
    float split = band(0.56, 0.78, vnoise(vec2(u * 14.0 + pSeed * 3.0, v * h * 0.75)));
    // Lower trunk more heavily blackened by ground flame; upper weathered snag peels to silver-gray deadwood
    float charMask = sat(1.15 - v * 0.78 + (0.5 - sp.severity) * 0.55);
    vec3 charBlack = mix(vec3(0.032, 0.030, 0.030), vec3(0.085, 0.078, 0.072), checks);
    vec3 silverWood = mix(vec3(0.26, 0.25, 0.23), vec3(0.48, 0.46, 0.42), checks);
    vec3 scorchBrown = vec3(0.18, 0.11, 0.075) * (0.7 + 0.5 * checks);
    albedo = mix(silverWood, charBlack, sat(charMask - split * 0.42));
    albedo = mix(albedo, scorchBrown, band(0.45, 0.85, sp.severity) * 0.28 * (1.0 - charMask));
    ao = mix(0.46, 0.96, sat(0.25 + 0.75 * branchHeightV)) * (0.65 + 0.35 * checks);
    matId = 1;
    barkCrack = checks;
  }
}

// --- Ray vs 3 World-Anchored Crossed Silhouette Planes (front-to-back sorted, grazing-stable) ---
void intersectSnagCrossCards(vec3 o, vec3 v, SnagSpec sp, float tauPhase, float pxScale, bool shadowOnly, inout SnagHit best) {
  // Fast vertical cylinder bound check around leaned snag axis
  vec3 topW = sp.root + vec3(sp.lean.x, sp.h, sp.lean.y);
  vec3 midW = 0.5 * (sp.root + topW);
  float boundR = sp.width + 0.65 + 0.5 * length(sp.lean);
  vec2 rel = midW.xz - o.xz;
  float vv = dot(v.xz, v.xz);
  float proj = dot(rel, v.xz) / max(vv, 1e-6);
  vec2 perp = rel - proj * v.xz;
  float ds = boundR * boundR - dot(perp, perp);
  if (ds < 0.0) return;
  float halfR = sqrt(ds / max(vv, 1e-6));
  float tMinCyl = max(0.05, proj - halfR);
  float tMaxCyl = min(best.t, proj + halfR);
  if (tMinCyl > tMaxCyl) return;

  vec3 axis = normalize(topW - sp.root);
  float axisLen = length(topW - sp.root);

  // Intersect all 3 world-anchored planes at yaw + {0, 60, 120 deg}
  float tP[3];
  float facP[3];
  vec3 nP[3];
  vec3 tangP[3];
  int ord[3];

  for (int i = 0; i < 3; i++) {
    float ang = sp.yaw + float(i) * (PI / 3.0);
    vec3 refT = vec3(cos(ang), 0.0, sin(ang));
    vec3 pN = normalize(cross(axis, refT));
    vec3 pT = normalize(cross(pN, axis));
    float denom = dot(v, pN);
    float fac = abs(denom);
    float ti = 1e9;
    if (fac > 0.04) {
      float cand = dot(sp.root - o, pN) / denom;
      if (cand > 0.05 && cand < best.t) ti = cand;
    }
    tP[i] = ti;
    facP[i] = fac;
    nP[i] = pN;
    tangP[i] = pT;
    ord[i] = i;
  }

  // Sort the 3 plane hits strictly front-to-back by ray distance t
  if (tP[ord[0]] > tP[ord[1]]) { int tmp = ord[0]; ord[0] = ord[1]; ord[1] = tmp; }
  if (tP[ord[1]] > tP[ord[2]]) { int tmp = ord[1]; ord[1] = ord[2]; ord[2] = tmp; }
  if (tP[ord[0]] > tP[ord[1]]) { int tmp = ord[0]; ord[0] = ord[1]; ord[1] = tmp; }

  // Traverse intersected planes front-to-back with world-anchored coverage & grazing handoff
  for (int s = 0; s < 3; s++) {
    int idx = ord[s];
    float ti = tP[idx];
    if (ti >= best.t || ti > 1e8) break;

    vec3 hitP = o + ti * v;
    vec3 dHit = hitP - sp.root;
    float vCoord = dot(dHit, axis) / axisLen;
    float uCoord = dot(dHit, tangP[idx]);
    if (vCoord < -0.02 || vCoord > 1.02 || abs(uCoord) > sp.width) continue;

    // Smooth grazing fade so edge-on cards never pop/flash while the other 2 planes sustain coverage
    float grazingFade = shadowOnly ? smoothstep(0.05, 0.20, facP[idx]) : smoothstep(0.08, 0.28, facP[idx]);
    float pxFoot = max(0.012, ti * pxScale);

    float alpha, ao, cylU, barkCrack;
    vec3 alb;
    int matId;
    evalSnagCard(uCoord, vCoord, idx, sp, tauPhase, pxFoot, alpha, alb, ao, matId, cylU, barkCrack);
    float cov = alpha * grazingFade;

    // Debug wireframe border for crossed plane visualization
    float borderU = band(sp.width - 0.045, sp.width - 0.008, abs(uCoord));
    float borderV = band(0.982, 0.996, abs(vCoord - 0.5) * 2.0);
    float cardBorder = max(borderU, borderV) * grazingFade;

    if (cov > 0.42 || (!shadowOnly && uDebug == 1 && cardBorder > 0.45 && best.t > ti)) {
      if (shadowOnly) {
        best.hit = true;
        best.t = ti;
        return;
      }
      // Faceforward plane normal + cylinder curvature + bark bump (identical front/reverse orientation!)
      vec3 fN = dot(nP[idx], v) < 0.0 ? nP[idx] : -nP[idx];
      float cylZ = sqrt(max(0.08, 1.0 - 0.72 * cylU * cylU));
      vec3 surfN = normalize(fN * cylZ + tangP[idx] * (cylU * 0.85) + axis * ((barkCrack - 0.5) * 0.35));

      best.hit = true;
      best.t = ti;
      best.norm = surfN;
      best.albedo = alb;
      best.ao = ao;
      best.matId = matId;
      best.is3D = false;
      best.planeIdx = idx;
      best.grazing = grazingFade;
      best.cardEdge = cov > 0.42 ? cardBorder : 1.0;
      if (cov > 0.42) return; // Frontmost opaque alpha-tested silhouette hit occludes deeper planes
    }
  }
}

// --- Near Analytical 3D Charred Stem & Skeletal Branch Tracer ---
void intersectCharredLimb3D(vec3 o, vec3 v, vec3 a, vec3 b, float r0, float r1, float vBase, float vTop, SnagSpec sp, inout SnagHit best) {
  vec3 axis = b - a;
  float L = length(axis);
  if (L < 0.001) return;
  axis /= L;
  vec3 q = o - a;
  float oy = dot(q, axis), dy = dot(v, axis);
  vec3 ox = q - oy * axis, dx = v - dy * axis;
  float k = (r1 - r0) / L, r = r0 + k * oy;
  float A = dot(dx, dx) - k * k * dy * dy;
  float B = dot(ox, dx) - k * dy * r;
  float C = dot(ox, ox) - r * r;
  float disc = B * B - A * C;
  if (disc <= 0.0 || abs(A) < 1e-6) return;
  float t = (-B - sqrt(disc)) / A;
  float y = oy + dy * t;
  if (t <= 0.05 || t >= best.t || y < -0.04 || y > L + 0.04) return;

  vec3 radial = normalize(ox + dx * t);
  float ang = atan(radial.z, radial.x);
  float uFrac = sat(y / L);
  float vH = mix(vBase, vTop, uFrac);

  // Alligator-checked charred bark blocks + vertical lightning/heat split revealing silver heartwood
  vec2 bUV = vec2(ang * 5.0 + sp.seed * 11.0, y * 2.8);
  float crackH = abs(sin(bUV.y * 5.2 + vnoise(bUV * 1.8) * 2.5));
  float crackV = abs(sin(bUV.x * 4.5 + vnoise(bUV * 2.2 + 4.1) * 2.0));
  float alligator = sat(min(crackH, crackV) * 1.45);
  float split = band(0.60, 0.80, vnoise(vec2(ang * 2.6 + sp.seed * 7.0, y * 0.45)));

  vec3 tang = normalize(cross(axis, radial));
  float dAng = vnoise(bUV * 3.5 + vec2(0.12, 0.0)) - vnoise(bUV * 3.5 - vec2(0.12, 0.0));
  float dY = vnoise(bUV * 3.5 + vec2(0.0, 0.12)) - vnoise(bUV * 3.5 - vec2(0.0, 0.12));
  vec3 surfN = normalize(radial - k * axis + tang * dAng * 2.8 + axis * dY * 1.8);

  float charMask = sat(1.12 - vH * 0.72 + (0.5 - sp.severity) * 0.50);
  vec3 charCol = mix(vec3(0.025, 0.024, 0.024), vec3(0.095, 0.088, 0.080), alligator);
  vec3 silverCol = mix(vec3(0.28, 0.27, 0.25), vec3(0.52, 0.50, 0.46), alligator);
  vec3 col = mix(silverCol, charCol, sat(charMask - split * 0.48));

  best.hit = true;
  best.t = t;
  best.norm = surfN;
  best.albedo = col;
  best.ao = (0.45 + 0.55 * alligator) * mix(0.55, 0.96, vH);
  best.matId = 1;
  best.is3D = true;
  best.planeIdx = -1;
  best.grazing = 1.0;
  best.cardEdge = 0.0;
}

void intersectSnag3D(vec3 o, vec3 v, SnagSpec sp, float tauPhase, inout SnagHit best) {
  vec3 topW = sp.root + vec3(sp.lean.x, sp.h, sp.lean.y);
  vec3 midW = 0.5 * (sp.root + topW);
  float boundR = sp.width + 0.65 + 0.5 * length(sp.lean);
  vec2 rel = midW.xz - o.xz;
  float vv = dot(v.xz, v.xz);
  float proj = dot(rel, v.xz) / max(vv, 1e-6);
  vec2 perp = rel - proj * v.xz;
  float ds = boundR * boundR - dot(perp, perp);
  if (ds < 0.0) return;
  float halfR = sqrt(ds / max(vv, 1e-6));
  if (max(0.05, proj - halfR) >= best.t) return;

  float breakH = 0.84 + 0.14 * hash12(vec2(sp.seed * 19.0, 3.7));
  vec3 p0 = sp.root - vec3(0.0, 0.35, 0.0);
  vec3 p1 = mix(sp.root, topW, 0.32) + vec3(sin(sp.seed * 12.0) * 0.14, 0.0, cos(sp.seed * 15.0) * 0.14);
  vec3 p2 = mix(sp.root, topW, 0.66) + vec3(-sin(sp.seed * 9.0) * 0.16, 0.0, sin(sp.seed * 19.0) * 0.12);
  vec3 p3 = mix(sp.root, topW, breakH);

  // 3-segment crooked charred stem with flared base
  intersectCharredLimb3D(o, v, p0, p1, sp.trunkR * 1.45, sp.trunkR * 0.88, 0.0, 0.32, sp, best);
  intersectCharredLimb3D(o, v, p1, p2, sp.trunkR * 0.88, sp.trunkR * 0.56, 0.32, 0.66, sp, best);
  intersectCharredLimb3D(o, v, p2, p3, sp.trunkR * 0.56, sp.trunkR * 0.18, 0.66, breakH, sp, best);

  // 9 crooked 3D skeletal primary limbs (aligned with the 3 cross-card azimuths!)
  float sway = 0.045 * sin(tauPhase + sp.root.x * 0.23 + sp.root.z * 0.19);
  for (int i = 0; i < 9; i++) {
    float fi = float(i);
    float bV = 0.20 + 0.68 * (fi + 0.35) / 9.0;
    if (bV > breakH - 0.03) continue;
    float bHash = hash12(vec2(fi * 4.3 + sp.seed * 31.0, sp.seed * 13.0));
    if (bHash < 0.16) continue;
    float ang = sp.yaw + fi * 2.15 + sp.seed * TAU;
    vec3 dirB = vec3(cos(ang), mix(-0.18, 0.22, bV) + 0.20 * (bHash - 0.5), sin(ang));
    dirB = normalize(dirB);
    float bLen = sp.width * (0.95 - 0.58 * bV) * (0.55 + 0.48 * bHash);
    vec3 baseP = bV < 0.32 ? mix(p0, p1, bV / 0.32) : (bV < 0.66 ? mix(p1, p2, (bV - 0.32) / 0.34) : mix(p2, p3, (bV - 0.66) / max(breakH - 0.66, 0.1)));
    vec3 midP = baseP + dirB * (bLen * 0.54) + vec3(0.0, 0.08 * bLen * (bHash - 0.5), 0.0);
    vec3 tipP = baseP + dirB * bLen + vec3(sway * bV, -0.10 * bLen, sway * 0.6 * bV);
    float rBase = sp.trunkR * 0.28 * (1.0 - 0.45 * bV);
    intersectCharredLimb3D(o, v, baseP, midP, rBase, rBase * 0.52, bV, bV + 0.05, sp, best);
    intersectCharredLimb3D(o, v, midP, tipP, rBase * 0.52, max(0.015, rBase * 0.16), bV + 0.05, bV + 0.10, sp, best);
  }
}

void visitCell(vec3 o, vec3 v, vec2 id, float tauPhase, float pxScale, bool force3D, bool forceCards, bool shadowOnly, inout SnagHit best) {
  SnagSpec sp;
  if (!getSnag(id, sp)) return;

  vec2 rel = sp.root.xz - o.xz;
  float vv = dot(v.xz, v.xz);
  float proj = dot(rel, v.xz) / max(vv, 1e-6);
  float bR = sp.width + 0.9 + 0.5 * length(sp.lean);
  vec2 perp = rel - proj * v.xz;
  float ds = bR * bR - dot(perp, perp);
  if (ds < 0.0) return;
  float halfR = sqrt(ds / max(vv, 1e-6));
  float tStart = max(0.05, proj - halfR);
  float tEnd = min(best.t, proj + halfR);
  if (tStart > tEnd || tStart > 165.0) return;

  float y0 = o.y + v.y * tStart;
  float y1 = o.y + v.y * tEnd;
  if (min(y0, y1) > sp.root.y + sp.h + 0.5 || max(y0, y1) < sp.root.y - 0.5) return;

  float camDist = length(sp.root - o);
  bool use3D = !shadowOnly && !forceCards && (camDist < STEM_REF_DIST || (force3D && camDist < 72.0));
  if (use3D) {
    intersectSnag3D(o, v, sp, tauPhase, best);
  } else {
    intersectSnagCrossCards(o, v, sp, tauPhase, pxScale, shadowOnly, best);
  }
}

SnagHit traceSnags(vec3 o, vec3 v, float limit, float tauPhase, float pxScale, bool force3D, bool forceCards, bool shadowOnly) {
  SnagHit best;
  best.hit = false;
  best.t = limit;
  best.norm = vec3(0.0, 1.0, 0.0);
  best.albedo = vec3(0.06);
  best.ao = 1.0;
  best.matId = 1;
  best.is3D = false;
  best.planeIdx = -1;
  best.grazing = 1.0;
  best.cardEdge = 0.0;

  vec2 dir = vec2(v.x < 0.0 ? -1.0 : 1.0, v.z < 0.0 ? -1.0 : 1.0) * max(abs(v.xz), vec2(1e-5));
  vec2 id = floor(o.xz / CELL);
  vec2 sg = sign(dir);
  vec2 nextT = ((id + step(vec2(0.0), sg)) * CELL - o.xz) / dir;
  vec2 deltaT = CELL / abs(dir);

  for (int j = -1; j <= 1; j++)
    for (int k = -1; k <= 1; k++)
      visitCell(o, v, id + vec2(float(k), float(j)), tauPhase, pxScale, force3D, forceCards, shadowOnly, best);

  int maxSteps = shadowOnly ? 16 : 56;
  for (int stepIdx = 0; stepIdx < 56; stepIdx++) {
    if (stepIdx >= maxSteps) break;
    float entry = min(nextT.x, nextT.y);
    if (entry >= min(best.t, 165.0)) break;
    if (nextT.x < nextT.y) {
      id.x += sg.x;
      nextT.x += deltaT.x;
      for (int k = -1; k <= 1; k++)
        visitCell(o, v, id + vec2(sg.x, float(k)), tauPhase, pxScale, force3D, forceCards, shadowOnly, best);
    } else {
      id.y += sg.y;
      nextT.y += deltaT.y;
      for (int k = -1; k <= 1; k++)
        visitCell(o, v, id + vec2(float(k), sg.y), tauPhase, pxScale, force3D, forceCards, shadowOnly, best);
    }
  }
  return best;
}

float snagRootBurnRing(vec2 q) {
  vec2 id = floor(q / CELL);
  float ring = 0.0;
  for (int j = -1; j <= 1; j++) {
    for (int k = -1; k <= 1; k++) {
      SnagSpec sp;
      if (!getSnag(id + vec2(float(k), float(j)), sp)) continue;
      float d = length(q - sp.root.xz);
      ring = max(ring, 1.0 - band(sp.trunkR * 1.1, sp.trunkR * 5.8, d));
    }
  }
  return ring;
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
  if (uLight == 1) sun = normalize(vec3(-0.30, 0.88, 0.36));
  if (uLight == 2 || uLightMode == 2) sun = normalize(vec3(-0.94, 0.14, 0.30));
  if (uLightMode == 3) sun = normalize(vec3(0.18, 0.18, 0.96));
  if (uLightMode == 1) sun = normalize(vec3(-0.62, 0.52, 0.58));

  vec3 sunCol = vec3(2.20, 1.55, 0.98);
  vec3 skyAmb = vec3(0.28, 0.36, 0.52);
  vec3 bounceCol = vec3(0.24, 0.21, 0.18);
  if (uLight == 1) {
    sunCol = vec3(1.68, 1.62, 1.54);
    skyAmb = vec3(0.30, 0.40, 0.54);
  }
  if (uLightMode == 2) {
    sunCol = vec3(2.50, 1.42, 0.72);
    skyAmb = vec3(0.24, 0.32, 0.48);
  } else if (uLightMode == 3) {
    sunCol = vec3(2.35, 1.44, 0.76);
    skyAmb = vec3(0.26, 0.34, 0.48);
  } else if (uLightMode == 1) {
    sunCol = vec3(1.58);
    skyAmb = vec3(0.40);
    bounceCol = vec3(0.24);
  }

  bool splitOpen = (uOpen > 0.5 && uDebug == 0);
  bool force3D = (uReference != 0) || (splitOpen && gl_FragCoord.x > uResolution.x * 0.5);
  bool forceCards = (splitOpen && gl_FragCoord.x <= uResolution.x * 0.5);

  // 1. Ray-Terrain Heightfield Intersection
  float t = 0.0, lo = 0.0;
  bool hitTerrain = false;
  bool refMode = (uReference != 0);
  float ceiling = 118.0;
  if (eye.y > ceiling) {
    t = v.y < 0.0 ? (eye.y - ceiling) / -v.y : FAR + 1.0;
  }
  int maxTerrainSteps = refMode ? 520 : 320;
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
    float stepMin = (refMode ? 0.5 : 1.0) * max(0.015, t * (i < 150 ? 0.003 : 0.010));
    float stepEst = gap / (0.18 + max(0.0, -v.y) + (refMode ? SLOPE * 1.45 : SLOPE) * length(v.xz));
    t += max(stepMin, min(stepEst, FAR * 0.022));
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

    float rough, ashMask;
    vec3 albedo = terrainMaterial(terrainP, terrainN, footprint, tauPhase, rough, ashMask);
    // Deep scorched charcoal ring around snag root bases
    float rootChar = snagRootBurnRing(q);
    albedo = mix(albedo, vec3(0.042, 0.038, 0.036), rootChar * 0.78);

    // Fine granular ash & charred duff micro-bump
    float bFade = 1.0 - band(0.05, 0.35, footprint);
    vec2 bp = q * 4.2;
    terrainN = normalize(terrainN + bFade * 0.20 * vec3(
        fbm(bp + vec2(0.12, 0.0)) - fbm(bp - vec2(0.12, 0.0)),
        0.0,
        fbm(bp + vec2(0.0, 0.12)) - fbm(bp - vec2(0.0, 0.12))));

    // Terrain self-shadow
    float vis = 1.0;
    float rT = 0.18;
    for (int i = 0; i < 36; i++) {
      vec3 a = terrainP + sun * rT;
      float g = a.y - height(a.xz);
      vis = min(vis, sat(0.5 + g / (0.04 + rT * 0.065)));
      if (vis < 0.01) break;
      rT += clamp(g * 0.55, rT * 0.14 + 0.08, rT * 0.30 + 0.45);
    }
    // Cast crisp skeletal snag shadows onto ash terraces!
    if (vis > 0.02 && t < 150.0) {
      SnagHit sh = traceSnags(terrainP + terrainN * 0.10, sun, 44.0, tauPhase, pxScale, false, false, true);
      if (sh.hit) vis *= 0.22;
    }

    float ndl = max(dot(terrainN, sun), 0.0);
    vec3 illum = skyAmb * (0.48 + 0.52 * terrainN.y) * (1.0 - 0.48 * rootChar) +
                 bounceCol * (0.52 - 0.48 * terrainN.y) +
                 sunCol * ndl * vis;
    color = albedo * illum;

    // Post-fire smoky mountain atmospheric haze + pale ash drift wisps in gully
    float haze = 1.0 - exp(-t / HAZE);
    float drawMist = (1.0 - exp(-t / 135.0)) * exp(-max(0.0, terrainP.y - 2.0) * 0.16) * 0.24;
    vec3 fogCol = mix(vec3(0.56, 0.53, 0.52), skyColor(vec3(v.x, 0.05, v.z), sun, tauPhase, uLightMode) * 0.88, 0.58);
    if (uLightMode == 1) fogCol = vec3(dot(fogCol, vec3(0.2126, 0.7152, 0.0722)));
    color = mix(color, fogCol, sat(haze + drawMist));

    if (uDebug == 1) {
      float relLit = 0.20 + 0.20 * max(dot(terrainN, normalize(vec3(-0.5, 0.7, 0.5))), 0.0);
      color = vec3(relLit * 0.96, relLit * 0.96, relLit);
    } else if (uDebug == 2) {
      // Ash/char/riser landform map + elevation contours + DDA grid + 3D-stem LOD ring
      float steep = 1.0 - band(0.58, 0.88, terrainN.y);
      vec3 landC = mix(vec3(0.24, 0.24, 0.26), vec3(0.76, 0.75, 0.72), ashMask);
      landC = mix(landC, vec3(0.72, 0.36, 0.18), steep * 0.85);
      float contour = exp(-abs(fract(terrainP.y * 0.68) - 0.5) * 28.0);
      landC = mix(landC, vec3(0.98, 0.95, 0.86), contour * 0.42);
      vec2 cellF = abs(fract(q / CELL) - 0.5);
      float gridL = band(0.475, 0.495, max(cellF.x, cellF.y));
      landC = mix(landC, vec3(0.18, 0.84, 0.92), gridL * 0.42);
      float camD = length(terrainP - eye);
      float lodRing = exp(-abs(camD - STEM_REF_DIST) * 2.2);
      landC = mix(landC, vec3(1.0, 0.22, 0.76), lodRing * 0.88);
      vec2 cid = floor(q / CELL);
      SnagSpec spD;
      if (getSnag(cid, spD)) {
        float rd = length(q - spD.root.xz);
        float ring = exp(-abs(rd - 0.48) * 14.0);
        landC = mix(landC, vec3(1.0, 0.86, 0.14), ring * 0.9);
      }
      color = landC * (0.55 + 0.45 * sat(terrainN.y));
    }
  } else if (uDebug == 1) {
    color = vec3(0.14, 0.15, 0.18);
  } else if (uDebug == 2) {
    color = vec3(0.18, 0.20, 0.26);
  }

  // 2. Ray-Snag Intersection (Near 3D Charred Stems + Mid/Far World-Anchored Cross-Cards)
  SnagHit sh = traceSnags(eye, v, hitTerrain ? t : FAR, tauPhase, pxScale, force3D, forceCards, false);
  if (sh.hit) {
    vec3 hitPos = eye + v * sh.t;
    float ndl = max(dot(sh.norm, sun), 0.0);
    // Crisp sunlit rim highlight along weathered silver/charred snag silhouettes
    float rim = pow(1.0 - abs(dot(sh.norm, v)), 2.8) * (0.45 + 0.55 * max(dot(v, sun), 0.0));
    float charSpec = pow(max(dot(sh.norm, normalize(sun - v)), 0.0), 16.0) * (sh.matId == 1 ? 0.14 : 0.04);

    float shadow = 1.0;
    for (int j = 1; j <= 5; j++) {
      float sr = float(j * j) * 1.1;
      vec3 spP = hitPos + sun * sr;
      if (spP.y < height(spP.xz)) {
        shadow = 0.20;
        break;
      }
    }
    if (shadow > 0.25 && sh.t < 105.0) {
      SnagHit selfSh = traceSnags(hitPos + sh.norm * 0.14 + sun * 0.22, sun, 24.0, tauPhase, pxScale, false, false, true);
      if (selfSh.hit) shadow *= 0.42;
    }

    vec3 amb = skyAmb * (0.52 + 0.48 * sh.norm.y) * sh.ao + bounceCol * (0.50 - 0.36 * sh.norm.y) * 0.85;
    vec3 snagCol = sh.albedo * (amb + shadow * sunCol * (0.14 + 0.86 * ndl))
                   + shadow * sunCol * (charSpec + rim * (sh.matId == 1 ? 0.24 : 0.38)) * sh.ao;

    float haze = 1.0 - exp(-sh.t / HAZE);
    vec3 fogCol = mix(vec3(0.56, 0.53, 0.52), skyColor(vec3(v.x, 0.05, v.z), sun, tauPhase, uLightMode) * 0.88, 0.58);
    if (uLightMode == 1) fogCol = vec3(dot(fogCol, vec3(0.2126, 0.7152, 0.0722)));
    color = mix(snagCol, fogCol, haze);

    if (uDebug == 1) {
      float lit = 0.42 + 0.58 * max(dot(sh.norm, sun), 0.0);
      if (sh.is3D) {
        // Near 3D analytical charred stem in warm gold
        color = vec3(0.98, 0.82, 0.30) * lit;
      } else {
        // Crossed alpha-tested planes color-coded by world-anchored plane index (0=red, 1=green, 2=blue)
        vec3 pCol = sh.planeIdx == 0 ? vec3(0.96, 0.28, 0.24) :
                   (sh.planeIdx == 1 ? vec3(0.22, 0.86, 0.42) : vec3(0.24, 0.56, 0.98));
        // Grazing-handoff highlight + card border outline
        vec3 outC = mix(pCol * lit, vec3(1.0, 0.96, 0.88), (1.0 - sh.grazing) * 0.55);
        outC = mix(outC, vec3(1.0, 1.0, 1.0), sh.cardEdge * 0.70);
        color = outC;
      }
    } else if (uDebug == 2) {
      float lit = 0.42 + 0.58 * max(dot(sh.norm, sun), 0.0);
      color = (sh.is3D ? vec3(0.18, 0.88, 0.86) : vec3(0.95, 0.48, 0.18)) * lit;
    }
  }

  // Subtle sunlit drifting ash wisps in the near/mid valley (exact 3.0s loop)
  if (uDebug == 0) {
    float maxD = sh.hit ? sh.t : (hitTerrain ? t : 65.0);
    float wisp = 0.0;
    for (int k = 0; k < 3; k++) {
      float dSlice = 9.0 + float(k) * 14.0;
      if (dSlice < maxD) {
        vec3 wp = eye + v * dSlice;
        float hAbove = wp.y - height(wp.xz);
        if (hAbove > 0.2 && hAbove < 12.0) {
          vec2 driftW = vec2(0.85 * sin(tauPhase + float(k) * 2.1), 0.55 * cos(tauPhase + float(k) * 1.4));
          float nW = fbm(wp.xz * 0.24 + driftW + vec2(wp.y * 0.35, float(k) * 7.3));
          wisp += band(0.58, 0.85, nW) * exp(-hAbove * 0.22) * 0.055;
        }
      }
    }
    vec3 wispCol = uLightMode == 1 ? vec3(0.65) : mix(vec3(0.75, 0.72, 0.68), sunCol * 0.58, pow(max(dot(v, sun), 0.0), 2.5));
    color += wispCol * wisp;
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
