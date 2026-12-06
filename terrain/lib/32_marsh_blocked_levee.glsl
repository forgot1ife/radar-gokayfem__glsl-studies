#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-32-marsh-blocked-levee
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Salt-marsh blocked levee tile fixture: continuous raised dry earthen levee (West <-> East)
// blocking cross-channel drainage between South outlet and North inlet dead-end basins.
// Uses the shared C2 analytic cross-section contract on [-16, +16]^2 m; levee crest (+1.48 m)
// stays strictly dry above both test tide (+0.18 m) and spring high tide (+0.60 m).
// World coordinates in metres; +Y up. See terrain/README.md.
uniform vec2 uResolution;
uniform int uView, uLight, uDebug;
uniform float uTide, uTime;
uniform float uSlide;    // lateral camera translation in metres
uniform bool uReference; // finer primary traversal for intersection checks
uniform vec3 uEye, uTarget;
out vec4 fragColor;

// ---- Shared analytic salt-marsh tile contract (31, 32, 33) ----
const float TILE_HALF     = 16.0;  // canonical tile domain [-16, +16]^2 m
const float EDGE_BLEND    = 4.5;   // C2 interior breakup fade margin (m)
const float CH_FLOOR_W    = 0.70;  // channel flat thalweg half-width (m)
const float CH_HALF_W     = 4.60;  // channel bank crest half-width (m)
const float LV_CROWN_W    = 0.90;  // dry levee flat crest half-width (m)
const float LV_HALF_W     = 4.40;  // levee embankment toe half-width (m)
const float H_BED         = -0.86; // channel thalweg elevation (m)
const float H_BANK        = 0.86;  // salt-marsh plain elevation (m)
const float H_LEVEE_CREST = 1.48;  // raised dry earthen levee crest elevation (m)
const float W_TEST        = 0.18;  // reference test-tide water elevation (m)
const float W_AMP         = 0.42;  // tide swing for uTide in [-1, 1]

const float UNIT = 23.0, FAR = 900.0, SLOPE = 3.0, HAZE = 1150.0, WAVE = 0.76, WDEPTH = 0.46;
const vec3 WATERC  = vec3(0.044, 0.098, 0.092);
const vec3 EYE     = vec3(-18.5, 9.0, -25.0);
const vec3 LOOK    = vec3(1.0, 0.65, 8.0);
const vec3 CLOSE   = vec3(-8.2, 3.6, -9.8);
const vec3 CLOOK   = vec3(1.5, 0.95, 1.5);
const vec3 REVERSE = vec3(18.0, 9.0, 25.0);
const vec3 RLOOK   = vec3(-1.0, 0.65, -7.5);
const vec3 SUN     = vec3(-0.78, 0.25, 0.57);

float sat(float x) { return clamp(x, 0.0, 1.0); }
float band(float a, float b, float x) { return smoothstep(a, b, x); }
float smoother(float a, float b, float x) {
  float t = clamp((x - a) / (b - a), 0.0, 1.0);
  return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

// David Hoskins, Hash without Sine (MIT)
float hash(vec2 p) {
  vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  a += dot(a, a.yzx + 33.33);
  return fract((a.x + a.y) * a.z);
}
float n(vec2 p) {
  vec2 i = floor(p);
  vec2 f = p - i;
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
const mat2 R = mat2(0.8, 0.6, -0.6, 0.8);
float fb(vec2 p) {
  return 0.54 * n(p) + 0.27 * n(R * p * 2.03 + 17.0) + 0.13 * n(p * 4.19 - 8.0) +
         0.06 * n(R * p * 8.37);
}
float ridge(vec2 p) { return 1.0 - abs(2.0 * fb(p) - 1.0); }

float tilePerimeterDist(vec2 p) {
  vec2 d = abs(p) - vec2(TILE_HALF);
  float outD = length(max(d, 0.0));
  float inD  = min(max(d.x, d.y), 0.0);
  return abs(outD + inD);
}
float breakupWindow(vec2 p) {
  return smoother(0.0, EDGE_BLEND, tilePerimeterDist(p));
}
float tileInteriorWindow(vec2 p) {
  vec2 d = max(vec2(TILE_HALF) - abs(p), 0.0);
  return smoother(0.0, EDGE_BLEND, d.x) * smoother(0.0, EDGE_BLEND, d.y);
}

// Exact C2 analytic cross-sections
float channelProfile(float d) {
  return mix(H_BED, H_BANK, smoother(CH_FLOOR_W, CH_HALF_W, d));
}
float leveeWeightAt(float d) {
  return 1.0 - smoother(LV_CROWN_W, LV_HALF_W, d);
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
  return length(pa - ba * h);
}

float water(vec2 p) {
  return W_TEST + W_AMP * clamp(uTide, -1.0, 1.0);
}

// Distance to the levee centerline (runs W <-> E along z = 0, exact perpendicular at x = +/-16)
float leveeDist(vec2 p) {
  float winIn = tileInteriorWindow(p);
  float driftIn = 0.55 * sin(p.x * 0.24) * winIn;
  float farX = smoother(TILE_HALF, TILE_HALF + 10.0, abs(p.x));
  float driftOut = 2.6 * sin(0.046 * (p.x - sign(p.x) * TILE_HALF)) * farX;
  return abs(p.y - driftIn - driftOut);
}

// Distance to the two blocked dead-end channels approaching from S(0,-16) and N(0,+16)
float blockedChannelsDist(vec2 p) {
  float winIn = tileInteriorWindow(p);
  vec2 q = p;
  if (winIn > 0.0001) {
    vec2 warp = vec2(fb(p * 0.095 + vec2(5.1, 1.7)) - 0.5,
                     fb(p * 0.095 + vec2(9.2, 6.4)) - 0.5) * 1.45;
    q += winIn * warp;
  }

  float d = 1e6;
  if (abs(p.x) < CH_HALF_W + 4.0 && abs(p.y) < TILE_HALF + 6.0) {
    float dS = sdSegment(q, vec2(0.0, -TILE_HALF), vec2(0.0, -7.6));
    float dN = sdSegment(q, vec2(0.0,  7.6), vec2(0.0,  TILE_HALF));
    d = min(dS, dN);
  }

  if (p.y < -TILE_HALF) {
    float sOut = smoother(TILE_HALF, TILE_HALF + 8.0, -p.y);
    float sAxis = (3.4 * sin(0.062 * (p.y + TILE_HALF)) +
                   (sOut > 0.0001 ? 1.4 * (fb(p * 0.042) - 0.5) : 0.0)) * sOut;
    d = min(d, abs(p.x - sAxis));
  }
  if (p.y > TILE_HALF) {
    float nOut = smoother(TILE_HALF, TILE_HALF + 8.0, p.y);
    float nAxis = (-3.2 * sin(0.058 * (p.y - TILE_HALF)) +
                   (nOut > 0.0001 ? 1.4 * (fb(p * 0.042 + 7.0) - 0.5) : 0.0)) * nOut;
    d = min(d, abs(p.x - nAxis));
  }

  return d;
}

float height(vec2 p) {
  float dCh = blockedChannelsDist(p);
  float dLv = leveeDist(p);
  float hCh = channelProfile(dCh);
  float lw  = leveeWeightAt(dLv);
  float base = mix(hCh, H_LEVEE_CREST, lw);

  float bWin = breakupWindow(p);
  if (bWin <= 0.0001) return base;

  float delta = 0.0;
  float bankBand = smoother(CH_FLOOR_W + 0.5, CH_HALF_W * 0.72, dCh) *
                   (1.0 - smoother(CH_HALF_W * 0.85, CH_HALF_W + 2.0, dCh)) * (1.0 - lw);
  if (bankBand > 0.0001) {
    delta += (fb(p * 0.45 + vec2(2.8, 8.1)) - 0.5) * 0.18 * bankBand;
  }

  float plainMask = smoother(CH_HALF_W * 0.8, CH_HALF_W + 1.5, dCh) * (1.0 - smoother(0.05, 0.45, lw));
  if (plainMask > 0.0001) {
    delta += (0.09 * (fb(p * 0.22) - 0.48) + 0.06 * (fb(p * 0.86) - 0.5)) * plainMask;
  }

  if (lw > 0.0001) {
    float crownMask = smoother(0.75, 1.0, lw);
    float slopeMask = lw * (1.0 - crownMask);
    if (crownMask > 0.0001) {
      float dr = (dLv - 0.46) / 0.18;
      delta += (-0.025 * exp(-(dr * dr)) + clamp((fb(p * 1.4) - 0.45) * 0.05, -0.015, 0.045)) * crownMask;
    }
    if (slopeMask > 0.0001) {
      delta += (ridge(p * 2.1 + vec2(3.0, 1.0)) - 0.48) * 0.095 * slopeMask;
    }
  }

  float bedSafe = (1.0 - smoother(0.0, CH_FLOOR_W + 0.8, dCh)) * (1.0 - lw);
  if (bedSafe > 0.0001) {
    delta += (fb(p * 0.65) - 0.5) * 0.06 * bedSafe;
  }

  return base + bWin * delta;
}

vec3 material(vec3 p, vec3 N, float px) {
  float f = fb(p.xz * 1.9);
  float wrack = fb(p.xz * 0.14 + vec2(1.0, 4.0));
  float dLv = leveeDist(p.xz);
  float lw  = leveeWeightAt(dLv);

  float grass = band(0.48, 0.82, p.y + 0.18 * (f - 0.5));
  vec3 cordgrass = mix(vec3(0.088, 0.138, 0.036), vec3(0.37, 0.275, 0.080), sat(wrack + 0.30 * (f - 0.5)));
  vec3 glasswort = vec3(0.25, 0.105, 0.052);
  vec3 sward = mix(cordgrass, glasswort, band(0.54, 0.80, fb(p.xz * 0.10 + 4.0)) * 0.45);
  float dryMud = band(0.03, 0.52, p.y - water(p.xz));
  vec3 mud = mix(vec3(0.068, 0.055, 0.042), vec3(0.19, 0.152, 0.102), f) * (0.50 + 0.50 * dryMud);
  vec3 marshCol = mix(mud, sward, grass);

  // Raised dry earthen levee: stone riprap toe + dry olive-ochre verge + sun-baked gravel crown track
  float stoneTex = ridge(p.xz * 2.5 + vec2(7.0, 2.0));
  vec3 riprapCol = mix(vec3(0.16, 0.15, 0.13), vec3(0.32, 0.29, 0.23), stoneTex);
  vec3 dryTurf   = mix(vec3(0.22, 0.22, 0.09), vec3(0.36, 0.30, 0.13), f);
  vec3 crownDirt = mix(vec3(0.31, 0.25, 0.17), vec3(0.46, 0.39, 0.27), fb(p.xz * 3.8));
  // Subtle grassy median strip down the center of the levee track
  float tu = dLv / 0.28;
  float centerTuft = exp(-(tu * tu)) * band(0.38, 0.72, fb(p.xz * 1.4));
  crownDirt = mix(crownDirt, dryTurf * 0.92, centerTuft * 0.65);

  float toeRock  = band(0.06, 0.42, lw) * (1.0 - band(0.45, 0.82, lw)) * (0.42 + 0.58 * (1.0 - N.y) * 3.0);
  vec3 leveeSlope = mix(dryTurf, riprapCol, sat(toeRock));
  float crownMix = band(0.72, 0.96, lw) * band(1.22, 1.40, p.y);
  vec3 leveeCol = mix(leveeSlope, crownDirt, crownMix);

  return mix(marshCol, leveeCol, band(0.08, 0.42, lw));
}

float blades(vec2 q, float px) {
  float clump = fb(q * 2.2);
  vec2 blade = vec2(q.x + 0.43 * q.y, q.y) * vec2(40.0, 9.0);
  return (n(blade + 3.0 * clump) - 0.5) * (0.4 + clump) * (1.0 - band(0.007, 0.085, px));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(0.001, v.y);
  float s = max(dot(v, sun), 0.0);
  vec3 zenith = (uLight == 1) ? vec3(0.12, 0.30, 0.58) : vec3(0.09, 0.22, 0.44);
  vec3 warmH  = (uLight == 2) ? vec3(1.14, 0.72, 0.42) : vec3(1.04, 0.82, 0.56);
  vec3 coolH  = (uLight == 1) ? vec3(0.76, 0.84, 0.90) : vec3(0.68, 0.76, 0.82);
  vec3 horizon = mix(coolH, warmH, pow(s, 2.4));
  vec3 c = mix(horizon, zenith, pow(sat(y), 0.46));
  c += vec3(0.58, 0.36, 0.16) * pow(s, 6.0) * (1.0 - 0.55 * sat(y));
  vec2 q = v.xz / (y + 0.055);
  q = R * q * vec2(0.72, 1.40) + vec2(32.0, 9.0);
  float cloud = 0.68 * fb(q * 0.74) + 0.22 * fb(q * 3.1) + 0.10 * n(q * 11.0);
  float vapor = band(0.46, 0.69, cloud) * band(0.01, 0.16, y);
  vec3 cDark = mix(vec3(0.42, 0.48, 0.58), vec3(0.74, 0.64, 0.56), pow(s, 2.5));
  vec3 cLit = (uLight == 1) ? vec3(1.22, 1.22, 1.18) : vec3(1.32, 1.10, 0.84);
  c = mix(c, mix(cDark, cLit, band(0.45, 0.68, cloud) * (0.55 + 0.45 * (s * s))), vapor * 0.90);
  c += vec3(0.70, 0.48, 0.22) * pow(s, 24.0) + vec3(3.2, 2.5, 1.7) * band(0.99965, 0.99995, s);
  return c;
}

// Stephen Hill, ACES fitted transform (Baking Lab, MIT)
vec3 aces(vec3 x) {
  const mat3 m1 = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777);
  const mat3 m2 = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602);
  vec3 v = m1 * x;
  vec3 a = v * (v + 0.0245786) - 0.000090537;
  vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(m2 * (a / b), 0.0, 1.0);
}

float arrowMask(vec2 p, vec2 center, vec2 dir) {
  vec2 perp = vec2(-dir.y, dir.x);
  vec2 rel = p - center;
  float along = dot(rel, dir);
  float across = abs(dot(rel, perp));
  float shaft = step(-1.8, along) * step(along, 0.4) * step(across, 0.35);
  float head  = step(0.2, along) * step(along, 2.0) * step(across, (2.0 - along) * 0.72);
  return max(shaft, head);
}

vec3 debugTopology(vec2 q, float ground, float level) {
  float clearance = ground - level;
  vec3 c;
  if (clearance < -0.35)       c = vec3(0.05, 0.20, 0.46);
  else if (clearance < 0.0)    c = vec3(0.08, 0.56, 0.66);
  else if (clearance < 0.45)   c = vec3(0.68, 0.52, 0.28);
  else if (ground < 1.10)      c = vec3(0.28, 0.48, 0.24);
  else                         c = vec3(0.95, 0.66, 0.16);

  float contour = abs(fract(ground * 4.0 + 0.5) - 0.5);
  c *= 0.88 + 0.12 * smoothstep(0.04, 0.12, contour);
  if (ground > 1.35) {
    float bar = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(q.x * 2.5));
    c = mix(c, vec3(1.0, 0.88, 0.40), 0.25 * bar);
  }

  float pDist = tilePerimeterDist(q);
  float inTile = step(max(abs(q.x), abs(q.y)), TILE_HALF);
  float collarZone = (1.0 - smoothstep(EDGE_BLEND - 0.25, EDGE_BLEND, pDist)) * inTile;
  float hatch = 0.5 + 0.5 * sin((q.x + q.y) * 3.2);
  c = mix(c, vec3(0.85, 0.90, 0.95), collarZone * (0.14 + 0.08 * hatch));

  float rail = 1.0 - smoothstep(0.14, 0.28, pDist);
  c = mix(c, vec3(0.98, 0.98, 0.96), rail);

  float aS = arrowMask(q, vec2(0.0, -TILE_HALF), vec2(0.0, -1.0));
  float aN = arrowMask(q, vec2(0.0,  TILE_HALF), vec2(0.0, -1.0));
  float bW = step(abs(q.x + TILE_HALF), 1.0) * step(abs(q.y), 1.6);
  float bE = step(abs(q.x - TILE_HALF), 1.0) * step(abs(q.y), 1.6);
  vec2 cr = abs(q);
  float xBar = step(max(cr.x, cr.y), 1.7) * step(abs(cr.x - cr.y), 0.34);

  c = mix(c, vec3(0.15, 0.95, 0.50), aS);
  c = mix(c, vec3(0.15, 0.85, 1.00), aN);
  c = mix(c, vec3(1.00, 0.78, 0.20), max(bW, bE));
  c = mix(c, vec3(0.95, 0.20, 0.18), xBar);

  c *= mix(0.68, 1.0, inTile);
  return c;
}

void main() {
  vec3 eye = EYE, look = LOOK;
  if (uView == 1) {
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
  } else {
    float floorY = max(height(eye.xz), water(eye.xz));
    eye.y = max(eye.y, floorY + 0.75);
  }
  vec3 f = normalize(look - eye);
  vec3 right = normalize(cross(abs(f.y) > 0.999 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), f));
  vec3 up = cross(f, right);
  eye += uSlide * right;
  vec2 uv = (2.0 * gl_FragCoord.xy - uResolution) / uResolution.y;
  vec3 v = normalize(f + 0.50 * (uv.x * right + uv.y * up));
  vec3 sun = normalize(uLight == 1 ? vec3(0.32, 0.90, -0.30)
                                   : uLight == 2 ? vec3(0.84, 0.16, 0.48) : SUN);

  float t = 0.0, lo = 0.0, gap = 0.0;
  bool hit = false;
  float ceiling = 1.72;
  float above = eye.y - ceiling;
  if (above > 0.0)
    t = v.y < -1e-4 ? above / (-v.y) : FAR + 1.0;

  int maxSteps = uReference ? 900 : 420;
  float slopeBound = uReference ? SLOPE * 1.65 : SLOPE;
  for (int i = 0; i < 900; i++) {
    if (i >= maxSteps || t > FAR) break;
    vec3 p = eye + t * v;
    if (p.y > ceiling + 0.02 && v.y >= 0.0) {
      t = FAR + 1.0;
      break;
    }
    gap = p.y - max(height(p.xz), water(p.xz));
    if (gap <= 0.0) {
      hit = true;
      break;
    }
    lo = t;
    float minSt = (uReference ? 0.5 : 1.0) * max(0.022, t * 0.0022);
    float safeSt = gap / (0.16 + max(0.0, -v.y) + slopeBound * length(v.xz));
    t += max(minSt, min(safeSt, FAR * 0.014));
  }

  vec3 sunCol = uLight == 1 ? vec3(1.62, 1.58, 1.48)
                            : uLight == 2 ? vec3(2.55, 1.48, 0.76) : vec3(2.35, 1.62, 0.96);
  vec3 skyAmb = uLight == 1 ? vec3(0.30, 0.38, 0.50) : vec3(0.22, 0.32, 0.46);
  vec3 color = sky(v, sun);

  if (hit) {
    for (int i = 0; i < 7; i++) {
      float m = (t + lo) * 0.5;
      vec3 p = eye + m * v;
      if (p.y > max(height(p.xz), water(p.xz))) lo = m;
      else t = m;
    }
    vec3 p = eye + t * v;
    vec2 q = p.xz;
    float ground = height(q), level = water(q), depth = max(0.0, level - ground);
    float footprint = max(0.0001, t / uResolution.y);
    float e = max(0.028, footprint * 0.72);
    vec2 dx = vec2(e, 0.0);
    float hx = height(q + dx) - height(q - dx);
    float hz = height(q + dx.yx) - height(q - dx.yx);
    vec3 normal = normalize(vec3(-hx, 2.0 * e, -hz));

    if (uDebug == 1) {
      float ndg = max(dot(normal, sun), 0.0);
      float hemi = 0.25 + 0.75 * normal.y;
      float slopeInk = 1.0 - 0.38 * (1.0 - normal.y);
      float contour = 1.0 - 0.18 * (1.0 - smoothstep(0.03, 0.09, abs(fract(ground * 3.0 + 0.5) - 0.5)));
      float gVal = (0.14 * hemi + 0.72 * ndg) * slopeInk * contour;
      if (depth > 0.0) {
        float wShade = mix(0.24, 0.09, 1.0 - exp(-depth / 0.55));
        float rim = 1.0 - smoothstep(0.0, 0.09, depth);
        gVal = mix(wShade, gVal, rim * 0.65) + 0.09 * rim;
      }
      float haze = 1.0 - exp(-t / (HAZE * 0.85));
      gVal = mix(gVal, 0.66, haze * 0.55);
      color = vec3(clamp(gVal, 0.04, 0.94));
    } else if (uDebug == 2) {
      vec3 dCol = debugTopology(q, ground, level);
      float nd = 0.55 + 0.45 * max(dot(normal, sun), 0.0);
      float haze = 1.0 - exp(-t / (HAZE * 1.2));
      color = mix(dCol * nd, vec3(0.14, 0.18, 0.22), haze * 0.45);
    } else {
      vec3 albedo = material(vec3(q.x, ground, q.y), normal, footprint);
      float grain = fb(q / (UNIT * 0.027));
      float bumpScale = UNIT * 0.025;
      vec2 b = q / bumpScale + vec2(p.y / bumpScale * 0.65, 0.0);
      float fade = 1.0 - band(0.12, 0.80, footprint / bumpScale);
      normal = normalize(normal + fade * 0.24 * vec3(
          n(b + 0.1) - n(b - 0.1), 0.0, n(b + vec2(0.1, -0.1)) - n(b - vec2(0.1, -0.1))));
      albedo *= 0.88 + 0.19 * grain + 0.12 * (n(b * 6.0) - 0.5) * (1.0 - band(0.03, 0.18, footprint / bumpScale));
      float lw = leveeWeightAt(leveeDist(q));
      albedo *= 1.0 + 0.78 * blades(q, footprint) * band(0.54, 0.82, p.y) * (1.0 - band(0.55, 0.90, lw));

      float vis = 1.0;
      float reach = 0.25;
      for (int i = 0; i < 48; i++) {
        vec3 a = p + sun * reach;
        if (a.y > ceiling + 0.04) break;
        float g = a.y - height(a.xz);
        vis = min(vis, sat(0.5 + g / (0.06 + reach * 0.055)));
        if (vis < 0.001) break;
        reach += clamp(g * 0.58, reach * 0.10 + 0.08, reach * 0.26 + 0.65);
      }
      float nd = max(dot(normal, sun), 0.0);
      vec3 illum = skyAmb * (0.45 + 0.55 * normal.y) + sunCol * nd * vis;
      color = albedo * illum;

      float wetMud = (1.0 - band(0.50, 0.80, ground)) * (1.0 - band(0.03, 0.62, ground - level)) * (1.0 - lw);
      vec3 hv = normalize(sun - v);
      color += sunCol * pow(max(dot(normal, hv), 0.0), 48.0) * wetMud * vis * 0.58;
      float swardBack = band(0.55, 0.84, ground) * (1.0 - band(0.50, 0.85, lw)) * pow(sat(dot(v, sun)), 3.2) * vis;
      color += albedo * vec3(1.5, 1.3, 0.5) * swardBack * 0.48;

      if (depth > 0.0) {
        vec2 w = q / WAVE;
        float phase = w.x + 1.65 * w.y + 3.6 * n(w * 0.14) - uTime * 1.15;
        float shoreWave = sin(depth * 24.0 - uTime * 2.2) * exp(-depth * 3.8) * 0.032;
        float amp = 0.22 * (1.0 - band(0.12, 0.78, footprint / WAVE));
        vec3 wn = normalize(vec3(
            (0.028 * cos(phase) + 0.030 * (n(w * 2.1) - 0.5) + shoreWave * normal.x) * amp,
            1.0,
            (0.038 * cos(phase) + 0.022 * sin(w.y * 3.1 + uTime) + shoreWave * normal.z) * amp));
        vec3 refl = reflect(v, wn);
        vec3 reflected = sky(refl, sun);
        float fres = 0.04 + 0.92 * pow(1.0 - sat(dot(-v, wn)), 5.0);
        vec3 bedLit = mix(color * 0.56, WATERC * (skyAmb + sunCol * 0.36), 1.0 - exp(-depth / WDEPTH));
        color = mix(bedLit, reflected * (0.72 + 0.28 * vis), fres) +
                sunCol * pow(max(dot(refl, sun), 0.0), 620.0) * vis * 1.45;
        color = mix(albedo * illum * 0.68, color, band(0.0, WDEPTH * 0.09, depth));
      }

      float haze = 1.0 - exp(-t / HAZE);
      color = mix(color, sky(vec3(v.x, 0.035, v.z), sun) * 0.90, haze);
    }
  } else if (uDebug == 1) {
    float gSky = mix(0.72, 0.36, pow(sat(max(v.y, 0.0)), 0.55));
    color = vec3(gSky);
  } else if (uDebug == 2) {
    color = mix(vec3(0.14, 0.18, 0.22), vec3(0.08, 0.11, 0.15), sat(v.y * 2.5));
  }

  if (uDebug == 0)
    color = aces(color * 1.05);
  fragColor = vec4(pow(max(color, 0.0), vec3(1.0 / 2.2)), 1.0);
}
