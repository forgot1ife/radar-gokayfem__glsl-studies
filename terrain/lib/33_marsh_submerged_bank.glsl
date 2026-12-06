#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-terrain-lib-33-marsh-submerged-bank
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// ACES fitted transform by Stephen Hill, published in Baking Lab (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// Salt-marsh submerged bank tile fixture: intertidal ebb-tidal mudbank shoal (-0.10 m) transitioning
// between a narrow North tidal creek inlet (-0.86 m) and a broad South open-water estuary mouth (-0.62 m)
// while a continuous curved deep thalweg keeps drainage unobstructed. Submerged at test tide (+0.18 m),
// emerging as glistening rippled wet mudflats at low tide (-0.24 m).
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
const float OW_FLOOR_W    = 6.50;  // open-water socket flat floor half-width (m)
const float OW_HALF_W     = 12.50; // open-water socket bank taper half-width (m)
const float H_BED         = -0.86; // channel thalweg elevation (m)
const float H_OPEN        = -0.62; // open-water basin bed elevation (m)
const float H_SHOAL       = -0.10; // intertidal submerged mudbank shelf elevation (m)
const float H_BANK        = 0.86;  // salt-marsh plain elevation (m)
const float W_TEST        = 0.18;  // reference test-tide water elevation (m)
const float W_AMP         = 0.42;  // tide swing for uTide in [-1, 1]

const float UNIT = 23.0, FAR = 900.0, SLOPE = 2.8, HAZE = 1150.0, WAVE = 0.82, WDEPTH = 0.56;
const vec3 WATERC  = vec3(0.042, 0.102, 0.098);
const vec3 EYE     = vec3(-16.0, 9.2, -26.5);
const vec3 LOOK    = vec3(1.2, 0.35, 8.0);
const vec3 CLOSE   = vec3(-5.0, 3.0, -12.5);
const vec3 CLOOK   = vec3(2.8, -0.05, 1.0);
const vec3 REVERSE = vec3(14.5, 9.2, 26.5);
const vec3 RLOOK   = vec3(-0.5, 0.30, -8.0);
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

float water(vec2 p) {
  return W_TEST + W_AMP * clamp(uTide, -1.0, 1.0);
}

// Compute the estuary funnel and organic submerged ebb-tidal mudbank shoal shelf.
// Guarantees exact boundary match:
//   S (z = -16): openProfile(abs(x))   with dh/dz = 0
//   N (z = +16): channelProfile(abs(x)) with dh/dz = 0
//   W/E (x = +/-16): H_BANK (+0.86 m)  with dh/dx = 0
void bankField(vec2 p, out float baseH, out float shoalW, out float dRel, out float halfW) {
  float v = smoother(-11.5, 11.5, p.y); // 0 at South open-water -> 1 at North channel
  float winIn = tileInteriorWindow(p);

  // Smooth organic exterior estuary widening (gentle curve, zero V-kink) & North meandering creek
  float bayOut = 0.0;
  float bayMeander = 0.0;
  if (p.y < -TILE_HALF) {
    bayOut = smoother(TILE_HALF, TILE_HALF + 64.0, -p.y);
    float bM = smoother(TILE_HALF, TILE_HALF + 16.0, -p.y);
    bayMeander = (4.5 * sin(0.038 * (p.y + TILE_HALF)) +
                  (bM > 0.0001 ? 2.8 * (fb(p * 0.032 + 2.0) - 0.5) : 0.0)) * bM;
  }
  float nAxis = 0.0;
  if (p.y > TILE_HALF) {
    float nOut = smoother(TILE_HALF, TILE_HALF + 8.0, p.y);
    nAxis = (3.4 * sin(0.062 * (p.y - TILE_HALF)) +
             (nOut > 0.0001 ? 1.4 * (fb(p * 0.044 + 4.0) - 0.5) : 0.0)) * nOut;
  }

  float cxIn = (v > 0.0001 && v < 0.9999)
      ? -2.6 * sin(3.14159265 * v) * smoother(0.0, 0.25, v) * smoother(1.0, 0.75, v)
      : 0.0;
  float cx = cxIn + nAxis + bayMeander;

  float floorW = mix(OW_FLOOR_W, CH_FLOOR_W, v) + 18.0 * bayOut;
  halfW        = mix(OW_HALF_W,  CH_HALF_W,  v) + 26.0 * bayOut;
  float bedH   = mix(H_OPEN,     H_BED,      v) - 0.10 * bayOut;

  float bankWarp = 0.0;
  if (winIn > 0.0001) {
    bankWarp = (fb(p * 0.11 + vec2(3.7, 8.2)) - 0.5) * 1.5 * winIn;
  }
  float xRel = abs(p.x - cx + bankWarp * smoother(0.35, 0.95, abs(p.x - cx) / max(halfW, 1.0)));
  dRel = xRel;

  float funnel = mix(bedH, H_BANK, smoother(floorW, halfW, xRel));

  shoalW = 0.0;
  if (winIn > 0.0001) {
    // Organic curved ebb-tidal mudbank shoal shelf hugging the inner-east shoulder of the widening mouth
    vec2 sp = p + winIn * vec2(fb(p * 0.16 + vec2(2.1, 6.4)) - 0.5,
                               fb(p * 0.16 + vec2(8.3, 1.5)) - 0.5) * 2.4;
    float spineX = 3.8 - 0.20 * sp.y;
    float along = clamp((sp.y + 10.2) / 14.5, 0.0, 1.0);
    float widthEnv = sin(3.14159265 * along);
    float dShelf = abs(sp.x - spineX) / max(1.9 + 3.4 * widthEnv, 0.5);
    float endEnv = smoother(-11.2, -7.8, sp.y) * (1.0 - smoother(1.8, 6.2, sp.y));
    float mainShoal = (1.0 - smoother(0.32, 1.02, dShelf)) * endEnv;

    float westSpineX = -6.2 + 0.18 * (sp.y + 7.5);
    float dWest = length((sp - vec2(westSpineX, -7.2)) / vec2(2.6, 5.2));
    float westSpit = (1.0 - smoother(0.30, 1.0, dWest)) * 0.72;

    float dThalweg = abs(p.x - (cx - 0.7));
    float thalwegClear = smoother(1.85, 3.65, dThalweg);
    shoalW = sat(max(mainShoal, westSpit) * thalwegClear * winIn);
  } else if (p.y < -24.0) {
    float bayBarMask = smoother(24.0, 44.0, -p.y) * (1.0 - smoother(10.0, 30.0, abs(p.x - bayMeander)));
    if (bayBarMask > 0.0001) {
      shoalW = band(0.46, 0.72, fb(p * vec2(0.055, 0.085) + vec2(1.4, 3.1))) * bayBarMask * 0.58;
    }
  }

  float targetShoal = max(funnel, H_SHOAL);
  baseH = mix(funnel, min(targetShoal, H_BANK), shoalW);
}

float height(vec2 p) {
  float base, shoalW, dRel, halfW;
  bankField(p, base, shoalW, dRel, halfW);
  float bWin = breakupWindow(p);
  if (bWin <= 0.0001) return base;

  float delta = 0.0;
  if (shoalW > 0.0001) {
    float ripplePhase = p.y * 2.8 + 0.65 * p.x + 2.2 * fb(p * 0.25);
    delta += (0.045 * sin(ripplePhase) + 0.032 * (fb(p * 0.95) - 0.5)) * shoalW;
  }

  float bankBand = smoother(halfW * 0.58, halfW * 0.85, dRel) *
                   (1.0 - smoother(halfW * 0.92, halfW + 2.2, dRel));
  if (bankBand > 0.0001) {
    delta += (fb(p * 0.42 + vec2(6.3, 2.1)) - 0.5) * 0.18 * bankBand;
  }

  float plainMask = smoother(halfW * 0.88, halfW + 1.5, dRel);
  if (plainMask > 0.0001) {
    delta += (0.09 * (fb(p * 0.22) - 0.48) + 0.06 * (fb(p * 0.88) - 0.5) +
              0.045 * (ridge(p * vec2(2.4, 1.8)) - 0.5)) * plainMask;
  }

  return base + bWin * delta;
}

vec3 material(vec3 p, vec3 N, float px) {
  float f = fb(p.xz * 1.9);
  float wrack = fb(p.xz * 0.14 + vec2(3.0, 1.0));
  float base, shoalW, dRel, halfW;
  bankField(p.xz, base, shoalW, dRel, halfW);

  float grass = band(0.48, 0.82, p.y + 0.18 * (f - 0.5));
  vec3 cordgrass = mix(vec3(0.088, 0.138, 0.036), vec3(0.38, 0.285, 0.082), sat(wrack + 0.30 * (f - 0.5)));
  vec3 glasswort = vec3(0.26, 0.108, 0.052);
  vec3 sward = mix(cordgrass, glasswort, band(0.54, 0.80, fb(p.xz * 0.10 + 4.0)) * 0.46);

  // Warm golden-ochre estuarine silt on the submerged mudbank shelf vs darker organic channel mud
  float dryMud = band(0.03, 0.52, p.y - water(p.xz));
  vec3 darkMud  = mix(vec3(0.068, 0.056, 0.043), vec3(0.185, 0.148, 0.100), f) * (0.52 + 0.48 * dryMud);
  float ripMark = 0.5 + 0.5 * sin(p.z * 2.8 + 0.65 * p.x + 2.2 * fb(p.xz * 0.25));
  vec3 shoalSilt = mix(vec3(0.22, 0.18, 0.115), vec3(0.42, 0.34, 0.20), 0.55 * fb(p.xz * 1.2 + vec2(2.0, 5.0)) + 0.45 * ripMark);
  vec3 mud = mix(darkMud, shoalSilt, shoalW * 0.88);
  return mix(mud, sward, grass);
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
  if (clearance < -0.45)       c = vec3(0.05, 0.19, 0.48);
  else if (clearance < 0.0)    c = vec3(0.12, 0.72, 0.76);
  else if (clearance < 0.45)   c = vec3(0.74, 0.56, 0.28);
  else                         c = vec3(0.28, 0.48, 0.24);

  float contour = abs(fract(ground * 4.0 + 0.5) - 0.5);
  c *= 0.88 + 0.12 * smoothstep(0.04, 0.12, contour);

  float pDist = tilePerimeterDist(q);
  float inTile = step(max(abs(q.x), abs(q.y)), TILE_HALF);
  float collarZone = (1.0 - smoothstep(EDGE_BLEND - 0.25, EDGE_BLEND, pDist)) * inTile;
  float hatch = 0.5 + 0.5 * sin((q.x + q.y) * 3.2);
  c = mix(c, vec3(0.85, 0.90, 0.95), collarZone * (0.14 + 0.08 * hatch));

  float rail = 1.0 - smoothstep(0.14, 0.28, pDist);
  c = mix(c, vec3(0.98, 0.98, 0.96), rail);

  float aN = arrowMask(q, vec2(0.0, TILE_HALF), vec2(0.0, -1.0));
  float bS = step(abs(q.y + TILE_HALF), 0.75) * step(abs(q.x), OW_FLOOR_W);
  float mW = 1.0 - smoothstep(0.8, 1.15, length(q - vec2(-TILE_HALF, 0.0)));
  float mE = 1.0 - smoothstep(0.8, 1.15, length(q - vec2( TILE_HALF, 0.0)));

  c = mix(c, vec3(0.15, 0.85, 1.00), aN);
  c = mix(c, vec3(0.22, 0.52, 1.00), bS * 0.85);
  c = mix(c, vec3(0.88, 0.72, 0.42), max(mW, mE));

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
  float ceiling = 1.30;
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
        float wShade = mix(0.42, 0.10, 1.0 - exp(-depth / 0.45));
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
      albedo *= 1.0 + 0.82 * blades(q, footprint) * band(0.54, 0.82, p.y);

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

      float wetMud = (1.0 - band(0.50, 0.80, ground)) * (1.0 - band(0.03, 0.65, ground - level));
      vec3 hv = normalize(sun - v);
      color += sunCol * pow(max(dot(normal, hv), 0.0), 48.0) * wetMud * vis * 0.60;
      float swardBack = band(0.55, 0.84, ground) * pow(sat(dot(v, sun)), 3.2) * vis;
      color += albedo * vec3(1.5, 1.3, 0.5) * swardBack * 0.52;

      if (depth > 0.0) {
        vec2 w = q / WAVE;
        float phase = w.x + 1.55 * w.y + 3.4 * n(w * 0.14) - uTime * 1.15;
        float shoalBand = exp(-depth * 3.4);
        float shoreWave = sin(depth * 22.0 - uTime * 2.4) * shoalBand * 0.045;
        float amp = 0.22 * (1.0 - band(0.12, 0.78, footprint / WAVE));
        vec3 wn = normalize(vec3(
            (0.026 * cos(phase) + 0.028 * (n(w * 2.1) - 0.5) + shoreWave * normal.x) * amp,
            1.0,
            (0.036 * cos(phase) + 0.020 * sin(w.y * 3.1 + uTime) + shoreWave * normal.z) * amp));
        vec3 refl = reflect(v, wn);
        vec3 reflected = sky(refl, sun);
        // Slightly moderated Fresnel over shallow shoal so golden submerged silt ripples shine through clearly
        float fres = (0.04 + 0.86 * pow(1.0 - sat(dot(-v, wn)), 5.0)) * mix(0.48, 1.0, band(0.14, 0.58, depth));
        vec3 shallowTint = vec3(0.18, 0.25, 0.15) * (skyAmb + sunCol * 0.48);
        vec3 deepTint    = WATERC * (skyAmb + sunCol * 0.34);
        vec3 waterBody   = mix(shallowTint, deepTint, 1.0 - exp(-depth / 0.46));
        vec3 refracted   = mix(color * 0.92, waterBody, 1.0 - exp(-depth / (WDEPTH * 1.12)));
        float crestShimmer = band(0.32, 0.04, depth) * band(0.0, 0.04, depth) * 0.07;
        color = mix(refracted, reflected * (0.72 + 0.28 * vis), fres) +
                sunCol * pow(max(dot(refl, sun), 0.0), 620.0) * vis * 1.45 +
                vec3(0.85, 0.90, 0.88) * crestShimmer;
        color = mix(albedo * illum * 0.72, color, band(0.0, WDEPTH * 0.08, depth));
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
