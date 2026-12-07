#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-plants-lib-18-fern-crozier-unfurling
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// Smooth minimum/maximum, tetrahedral SDF normals, and clearance-to-travel soft shadows adapted from Inigo Quilez (MIT).
// ACES Filmic tone mapping curve adapted from Krzysztof Narkowicz (CC0/MIT).
// Botanical reference: Circinate vernation of Matteuccia struthiopteris / Dryopteris filix-mas fiddleheads.
//
// 18 · fern_crozier_unfurling — Circinate vernation of a rising fern fiddlehead
// =============================================================================
// Analytical logarithmic spiral + C1-continuous arched stipe with adaxial
// vascular groove, bilateral paired pinnae transitioning from nestled inner
// sub-coils into arching serrated pinnatifid leaflets, overlapping papery
// copper-sienna ramenta chaff scales, silvery trichome fuzz, and Beer-Lambert
// botanical subsurface scattering.
//
// Standard Uniforms:
//   uResolution : viewport dimensions in pixels
//   uTime       : elapsed seconds (6.0 s seamless loop; Hero sampled at t = 1.2)
//   uOpen       : 0.0 = tightly coiled emerging crozier; 1.0 = extended unfurled frond
//   uLightMode  : 0 = Hero woodland sunbeam, 1 = Neutral Grayscale (R==G==B),
//                 2 = Grazing raking relief, 3 = Strong backlit SSS translucency
//   uCamMode    : 0 = Hero 3/4 framing, 1 = ~2.5x Macro spiral heart close-up

precision highp float;
precision highp int;

uniform vec2  uResolution;
uniform float uTime;
uniform float uOpen;
uniform int   uLightMode;
uniform int   uCamMode;

out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// -----------------------------------------------------------------------------
// Math, Hash & Procedural Noise (Hoskins Hash without Sine)
// -----------------------------------------------------------------------------

float sat(float x) {
    return clamp(x, 0.0, 1.0);
}

mat2 rot2(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}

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

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = p - i;
    vec3 u = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i);
    float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
    float nx00 = mix(n000, n100, u.x);
    float nx10 = mix(n010, n110, u.x);
    float nx01 = mix(n001, n101, u.x);
    float nx11 = mix(n011, n111, u.x);
    return mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
}

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 m = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += a * noise2(p);
        p = m * p * 2.03 + vec2(17.1, 31.7);
        a *= 0.5;
    }
    return v;
}

float fbm3(vec3 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * noise3(p);
        p = p * 2.05 + vec3(13.7, 29.3, 19.1);
        a *= 0.5;
    }
    return v;
}

// Smooth minimum & maximum (Inigo Quilez)
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

// ACES Filmic Tone Mapping (Krzysztof Narkowicz)
vec3 acesToneMap(vec3 x) {
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

// -----------------------------------------------------------------------------
// Circinate Vernation State & Analytical Spine Parameterization
// -----------------------------------------------------------------------------

struct CrozierState {
    float uncurl;      // 0.0 = tight emerging crozier, 1.0 = extended unfurled frond
    float sway;        // gentle breeze sway angle
    float bSpiral;     // logarithmic growth decay b
    float r0;          // spiral radius at theta = 0
    float phi0;        // spiral entry azimuth offset
    float thetaMax;    // total spiral coil angle (radians)
    float lSpInf;      // infinite spiral arc-length constant
    float lSpMax;      // finite spiral arc-length
    float lStipe;      // approximate stipe arc-length
    float lTotal;      // total frond spine arc-length from tip to base
    vec2  spiralC;     // 2D XY center of logarithmic spiral
    vec2  pBase;       // 2D XY stipe emergence point in mound
    vec2  pJunc;       // 2D XY C1 junction between stipe and spiral (theta = 0)
    vec2  tJunc;       // unit tangent at junction (entering spiral)
    vec2  b0, b1, b2, b3; // cubic Bezier control points for rising stipe
};

CrozierState buildCrozierState(float time, float openAmt) {
    CrozierState st;
    float phase = fract(time / 6.0);
    // Seamless 6.0s periodic loop: trough near t=1.2 (phase=0.20) for tight iconic crozier,
    // clearly unfurling by t=2.2 (phase=0.367), while uOpen=1.0 extends much further.
    float curlWave = 0.5 - 0.5 * cos(TAU * (phase - 0.18));
    st.uncurl = clamp(0.45 * curlWave + 0.72 * sat(openAmt), 0.0, 1.0);
    st.sway = sin(TAU * (phase - 0.20)) * 0.038;

    st.bSpiral = 0.142;
    st.r0 = mix(0.35, 0.38, st.uncurl);
    st.phi0 = mix(0.06, -0.20, st.uncurl);
    st.thetaMax = mix(2.34 * TAU, 1.08 * TAU, st.uncurl);

    float sec = sqrt(1.0 + st.bSpiral * st.bSpiral);
    st.lSpInf = st.r0 * sec / st.bSpiral;
    st.lSpMax = st.lSpInf * (1.0 - exp(-st.bSpiral * st.thetaMax));

    // Total frond length elongates naturally as the fiddlehead rises
    st.lTotal = mix(3.14, 3.82, st.uncurl);
    st.lStipe = max(st.lTotal - st.lSpMax, 0.55);

    // Spiral center rises and gracefully arches forward as stipe elongates
    st.spiralC = vec2(mix(-0.15, -0.02, st.uncurl), mix(0.84, 1.72, st.uncurl));
    st.pBase = vec2(0.11, -0.06);

    vec2 rad0 = vec2(cos(st.phi0), sin(st.phi0));
    st.pJunc = st.spiralC + st.r0 * rad0;
    st.tJunc = normalize(vec2(
        -st.bSpiral * rad0.x - rad0.y,
        -st.bSpiral * rad0.y + rad0.x
    ));

    vec2 tBase = normalize(vec2(-0.04, 1.0));
    float handle = st.lStipe * 0.37;
    st.b0 = st.pBase;
    st.b1 = st.pBase + tBase * handle;
    st.b2 = st.pJunc - st.tJunc * handle;
    st.b3 = st.pJunc;
    return st;
}

vec3 toCrozierPlane(vec3 p, CrozierState st) {
    float h = max(p.y, 0.0);
    float zBow = 0.046 * sin(h * 1.9) - 0.028 * h * st.uncurl;
    p.z -= zBow;
    float swayAng = st.sway * smoothstep(0.0, 1.35, h);
    p.xy = rot2(swayAng) * p.xy;
    p.xz = rot2(st.sway * 0.55 * smoothstep(0.0, 1.45, h)) * p.xz;
    return p;
}

void evalSpiral(float th, CrozierState st, out vec2 pos, out vec2 d1, out vec2 d2) {
    float a = th + st.phi0;
    float c = cos(a);
    float s = sin(a);
    float r = st.r0 * exp(-st.bSpiral * th);
    vec2 radial = vec2(c, s);
    vec2 tang = vec2(-s, c);
    pos = st.spiralC + r * radial;
    d1 = r * (-st.bSpiral * radial + tang);
    d2 = r * ((st.bSpiral * st.bSpiral - 1.0) * radial - 2.0 * st.bSpiral * tang);
}

void evalBezier(float t, CrozierState st, out vec2 pos, out vec2 d1, out vec2 d2) {
    float u = 1.0 - t;
    pos = u * u * u * st.b0 + 3.0 * u * u * t * st.b1 + 3.0 * u * t * t * st.b2 + t * t * t * st.b3;
    d1  = 3.0 * u * u * (st.b1 - st.b0) + 6.0 * u * t * (st.b2 - st.b1) + 3.0 * t * t * (st.b3 - st.b2);
    d2  = 6.0 * u * (st.b2 - 2.0 * st.b1 + st.b0) + 6.0 * t * (st.b3 - 2.0 * st.b2 + st.b1);
}

float stipeArcFromJunc(float t, CrozierState st) {
    float len = 1.0 - t;
    if (len <= 1e-5) return 0.0;
    float tA = t + len * 0.1127017;
    float tB = t + len * 0.5000000;
    float tC = t + len * 0.8872983;
    vec2 p, d1, d2;
    evalBezier(tA, st, p, d1, d2); float sA = length(d1);
    evalBezier(tB, st, p, d1, d2); float sB = length(d1);
    evalBezier(tC, st, p, d1, d2); float sC = length(d1);
    return len * (0.2777778 * sA + 0.4444444 * sB + 0.2777778 * sC);
}

void evalSpineAtSTip(float sTip, CrozierState st, out vec2 pos, out vec2 T, out vec2 N_in, out bool onSpiral) {
    if (sTip <= st.lSpMax) {
        onSpiral = true;
        float sFromJunc = st.lSpMax - sTip;
        float expTerm = max(1.0 - sFromJunc / st.lSpInf, 1e-4);
        float th = clamp(-log(expTerm) / st.bSpiral, 0.0, st.thetaMax);
        vec2 d1, d2;
        evalSpiral(th, st, pos, d1, d2);
        T = normalize(d1);
    } else {
        onSpiral = false;
        float sDown = sTip - st.lSpMax;
        float t = clamp(1.0 - sDown / st.lStipe, 0.0, 1.0);
        float curS = stipeArcFromJunc(t, st);
        vec2 d1, d2;
        evalBezier(t, st, pos, d1, d2);
        float spd = max(length(d1), 0.1);
        t = clamp(t - (sDown - curS) / spd, 0.0, 1.0);
        evalBezier(t, st, pos, d1, d2);
        T = normalize(d1);
    }
    N_in = vec2(-T.y, T.x);
}

struct SpineHit {
    float dist2D;
    float sTip;
    float theta;
    vec2  pos;
    vec2  T;
    vec2  N_in;
    float signedIn;
};

SpineHit closestOnSpine(vec2 q, CrozierState st) {
    SpineHit best;
    best.dist2D = 1e6;
    best.sTip = 0.0;
    best.theta = 0.0;
    best.pos = st.pJunc;
    best.T = st.tJunc;
    best.N_in = vec2(-st.tJunc.y, st.tJunc.x);
    best.signedIn = 0.0;

    // O(1) logarithmic spiral turn lookup (k-1..k+1) + 2 Newton steps
    vec2 rel = q - st.spiralC;
    float rho = max(length(rel), 1e-5);
    float phi = atan(rel.y, rel.x) - st.phi0;
    float phiWrap = mod(phi, TAU);
    float thEst = -log(max(rho / st.r0, 1e-4)) / st.bSpiral;
    int kCenter = clamp(int(floor((thEst - phiWrap) / TAU + 0.5)), 0, 2);

    for (int dk = -1; dk <= 1; dk++) {
        int k = kCenter + dk;
        if (k < 0 || k > 2) continue;
        float th = clamp(phiWrap + float(k) * TAU, 0.0, st.thetaMax);

        for (int it = 0; it < 2; it++) {
            vec2 pS, d1, d2;
            evalSpiral(th, st, pS, d1, d2);
            vec2 diff = pS - q;
            float denom = max(dot(d1, d1) + dot(diff, d2), 0.25 * dot(d1, d1) + 1e-5);
            th = clamp(th - dot(diff, d1) / denom, 0.0, st.thetaMax);
        }

        vec2 pS, d1, d2;
        evalSpiral(th, st, pS, d1, d2);
        float d = length(q - pS);
        if (d < best.dist2D) {
            best.dist2D = d;
            best.theta = th;
            float sFromJunc = st.lSpInf * (1.0 - exp(-st.bSpiral * th));
            best.sTip = max(st.lSpMax - sFromJunc, 0.0);
            best.pos = pS;
            best.T = normalize(d1);
            best.N_in = vec2(-best.T.y, best.T.x);
            best.signedIn = dot(q - pS, best.N_in);
        }
    }

    // Rising arched stipe (cubic Bezier) candidate
    float tSt = clamp((q.y - st.b0.y) / max(st.b3.y - st.b0.y, 0.1), 0.0, 1.0);
    for (int it = 0; it < 3; it++) {
        vec2 pB, d1, d2;
        evalBezier(tSt, st, pB, d1, d2);
        vec2 diff = pB - q;
        float denom = max(dot(d1, d1) + dot(diff, d2), 0.25 * dot(d1, d1) + 1e-5);
        tSt = clamp(tSt - dot(diff, d1) / denom, 0.0, 1.0);
    }
    vec2 pB, d1, d2;
    evalBezier(tSt, st, pB, d1, d2);
    float dB = length(q - pB);
    if (dB < best.dist2D) {
        best.dist2D = dB;
        best.theta = -1.0 * (1.0 - tSt);
        best.sTip = st.lSpMax + stipeArcFromJunc(tSt, st);
        best.pos = pB;
        best.T = normalize(d1);
        best.N_in = vec2(-best.T.y, best.T.x);
        best.signedIn = dot(q - pB, best.N_in);
    }

    return best;
}

// -----------------------------------------------------------------------------
// Broad Overlapping Papery Ramenta Chaff Bracts (Aspect-Matched Shingles)
// -----------------------------------------------------------------------------

float evalScaleLayer(vec2 uv, out float edgeOut, out float idHash) {
    vec2 rowShift = vec2(0.5 * mod(floor(uv.y), 2.0), 0.0);
    vec2 p = uv + rowShift;
    vec2 cell = floor(p);
    vec2 f = fract(p);

    vec2 rnd = hash22(cell);
    idHash = rnd.x;

    // Broad ovate-triangular papery bract tapering cleanly to an acuminate tip
    float cx = 0.5 + (rnd.x - 0.5) * 0.26;
    float fy = f.y;
    float halfW = mix(0.68, 0.06, pow(sat(fy), 0.85)) * (0.82 + 0.34 * rnd.y);
    float xDist = abs(f.x - cx) / max(halfW, 0.05);

    float inTip = 1.0 - smoothstep(0.75, 1.02, fy);
    float inSide = 1.0 - smoothstep(0.65, 1.02, xDist);
    float inScale = inTip * inSide;

    // Gentle outward shingle flare toward tip
    float lift = pow(sat(fy), 1.18) * inScale;
    edgeOut = sat(smoothstep(0.52, 0.96, xDist) + smoothstep(0.60, 0.96, fy)) * inScale;
    return lift;
}

float ramentaPattern(float sTip, float ang, CrozierState st, out float scaleEdge, out float scaleColorMix) {
    float spiralFade = smoothstep(0.22, 0.95, sTip);
    float abaxialMask = smoothstep(-0.32, 0.45, -cos(ang));
    float stipeZone = smoothstep(st.lSpMax - 0.25, st.lSpMax + 0.45, sTip);
    float coverage = spiralFade * mix(abaxialMask * 0.90, 1.0, stipeZone);

    if (coverage < 0.01) {
        scaleEdge = 0.0;
        scaleColorMix = 0.0;
        return 0.0;
    }

    // Aspect-matched broad shingles (~1.5:1 height:width, ~8 bracts around circumference)
    float warp = fbm2(vec2(ang * 1.2, sTip * 3.0)) - 0.5;
    vec2 uvA = vec2(ang * (7.5 / TAU) + warp * 0.35, -sTip * 20.0 + warp * 0.45);
    vec2 uvB = vec2(ang * (7.5 / TAU) + 0.50 + warp * 0.35, -sTip * 20.0 + 0.48);

    float eA, eB, hA, hB;
    float lA = evalScaleLayer(uvA, eA, hA);
    float lB = evalScaleLayer(uvB, eB, hB);

    float useB = smoothstep(lA - 0.08, lA + 0.08, lB);
    float lift = max(lA, lB);
    scaleEdge = mix(eA, eB, useB) * coverage;

    // Chaff bract presence: dense overlapping mantle at base, scattered papery flakes higher up
    float bractRand = mix(hA, hB, useB);
    float bractPop = smoothstep(0.18, 0.55, bractRand + 0.48 * stipeZone);
    scaleColorMix = coverage * smoothstep(0.03, 0.24, lift) * mix(bractPop, 1.0, 0.35);

    float striae = 0.14 * sin(uvA.x * 12.0 + hA * 6.28) * smoothstep(0.1, 0.5, lift);
    return coverage * (lift * 0.86 + striae * 0.14);
}

// -----------------------------------------------------------------------------
// Bilateral Paired Pinna Geometry (Coiled Sub-Whorls -> Arching Serrated Leaflets)
// -----------------------------------------------------------------------------

const int NUM_PINNA = 24;
const float PINNA_S_MIN = 0.16;
const float PINNA_S_MAX = 2.76;

float pinnaSTip(int j) {
    float u = float(j) / float(NUM_PINNA - 1);
    return mix(PINNA_S_MIN, PINNA_S_MAX, pow(u, 1.12));
}

float pinnaIndexEst(float sTip) {
    float norm = clamp((sTip - PINNA_S_MIN) / (PINNA_S_MAX - PINNA_S_MIN), 0.0, 1.0);
    return pow(norm, 1.0 / 1.12) * float(NUM_PINNA - 1);
}

float evalSinglePinnaSDF(vec3 p, int j, float sideSign, CrozierState st, out float pinnaUnf, out float marginMask) {
    float sJ = pinnaSTip(j);
    float sEff = sJ + 0.015 * sideSign;
    vec2 pos2, T2, Nin2;
    bool onSp;
    evalSpineAtSTip(sEff, st, pos2, T2, Nin2, onSp);

    float fracFromTip = float(j) / float(NUM_PINNA - 1);
    float sizeScale = mix(0.24, 1.16, pow(fracFromTip, 0.58)) * (1.0 - 0.20 * pow(max(fracFromTip - 0.74, 0.0) / 0.26, 2.0));

    pinnaUnf = smoothstep(st.lSpMax - 0.20, st.lSpMax + 0.30, sEff);

    float rRachis = mix(0.010, 0.038, sat(sEff / 2.8));
    vec3 attach = vec3(pos2 + Nin2 * (0.44 * rRachis), sideSign * 0.54 * rRachis);
    vec3 rel = p - attach;

    float xRaw = rel.z * sideSign;
    float yIn  = dot(rel.xy, Nin2);
    float zTan = dot(rel.xy, T2);

    float lMax = 0.56 * sizeScale;
    float lOpen = lMax * smoothstep(0.03, 0.94, pinnaUnf);

    float dOpen = 1e5;
    marginMask = 0.0;

    if (lOpen > 0.012) {
        float uClamp = clamp(xRaw, 0.0, lOpen);
        float uRatio = uClamp / max(lMax, 0.1);
        float archTan = 0.20 * uClamp + 0.14 * uClamp * uRatio;
        float archIn  = 0.14 * (1.0 - pinnaUnf) * uClamp - 0.10 * uClamp * uRatio;

        float u = xRaw;
        float v = zTan - archTan;
        float w = yIn  - archIn;

        float bladeTilt = 0.34 + 0.18 * (1.0 - pinnaUnf) - 0.15 * uRatio;
        vec2 vw = rot2(bladeTilt) * vec2(v, w);
        v = vw.x;
        w = vw.y;

        float uProj = clamp(u, 0.0, lOpen);
        float uNorm = sat(uProj / max(lMax, 0.05));

        // Smooth C1-continuous scalloped pinnule wave (zero sharp cusp for clean normals)
        float wEnv = 0.108 * sizeScale * pow(max(uNorm, 1e-4), 0.38) * (1.0 - 0.88 * pow(uNorm, 2.0));
        wEnv *= smoothstep(0.0, 0.045, lOpen);
        float lobeFreq = 28.0 / max(sizeScale, 0.38);
        float lobePhase = uProj * lobeFreq - abs(v) * 15.0;
        float smoothWave = sqrt(sin(lobePhase) * sin(lobePhase) + 0.035);
        // Taper lobing smoothly near the acute tip so the apex ends cleanly
        float tipTaper = 1.0 - smoothstep(0.75, 0.98, uNorm);
        float lobe = mix(0.88, 0.56 + 0.44 * pow(smoothWave, 0.65), tipTaper);
        float halfW = max(wEnv * lobe, 0.004);

        // Raised costa midrib & slightly thicker lamina for artifact-free tetrahedral normals
        float costa = 0.0062 * sizeScale * exp(-abs(v) * 58.0) * (1.0 - uNorm * 0.72);
        float halfT = 0.0052 * sizeScale * (1.0 - 0.38 * uNorm) + costa;

        float wCup = w - 0.15 * abs(v);
        vec3 dBox = vec3(abs(u - uProj), abs(v) - halfW, abs(wCup) - halfT);
        dOpen = length(max(dBox, 0.0)) + min(max(dBox.x, max(dBox.y, dBox.z)), 0.0) - 0.0018;
        dOpen *= 0.85;

        marginMask = smoothstep(0.28 * halfW, 0.94 * halfW, abs(v));
    }

    // Smooth plump coiled sub-whorl bud nestled inside the main spiral
    float budScale = sizeScale * mix(1.0, 0.14, smoothstep(0.35, 1.0, pinnaUnf));
    float dBud = 1e5;
    if (budScale > 0.06) {
        float lRatio = lOpen / max(lMax, 0.1);
        float tipTan = 0.20 * lOpen + 0.14 * lOpen * lRatio;
        float tipIn  = 0.14 * (1.0 - pinnaUnf) * lOpen - 0.10 * lOpen * lRatio;
        float budR0 = 0.032 * budScale;

        vec3 budCenter = vec3(lOpen + 0.006 * budScale, tipIn + budR0 * 0.88, tipTan + 0.004 * budScale);
        vec3 qb = vec3(xRaw, yIn, zTan) - budCenter;

        vec2 bp = rot2(0.38 * (1.0 - pinnaUnf)) * vec2(qb.y, qb.z);
        float rSub = max(length(bp), 1e-5);
        float aSub = mod(atan(bp.y, bp.x) + 0.5, TAU);

        float dRing = 1e5;
        for (int k = 0; k < 2; k++) {
            float thS = aSub + float(k) * TAU;
            if (thS > 1.48 * TAU) continue;
            float rTarget = budR0 * exp(-0.22 * thS);
            float tubeR = mix(0.0135, 0.0055, sat(thS / (1.48 * TAU))) * budScale;
            float rib = 0.0009 * budScale * cos(qb.x * 150.0);
            float dT = length(vec2(rSub - rTarget, qb.x * 0.92)) - (tubeR + rib);
            dRing = min(dRing, dT);
        }
        float dCore = length(vec3(bp, qb.x * 0.92)) - 0.013 * budScale;
        dBud = smin(dRing, dCore, 0.006 * budScale);
    }

    if (lOpen <= 0.012) return dBud;
    if (budScale <= 0.06) return dOpen;
    return smin(dOpen, dBud, 0.010 * sizeScale);
}

// -----------------------------------------------------------------------------
// Lush Mossy Forest Humus Mound & Fallen Leaf-Litter SDF
// -----------------------------------------------------------------------------

float moundHeight(vec2 xz, out float mossMask, out float litterMask) {
    float r2 = dot(xz, xz);
    float r = sqrt(r2);
    float moundFade = 1.0 - smoothstep(1.8, 3.4, r);
    float mound = 0.155 * exp(-r2 * 1.15) - 0.042 * (1.0 - exp(-r2 * 0.40));
    float macroNoise = (fbm2(xz * 1.15 + vec2(4.2, -1.8)) - 0.48) * 0.055 * moundFade;

    vec2 wp = xz * 2.4 + 0.32 * vec2(fbm2(xz * 1.5), fbm2(xz * 1.5 + 5.2));
    float mossPatch = fbm2(wp * 0.85 + vec2(11.3, 7.9));
    mossMask = smoothstep(0.40, 0.66, mossPatch + 0.24 * exp(-r2 * 1.3));
    float hummock = mossMask * 0.024 * smoothstep(0.2, 0.9, noise2(wp * 3.0)) * moundFade;

    float litF = fbm2(xz * 3.5 + vec2(-9.1, 14.2));
    litterMask = smoothstep(0.54, 0.74, litF) * (1.0 - mossMask * 0.85);
    float litterBump = litterMask * 0.009 * smoothstep(0.3, 0.8, noise2(xz * 9.0)) * moundFade;

    return mound + macroNoise + hummock + litterBump - 0.035;
}

float groundSDF(vec3 p) {
    float m, l;
    float h = moundHeight(p.xz, m, l);
    float r = length(p.xz);
    float slopeSafe = mix(0.75, 0.95, smoothstep(1.8, 3.2, r));
    return (p.y - h) * slopeSafe;
}

// -----------------------------------------------------------------------------
// Combined Scene SDF & Material Output
// -----------------------------------------------------------------------------

struct SceneSample {
    float d;
    int   mat;         // 0=ground, 1=stipe/rachis, 2=ramenta, 3=pinna, 4=inner tender coil
    float wallT;
    float sTip;
    float scaleEdge;
    float marginMask;
    float pinnaUnf;
    float ramColorMix;
};

SceneSample mapScene(vec3 p, CrozierState st, bool fullDetail) {
    SceneSample res;
    res.mat = 0;
    res.wallT = 0.12;
    res.sTip = 0.0;
    res.scaleEdge = 0.0;
    res.marginMask = 0.0;
    res.pinnaUnf = 0.0;
    res.ramColorMix = 0.0;

    float dG = groundSDF(p);
    res.d = dG;

    // Generous bounding sphere skip around crozier + extended pinnae
    vec3 bCenter = vec3(-0.04, mix(0.64, 1.02, st.uncurl), 0.0);
    float bRadius = mix(1.02, 1.56, st.uncurl);
    float dBound = length(p - bCenter) - bRadius;
    if (dBound > 0.14) {
        return res;
    }

    vec3 pc = toCrozierPlane(p, st);
    SpineHit sh = closestOnSpine(pc.xy, st);

    float tipCap = 0.007 * exp(-sh.sTip * 16.0);
    float rRachis = mix(0.011, 0.044, pow(sat(sh.sTip / 3.2), 0.70)) + tipCap;
    rRachis += 0.013 * exp(-max(pc.y + 0.02, 0.0) * 6.5);

    float uIn = sh.signedIn;
    float zLat = pc.z;
    float rCross = length(vec2(uIn, zLat));
    float ang = atan(zLat, uIn);

    float grooveDepth = (0.38 * rRachis) * smoothstep(0.28, 1.15, sh.sTip);
    float dGrooveCyl = length(vec2(uIn - 0.76 * rRachis, zLat)) - (0.58 * rRachis + grooveDepth * 0.36);
    float vRib = 0.0012 * smoothstep(0.4, 1.5, sh.sTip) * cos(ang * 7.0) * smoothstep(-0.2, 0.6, -cos(ang));

    float dRachis = rCross - (rRachis + vRib);
    dRachis = smax(dRachis, -dGrooveCyl, 0.008);

    float ramDisp = 0.0;
    float ramEdge = 0.0;
    float ramColor = 0.0;
    if (fullDetail && dRachis < 0.075) {
        float bandFade = 1.0 - smoothstep(0.020, 0.075, dRachis);
        ramDisp = ramentaPattern(sh.sTip, ang, st, ramEdge, ramColor) * 0.015 * bandFade;
        dRachis -= ramDisp;
    }

    float dCrozier = dRachis;
    int crozMat = (ramColor > 0.22) ? 2 : ((sh.sTip < st.lSpMax) ? 4 : 1);
    float crozWallT = rRachis * 1.50;
    float crozMargin = 0.0;
    float crozUnf = 0.0;

    // Generous reach check (0.82 > max pinna length) so no pinna tips ever clip!
    if (dRachis < 0.82) {
        float sideSign = (pc.z >= 0.0) ? 1.0 : -1.0;
        float sQuery = sh.sTip + 0.015 * tanh(pc.z * 28.0);
        int jCenter = clamp(int(floor(pinnaIndexEst(sQuery) + 0.5)), 0, NUM_PINNA - 1);

        float bestPinna = 1e5;
        float bestUnf = 0.0;
        float bestMargin = 0.0;

        for (int dj = -2; dj <= 2; dj++) {
            int j = jCenter + dj;
            if (j < 0 || j >= NUM_PINNA) continue;
            float uOut, mOut;
            float dp = evalSinglePinnaSDF(pc, j, sideSign, st, uOut, mOut);
            if (dp < bestPinna) {
                bestPinna = dp;
                bestUnf = uOut;
                bestMargin = mOut;
            }
        }

        float blend = smin(dRachis, bestPinna, 0.013);
        if (bestPinna < dRachis + 0.006) {
            crozMat = (bestUnf < 0.10 && sh.sTip < st.lSpMax) ? 4 : 3;
            crozWallT = mix(0.022, 0.007, bestUnf) * mix(0.65, 1.0, 1.0 - bestMargin * 0.60);
            crozMargin = bestMargin;
            crozUnf = bestUnf;
        }
        dCrozier = blend;
    }

    if (dCrozier < dG) {
        res.d = dCrozier;
        res.mat = crozMat;
        res.wallT = crozWallT;
        res.sTip = sh.sTip;
        res.scaleEdge = ramEdge;
        res.marginMask = crozMargin;
        res.pinnaUnf = crozUnf;
        res.ramColorMix = ramColor;
    } else {
        res.d = dG;
        res.mat = 0;
    }
    return res;
}

float mapDist(vec3 p, CrozierState st) {
    return mapScene(p, st, true).d;
}

// Unit-sign tetrahedral SDF normals (Inigo Quilez) with zero-length guard
vec3 calcNormal(vec3 p, CrozierState st) {
    const float e = 0.0015;
    const vec2 k = vec2(1.0, -1.0);
    vec3 g = k.xyy * mapDist(p + k.xyy * e, st) +
             k.yyx * mapDist(p + k.yyx * e, st) +
             k.yxy * mapDist(p + k.yxy * e, st) +
             k.xxx * mapDist(p + k.xxx * e, st);
    float len = length(g);
    return (len > 1e-6) ? (g / len) : vec3(0.0, 1.0, 0.0);
}

struct RayHit {
    bool  hit;
    float t;
    SceneSample samp;
};

RayHit marchScene(vec3 ro, vec3 rd, CrozierState st) {
    RayHit rh;
    rh.hit = false;
    rh.t = 0.0;

    float t = 0.02;
    float prevT = 0.02;
    const float tMax = 24.0;
    const float baseHitThresh = 0.0008;
    const float minStep = 0.00035;

    vec3 bCenter = vec3(-0.04, mix(0.64, 1.02, st.uncurl), 0.0);
    float bRadius = mix(1.02, 1.56, st.uncurl) + 0.16;

    for (int i = 0; i < 220; i++) {
        vec3 p = ro + rd * t;
        SceneSample s = mapScene(p, st, true);
        float hitThresh = baseHitThresh * (1.0 + 0.35 * t);
        if (s.d < 0.0) {
            // Exact interval [prevT, t] 5-step binary bisection on overshoot
            float tLo = prevT;
            float tHi = t;
            for (int b = 0; b < 5; b++) {
                float tMid = 0.5 * (tLo + tHi);
                float dMid = mapDist(ro + rd * tMid, st);
                if (dMid < 0.0) tHi = tMid;
                else tLo = tMid;
            }
            rh.t = 0.5 * (tLo + tHi);
            rh.samp = mapScene(ro + rd * rh.t, st, true);
            rh.hit = true;
            return rh;
        }
        if (s.d < hitThresh) {
            rh.t = t;
            rh.samp = s;
            rh.hit = true;
            return rh;
        }
        prevT = t;
        bool inCrozierBound = (length(p - bCenter) < bRadius);
        float stepFactor = inCrozierBound ? 0.54 : 0.85;
        t += max(s.d * stepFactor, minStep);
        if (t > tMax) break;
    }
    if (!rh.hit && t < tMax) {
        vec3 pEnd = ro + rd * t;
        SceneSample sEnd = mapScene(pEnd, st, true);
        if (sEnd.d < 0.025) {
            rh.t = t;
            rh.samp = sEnd;
            rh.hit = true;
        }
    }
    return rh;
}

// Clearance-to-travel soft shadow (Inigo Quilez)
float calcSoftShadow(vec3 ro, vec3 rd, CrozierState st, float tMin, float tMax, float k) {
    float res = 1.0;
    float t = tMin;
    for (int i = 0; i < 44; i++) {
        float h = mapDist(ro + rd * t, st);
        if (h < 0.0006) return 0.0;
        res = min(res, k * h / t);
        t += clamp(h * 0.52, 0.015, 0.15);
        if (t > tMax) break;
    }
    return sat(res);
}

float calcAO(vec3 p, vec3 N, CrozierState st) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 0; i < 5; i++) {
        float h = 0.012 + 0.048 * float(i);
        float d = mapDist(p + h * N, st);
        occ += (h - d) * sca;
        sca *= 0.65;
    }
    return clamp(1.0 - 2.3 * occ, 0.20, 1.0);
}

// -----------------------------------------------------------------------------
// Woodland Atmospheric Backdrop & GGX PBR + Botanical SSS Shading
// -----------------------------------------------------------------------------

vec3 woodlandEnv(vec3 dir, CrozierState st) {
    if (uLightMode == 1) {
        float g = 0.5 + 0.5 * dir.y;
        return mix(vec3(0.26), vec3(0.46), g);
    }

    float up = sat(dir.y * 0.5 + 0.5);
    vec3 lowCol  = vec3(0.032, 0.044, 0.032);
    vec3 midCol  = vec3(0.070, 0.096, 0.072);
    vec3 highCol = vec3(0.140, 0.185, 0.132);
    if (uLightMode == 3) {
        lowCol  = vec3(0.026, 0.034, 0.024);
        midCol  = vec3(0.052, 0.068, 0.045);
        highCol = vec3(0.098, 0.118, 0.074);
    }
    vec3 bg = mix(lowCol, midCol, smoothstep(0.25, 0.58, up));
    bg = mix(bg, highCol, smoothstep(0.55, 0.95, up));

    vec2 skyUV = dir.xy / (abs(dir.z) + 0.78);
    float dapple1 = smoothstep(0.50, 0.86, fbm2(skyUV * 2.2 + vec2(1.2, 0.7)));
    float dapple2 = smoothstep(0.60, 0.92, fbm2(skyUV * 4.4 - vec2(3.1, 2.2)));
    vec3 sunPatch = (uLightMode == 3) ? vec3(0.24, 0.19, 0.08) : vec3(0.19, 0.24, 0.12);
    bg += sunPatch * (0.55 * dapple1 + 0.45 * dapple2) * smoothstep(0.32, 0.88, up);

    if (uLightMode == 3) {
        vec3 backSunDir = normalize(vec3(0.20, 0.36, -0.91));
        float glow = pow(sat(dot(dir, backSunDir)), 6.0);
        bg += vec3(0.75, 0.52, 0.18) * glow * 0.60;
    }
    return bg;
}

vec3 evalGGXLight(
    vec3 N, vec3 V, vec3 L, vec3 lCol,
    vec3 albedo, float rough, float f0, float shadow
) {
    float ndl = max(dot(N, L), 0.0);
    if (ndl <= 0.0) return vec3(0.0);

    vec3 H = normalize(V + L);
    float ndv = max(dot(N, V), 1e-4);
    float ndh = max(dot(N, H), 0.0);
    float hdv = max(dot(H, V), 0.0);

    float a = max(rough * rough, 0.02);
    float a2 = a * a;
    float denom = ndh * ndh * (a2 - 1.0) + 1.0;
    float D = a2 / (PI * denom * denom + 1e-6);

    float k = (rough + 1.0) * (rough + 1.0) * 0.125;
    float gV = ndv / (ndv * (1.0 - k) + k);
    float gL = ndl / (ndl * (1.0 - k) + k);
    float G = gV * gL;

    float F = f0 + (1.0 - f0) * pow(max(1.0 - hdv, 0.0), 5.0);
    vec3 spec = vec3((D * G * F) / (4.0 * ndv * ndl + 1e-4));
    vec3 diff = albedo * (1.0 - F) / PI;

    return (diff + spec) * lCol * ndl * shadow;
}

vec3 shadeScene(vec3 p, vec3 N, vec3 V, SceneSample s, CrozierState st) {
    bool isGround = (s.mat == 0);

    vec3 albedo = vec3(0.52);
    float rough = 0.55;
    float f0 = 0.04;
    float sssStrength = 0.0;
    float velvetStrength = 0.0;

    if (isGround) {
        float mossMask, litterMask;
        moundHeight(p.xz, mossMask, litterMask);
        float distAtten = exp(-dot(p.xz, p.xz) * 0.25);
        float micro = fbm2(p.xz * 10.0);
        vec3 humusCol = mix(vec3(0.044, 0.034, 0.024), vec3(0.082, 0.060, 0.038), micro);
        vec3 mossCol  = mix(vec3(0.048, 0.115, 0.028), vec3(0.145, 0.242, 0.056), fbm2(p.xz * 7.2 + 3.1));
        vec3 litCol   = mix(vec3(0.160, 0.082, 0.036), vec3(0.250, 0.140, 0.060), noise2(p.xz * 12.0));

        albedo = mix(humusCol, mossCol, mossMask);
        albedo = mix(albedo, litCol, litterMask * 0.85);
        rough = mix(0.86, 0.94, mossMask);
        velvetStrength = mossMask * 0.24;

        float nX = fbm2((p.xz + vec2(0.012, 0.0)) * 14.0) - fbm2((p.xz - vec2(0.012, 0.0)) * 14.0);
        float nZ = fbm2((p.xz + vec2(0.0, 0.012)) * 14.0) - fbm2((p.xz - vec2(0.0, 0.012)) * 14.0);
        N = normalize(N + vec3(-nX, 0.0, -nZ) * mix(0.7, 1.5, mossMask) * distAtten);
    } else {
        float fib = fbm3(p * 32.0 + vec3(0.0, p.y * 7.0, 0.0));
        float fine = noise3(p * 74.0);
        float stipeGrad = sat(s.sTip / 2.75);
        // Smooth transition from lower olive stipe into tender chartreuse spiral heart
        float spiralHeartBlend = smoothstep(st.lSpMax + 0.35, st.lSpMax - 0.85, s.sTip);

        vec3 oliveStipe = mix(vec3(0.072, 0.155, 0.034), vec3(0.165, 0.320, 0.060), 1.0 - stipeGrad);
        vec3 heartCol   = mix(vec3(0.175, 0.375, 0.052), vec3(0.295, 0.510, 0.082), fib);
        vec3 stemCol    = mix(oliveStipe, heartCol, spiralHeartBlend);

        if (s.mat == 2) {
            // Overlapping papery copper-sienna / russet-cinnamon ramenta chaff bracts
            vec3 baseScale = mix(vec3(0.20, 0.085, 0.032), vec3(0.38, 0.165, 0.062), fib);
            vec3 paperyTip = vec3(0.58, 0.38, 0.19);
            vec3 scaleCol  = mix(baseScale, paperyTip, s.scaleEdge * 0.72);
            albedo = mix(stemCol, scaleCol, sat(s.ramColorMix * 1.15));
            rough = mix(0.74, 0.54, s.scaleEdge);
            sssStrength = 0.24 + 0.45 * s.scaleEdge;
            velvetStrength = 0.28;
        } else if (s.mat == 4) {
            albedo = mix(stemCol, heartCol, 0.75);
            rough = mix(0.38, 0.48, fine);
            f0 = 0.042;
            sssStrength = 0.84;
            velvetStrength = 0.44;
        } else if (s.mat == 3) {
            // Deep fern emerald pinnae with pale chartreuse margins & subtle pinnule vein tone
            vec3 emerald = mix(vec3(0.055, 0.188, 0.030), vec3(0.122, 0.310, 0.050), fib);
            vec3 marginChart = vec3(0.245, 0.465, 0.082);
            albedo = mix(emerald, marginChart, s.marginMask * (0.42 + 0.38 * (1.0 - s.pinnaUnf)));
            rough = mix(0.38, 0.48, fine);
            f0 = 0.040;
            sssStrength = mix(0.72, 0.98, s.marginMask);
            velvetStrength = 0.20;
        } else {
            albedo = mix(stemCol, vec3(0.14, 0.12, 0.045), fine * 0.18);
            rough = mix(0.44, 0.58, stipeGrad);
            f0 = 0.038;
            sssStrength = mix(0.60, 0.20, stipeGrad);
            velvetStrength = 0.30 * (1.0 - stipeGrad * 0.6);
        }

        vec3 nJit = vec3(noise3(p * 68.0) - 0.5, noise3(p * 68.0 + 7.1) - 0.5, noise3(p * 68.0 + 13.7) - 0.5);
        N = normalize(N + nJit * ((s.mat == 2) ? 0.14 : 0.06));
    }

    if (uLightMode == 1) {
        albedo = isGround ? vec3(0.40) : vec3(0.52);
        rough = isGround ? 0.85 : 0.58;
        sssStrength = 0.0;
        velvetStrength = 0.0;
    }

    vec3 keyDir, fillDir, rimDir;
    vec3 keyCol, fillCol, rimCol;
    float envGain = 1.0;

    if (uLightMode == 1) {
        keyDir  = normalize(vec3(-0.56, 0.72, 0.46));
        fillDir = normalize(vec3(0.74, 0.40, 0.54));
        rimDir  = normalize(vec3(0.38, 0.58, -0.72));
        keyCol  = vec3(2.40);
        fillCol = vec3(0.78);
        rimCol  = vec3(0.95);
        envGain = 0.92;
    } else if (uLightMode == 2) {
        keyDir  = normalize(vec3(-0.92, 0.20, 0.34));
        fillDir = normalize(vec3(0.78, 0.42, 0.46));
        rimDir  = normalize(vec3(0.54, 0.46, -0.70));
        keyCol  = vec3(3.45, 3.05, 2.45);
        fillCol = vec3(0.38, 0.48, 0.56);
        rimCol  = vec3(1.25, 1.15, 0.90);
        envGain = 0.62;
    } else if (uLightMode == 3) {
        keyDir  = normalize(vec3(0.20, 0.36, -0.91));
        fillDir = normalize(vec3(-0.55, 0.52, 0.65));
        rimDir  = normalize(vec3(-0.74, 0.44, -0.51));
        keyCol  = vec3(4.20, 3.30, 2.05);
        fillCol = vec3(0.52, 0.64, 0.68);
        rimCol  = vec3(1.85, 1.50, 0.92);
        envGain = 0.68;
    } else {
        keyDir  = normalize(vec3(-0.48, 0.74, 0.47));
        fillDir = normalize(vec3(0.76, 0.40, 0.51));
        rimDir  = normalize(vec3(0.40, 0.58, -0.71));
        keyCol  = vec3(2.85, 2.66, 2.25);
        fillCol = vec3(0.64, 0.76, 0.82);
        rimCol  = vec3(1.40, 1.32, 0.96);
        envGain = 0.84;
    }

    float shK = isGround ? 10.0 : 6.0;
    float shKey = calcSoftShadow(p + N * 0.014, keyDir, st, 0.025, 6.5, shK);
    if (!isGround) shKey = mix(0.18, 1.0, shKey);
    float shRim = calcSoftShadow(p + N * 0.014, rimDir, st, 0.025, 5.5, 7.5);
    float ao = calcAO(p, N, st);

    vec3 Lo = vec3(0.0);
    Lo += evalGGXLight(N, V, keyDir, keyCol, albedo, rough, f0, shKey);
    Lo += evalGGXLight(N, V, fillDir, fillCol, albedo, rough, f0, 0.65 + 0.35 * ao);
    Lo += evalGGXLight(N, V, rimDir, rimCol, albedo, rough, f0, shRim);

    vec3 R = reflect(-V, N);
    vec3 envDiff = woodlandEnv(N, st) * 0.60 + woodlandEnv(normalize(N + vec3(0.0, 0.75, 0.0)), st) * 0.40;
    vec3 envSpec = woodlandEnv(R, st);
    float fres = f0 + (1.0 - f0) * pow(max(1.0 - max(dot(N, V), 0.0), 0.0), 5.0);
    float specAtten = (1.0 - rough) * (1.0 - rough);

    Lo += albedo * envDiff * ao * envGain * 1.12;
    Lo += envSpec * fres * specAtten * mix(ao, 1.0, 0.35) * envGain * 0.44;

    if (!isGround) {
        float downMask = sat(-N.y * 0.5 + 0.5);
        float prox = exp(-max(p.y, 0.0) * 1.05);
        vec3 bounceTint = (uLightMode == 1) ? vec3(0.34) : vec3(0.20, 0.28, 0.12);
        Lo += albedo * bounceTint * downMask * (0.45 + 0.55 * prox) * mix(ao, 1.0, 0.32);
    }

    if (!isGround && sssStrength > 0.001) {
        float trans = exp(-s.wallT * 42.0);
        float backView = pow(sat(dot(V, -keyDir + N * 0.28)), 2.4);
        float wrap = sat((dot(N, keyDir) + 0.35) / 1.35);
        float rimTrans = pow(sat(dot(V, -rimDir + N * 0.25)), 2.2);
        vec3 sssTint = (s.mat == 2) ? vec3(1.00, 0.52, 0.16) : vec3(0.62, 0.98, 0.18);
        float modeBoost = (uLightMode == 3) ? 3.40 : 0.52;
        float wrapWeight = (uLightMode == 3) ? 0.06 : 0.18;
        Lo += albedo * sssTint * keyCol * (backView * 0.85 + wrap * wrapWeight) * trans * sssStrength * modeBoost * 0.68;
        Lo += albedo * sssTint * rimCol * rimTrans * trans * sssStrength * ((uLightMode == 3) ? 0.65 : 0.36);
    }

    if (velvetStrength > 0.001) {
        float grazing = pow(max(1.0 - max(dot(N, V), 0.0), 0.0), 2.8);
        vec3 fuzzCol = isGround ? vec3(0.18, 0.28, 0.10) : ((s.mat == 2) ? vec3(0.56, 0.38, 0.22) : vec3(0.58, 0.70, 0.48));
        Lo += fuzzCol * grazing * velvetStrength * ao * 0.44;
    }

    if (isGround) {
        float farFade = smoothstep(2.1, 5.8, length(p.xz));
        Lo = mix(Lo, woodlandEnv(-V, st), farFade);
    }

    return Lo;
}

// -----------------------------------------------------------------------------
// Main Entry Point
// -----------------------------------------------------------------------------

void main() {
    vec2 uv = (gl_FragCoord.xy - 0.5 * uResolution.xy) / uResolution.y;
    float openAmt = sat(uOpen);
    CrozierState st = buildCrozierState(uTime, openAmt);

    // Hero 3/4 framing (angled ~29 deg to reveal spiral + bilateral pinnae + adaxial groove)
    vec3 target = vec3(mix(-0.07, -0.01, st.uncurl), mix(0.68, 1.06, st.uncurl), 0.0);
    float camDist = mix(3.75, 5.38, st.uncurl);
    float camElev = mix(0.95, 1.48, st.uncurl);
    float focal = 2.12;
    float az = mix(0.48, 0.58, st.uncurl) + st.sway * 1.1;

    if (uCamMode == 1) {
        // ~2.5x Macro close-up directly into the logarithmic spiral heart & pinna sub-coils
        target = vec3(st.spiralC.x + 0.02, st.spiralC.y - 0.01, 0.02);
        camDist = 1.46;
        camElev = st.spiralC.y + 0.14;
        focal = 2.25;
        az = 0.26 + st.sway * 0.45;
    }

    vec3 ro = vec3(
        target.x + sin(az) * camDist,
        camElev,
        target.z + cos(az) * camDist
    );
    vec3 ww = normalize(target - ro);
    vec3 uu = normalize(cross(ww, vec3(0.0, 1.0, 0.0)));
    vec3 vv = cross(uu, ww);
    vec3 rd = normalize(uv.x * uu + uv.y * vv + focal * ww);

    vec3 col = woodlandEnv(rd, st);
    RayHit rh = marchScene(ro, rd, st);
    if (rh.hit) {
        vec3 p = ro + rd * rh.t;
        vec3 N = calcNormal(p, st);
        col = shadeScene(p, N, -rd, rh.samp, st);
    }

    float vig = 1.0 - 0.12 * dot(uv, uv);
    col *= vig;

    col = acesToneMap(col * 1.06);
    col = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2));

    if (uLightMode == 1) {
        float luma = dot(col, vec3(0.299, 0.587, 0.114));
        col = vec3(luma);
    }

    fragColor = vec4(col, 1.0);
}
