#version 300 es
// Faceted depth hoar cups: interlocking 3D cluster of hollow, concentrically
// stepped hexagonal hopper ice crystals formed by kinetic vapor-gradient
// metamorphism in a cold snowpack, resting on a dark metamorphic sugar-snow
// bed with sharp planar crystal facets, glacial subsurface transmission, and
// subtly rising supersaturated vapor motes.
// Standard uniforms: uResolution, uTime, uOpen, uLightMode, uCamMode.
precision highp float;
precision highp int;

uniform vec2 uResolution;
uniform float uTime;
uniform float uOpen;
uniform int uLightMode;
uniform int uCamMode;
out vec4 fragColor;

const float PI  = 3.14159265;
const float TAU = 6.28318530;
const float FAR = 18.0;

// -----------------------------------------------------------------------------
// Math & NaN-safe helpers
// -----------------------------------------------------------------------------
float sq(float x) { return x * x; }
float sat(float x) { return clamp(x, 0.0, 1.0); }

vec3 safeNorm(vec3 v) {
    float l2 = dot(v, v);
    return l2 > 1e-12 ? v * inversesqrt(l2) : vec3(0.0, 1.0, 0.0);
}

float safePow(float x, float e) {
    return pow(max(x, 1e-6), e);
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

// Hash without Sine (adapted from David Hoskins)
float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash21(vec2 p) {
    vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float hash31(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
    p = fract(p * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yxx) * p.zyx);
}

float vnoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float vnoise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash31(i);
    float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
    float nx00 = mix(n000, n100, f.x);
    float nx10 = mix(n010, n110, f.x);
    float nx01 = mix(n001, n101, f.x);
    float nx11 = mix(n011, n111, f.x);
    return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm2(vec2 p) {
    float s = 0.0;
    float a = 0.5;
    const mat2 m = mat2(0.80, 0.60, -0.60, 0.80);
    p = m * p;
    for (int i = 0; i < 4; i++) {
        s += a * vnoise2(p);
        p = m * p * 2.04 + vec2(17.3, 29.1);
        a *= 0.5;
    }
    return s;
}

// Exact 2D regular hexagon signed distance (Inigo Quilez formulation)
float sdHex2D(vec2 p, float r) {
    const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
    p = abs(p);
    p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
    p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
    return length(p) * sign(p.y);
}

// Sharp crystalline terrace staircase function (models kinetic hopper growth ledges!)
float hopperStair(float x, float sharp) {
    float i = floor(x);
    float f = x - i;
    return i + smoothstep(0.5 - sharp, 0.5 + sharp, f);
}

// -----------------------------------------------------------------------------
// Single Hollow Terraced Hexagonal Depth-Hoar Hopper Cup SDF
// -----------------------------------------------------------------------------
// Local frame: cup opens along +Y (wider rim at +H, narrower hexagonal apex at -H).
// Returns distance + aux metrics: stepCoord (for terrace shading) and cupDepth (0=rim, 1=deep interior).
float depthHoarCupSDF(
    vec3 q,
    float rRim,
    float halfH,
    float wallThick,
    float nSteps,
    float scrollCut,
    out float terracePhase,
    out float isInterior
) {
    // Tight bounding sphere prune
    float rBound = length(vec2(rRim, halfH)) + 0.04;
    float dB = length(q) - rBound;
    terracePhase = 0.0;
    isInterior = 0.0;
    if (dB > 0.06) return dB;

    float hNorm = clamp((q.y + halfH) / max(2.0 * halfH, 1e-4), 0.0, 1.0);
    // Crisp hexagonal terrace staircase (6 distinct concentric hopper shelves!)
    float sharp = mix(0.11, 0.055, sat(uOpen));

    float sOuter = hopperStair(hNorm * nSteps, sharp) / nSteps;
    float sInner = hopperStair(clamp((hNorm - 0.03) * (nSteps + 0.5), 0.0, nSteps + 0.5), sharp) / (nSteps + 0.5);

    float microStria = 0.0018 * sin(hNorm * nSteps * TAU * 3.0);

    float rApex = rRim * 0.30;
    float rOut = mix(rApex, rRim, sOuter) + microStria;

    // Thin glassy stepped crystal walls -> wide deep hollow hexagonal cup cavity!
    float effWall = wallThick * mix(0.84, 0.62, sat(uOpen)) * mix(1.15, 0.78, hNorm);
    float rIn = max(0.012, mix(rApex * 0.32, rRim - effWall, sInner) - microStria * 0.8);

    // Outer stepped hexagonal cup solid
    float dHexOut = sdHex2D(q.xz, rOut);
    float dYOut   = abs(q.y) - halfH;
    vec2 wOut = vec2(dHexOut, dYOut);
    float dOuter = length(max(wOut, 0.0)) + min(max(wOut.x, wOut.y), 0.0);

    // Inner hollow stepped hexagonal hopper cavity opening out the +Y rim!
    float floorY = -halfH + effWall * 1.05;
    float dHexIn = sdHex2D(q.xz, rIn);
    float dYIn   = -(q.y - floorY);
    float dCavity = max(dHexIn, dYIn);

    float dCup = max(dOuter, -dCavity);

    // Optional natural "scroll-cup" partial wall gap (classic natural depth-hoar habit)
    if (scrollCut > 0.01) {
        float notchPlane = max(q.x - rRim * (0.24 - 0.14 * scrollCut), -(q.y - (-halfH * 0.25)));
        float notchWidth = abs(q.z) - rRim * (0.36 * scrollCut);
        float dNotch = max(-notchPlane, notchWidth);
        dCup = max(dCup, -dNotch);
    }

    float bevel = 0.0032;
    dCup -= bevel * 0.30;

    // Classify interior hollow stepped cavity vs exterior prism wall + step riser phase
    isInterior = smoothstep(0.010, -0.006, dCavity - dOuter);
    terracePhase = fract(hNorm * nSteps);

    return dCup * 0.54;
}

// -----------------------------------------------------------------------------
// Interlocking 12-Crystal Depth Hoar Cluster & Granular Snowpit Substrate
// -----------------------------------------------------------------------------
// Rotates p around crystal origin with Euler angles (rx, ry, rz)
vec3 transformCup(vec3 p, vec3 pos, vec3 ang) {
    vec3 q = p - pos;
    q.xz = rot2(ang.y) * q.xz;
    q.yz = rot2(ang.x) * q.yz;
    q.xy = rot2(ang.z) * q.xy;
    return q;
}

// Fine-grained dark cold metamorphic snowpit crystal shelf beneath the depth hoar cluster
float snowBedHeight(vec2 xz) {
    float undul = 0.024 * (fbm2(xz * 1.6 + vec2(0.8, -1.6)) - 0.5);
    float fineGrain = 0.006 * (fbm2(xz * 14.0) - 0.5);
    return undul + fineGrain;
}

// Evaluates all 12 sculpted interlocking hollow depth-hoar cups
// NOTE: positive ang.x tilts the +Y hollow cup mouth TOWARD the camera (-Z)!
float mapHoarCluster(vec3 p, out float terraceP, out float isInt, out float crystalId) {
    float dMin = 10.0;
    terraceP = 0.0;
    isInt = 0.0;
    crystalId = 0.0;

    if (length(p - vec3(0.0, 0.30, 0.05)) > 1.75) return length(p - vec3(0.0, 0.30, 0.05)) - 1.55;

    float tp, ii, d;
    vec3 q;

    // Cup 0: Dominant HERO giant hollow stepped hexagonal hopper cup OPENING TOWARD CAMERA (-Z)!
    q = transformCup(p, vec3(-0.03, 0.32, 0.04), vec3(0.92, 0.16, 0.10));
    d = depthHoarCupSDF(q, 0.305, 0.245, 0.040, 6.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 1.0; }

    // Cup 1: Right companion open scroll-cup angled obliquely toward front-left (cleanly clear of Cup 0 wall)
    q = transformCup(p, vec3(0.51, 0.27, 0.02), vec3(0.76, -0.58, -0.18));
    d = depthHoarCupSDF(q, 0.240, 0.215, 0.036, 5.0, 0.65, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 2.0; }

    // Cup 2: Left companion cup tilted sideways so both striated outer prism walls & open rim read!
    q = transformCup(p, vec3(-0.48, 0.26, 0.08), vec3(0.45, 0.92, 0.42));
    d = depthHoarCupSDF(q, 0.240, 0.225, 0.038, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 3.0; }

    // Cup 3: Upper-back towering hexagonal cup opening upward-forward catching backlight (cleanly clear of Cup 0)
    q = transformCup(p, vec3(0.16, 0.56, 0.44), vec3(0.54, -0.24, -0.15));
    d = depthHoarCupSDF(q, 0.245, 0.235, 0.035, 6.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 4.0; }

    // Cup 4: Upper-left perched striated cup (exterior terraced prism flank facing viewer for contrast!)
    q = transformCup(p, vec3(-0.28, 0.50, 0.34), vec3(-0.62, 0.45, -0.32));
    d = depthHoarCupSDF(q, 0.215, 0.210, 0.035, 5.0, 0.45, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 5.0; }

    // Cup 5: Foreground-left nested sharp hollow cup opening right at viewer
    q = transformCup(p, vec3(-0.36, 0.14, -0.34), vec3(1.06, 0.32, 0.14));
    d = depthHoarCupSDF(q, 0.165, 0.140, 0.026, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 6.0; }

    // Cup 6: Foreground-right fallen crystal showing crisp stepped outer hexagonal sides
    q = transformCup(p, vec3(0.32, 0.13, -0.36), vec3(-0.88, -0.82, 0.44));
    d = depthHoarCupSDF(q, 0.160, 0.165, 0.028, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 7.0; }

    // Cup 7: Far-right flank open cup
    q = transformCup(p, vec3(0.78, 0.22, 0.24), vec3(0.72, -0.76, -0.12));
    d = depthHoarCupSDF(q, 0.210, 0.205, 0.034, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 8.0; }

    // Cup 8: Far-left flank scroll-cup
    q = transformCup(p, vec3(-0.78, 0.21, 0.26), vec3(0.78, 0.85, 0.25));
    d = depthHoarCupSDF(q, 0.205, 0.195, 0.032, 5.0, 0.55, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 9.0; }

    // Cup 9: Deep back-right translucent cup
    q = transformCup(p, vec3(0.52, 0.42, 0.54), vec3(0.58, -0.38, 0.22));
    d = depthHoarCupSDF(q, 0.220, 0.215, 0.034, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 10.0; }

    // Cup 10: Deep back-left translucent cup
    q = transformCup(p, vec3(-0.56, 0.40, 0.56), vec3(0.64, 0.44, -0.18));
    d = depthHoarCupSDF(q, 0.215, 0.210, 0.034, 5.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 11.0; }

    // Cup 11: Low center-front tiny open hexagonal hopper cup wedged in dark pore void
    q = transformCup(p, vec3(0.04, 0.10, -0.38), vec3(0.84, -0.14, -0.20));
    d = depthHoarCupSDF(q, 0.125, 0.105, 0.022, 4.0, 0.0, tp, ii);
    if (d < dMin) { dMin = d; terraceP = tp; isInt = ii; crystalId = 12.0; }

    return dMin;
}

vec2 mapScene(vec3 p, out float terraceP, out float isInt, out float crystalId) {
    float dBed = (p.y - snowBedHeight(p.xz)) * 0.85;
    float dMin = dBed;
    float matId = 0.0;
    terraceP = 0.0;
    isInt = 0.0;
    crystalId = 0.0;

    float tp, ii, cid;
    float dCups = mapHoarCluster(p, tp, ii, cid);
    if (dCups < dMin) {
        dMin = dCups;
        matId = 1.0;
        terraceP = tp;
        isInt = ii;
        crystalId = cid;
    }
    return vec2(dMin, matId);
}

float mapDist(vec3 p) {
    float a, b, c;
    return mapScene(p, a, b, c).x;
}

float mapCupsOnly(vec3 p) {
    float a, b, c;
    return mapHoarCluster(p, a, b, c);
}

// Unit-sign tetrahedral normal (prompt.md H.2)
vec3 calcNormal(vec3 p, float eps) {
    const vec2 k = vec2(1.0, -1.0);
    return safeNorm(
        k.xyy * mapDist(p + k.xyy * eps) +
        k.yyx * mapDist(p + k.yyx * eps) +
        k.yxy * mapDist(p + k.yxy * eps) +
        k.xxx * mapDist(p + k.xxx * eps)
    );
}

// -----------------------------------------------------------------------------
// Cold Snowpit Lighting & Alpine Crystal Backdrop
// -----------------------------------------------------------------------------
void getLights(out vec3 keyDir, out vec3 keyCol, out vec3 fillCol, out vec3 rimDir, out vec3 rimCol) {
    float phase = fract(uTime / 3.0);
    float glintArc = 0.08 * sin(TAU * phase);
    if (uLightMode == 1) {
        keyDir  = safeNorm(vec3( 0.64 + glintArc, 0.48, -0.60));
        keyCol  = vec3(1.65);
        fillCol = vec3(0.28);
        rimDir  = safeNorm(vec3(-0.56, 0.42,  0.71));
        rimCol  = vec3(0.75);
    } else if (uLightMode == 2) {
        // Grazing: sharp raking alpine light highlighting concentric hexagonal terrace ledges!
        keyDir  = safeNorm(vec3( 0.93, 0.15, -0.33 + glintArc));
        keyCol  = vec3(2.35, 2.08, 1.78);
        fillCol = vec3(0.14, 0.28, 0.50);
        rimDir  = safeNorm(vec3(-0.78, 0.26,  0.57));
        rimCol  = vec3(0.55, 0.82, 1.15);
    } else if (uLightMode == 3) {
        // Backlit: crisp glacial sunlight shining through thin stepped hexagonal ice walls!
        keyDir  = safeNorm(vec3(-0.14 + glintArc, 0.34,  0.93));
        keyCol  = vec3(2.55, 2.40, 2.25);
        fillCol = vec3(0.16, 0.34, 0.58);
        rimDir  = safeNorm(vec3( 0.62, 0.40,  0.68));
        rimCol  = vec3(0.75, 1.04, 1.32);
    } else {
        // Hero: crisp high-alpine oblique sun + deep cobalt-sapphire snowpit cavity bounce
        keyDir  = safeNorm(vec3( 0.62 + glintArc, 0.44, -0.65));
        keyCol  = vec3(1.95, 1.88, 1.80);
        fillCol = vec3(0.14, 0.30, 0.54);
        rimDir  = safeNorm(vec3(-0.52, 0.44,  0.73));
        rimCol  = vec3(0.78, 1.05, 1.38);
    }
}

vec3 snowpitBackdrop(vec3 rd, vec3 keyDir, vec3 keyCol) {
    // Deep cold snowpit cavity background: dark sapphire-slate snow wall shading to cold indigo overhang
    float elev = sat(rd.y * 1.4 + 0.18);
    vec3 lowCol = (uLightMode == 1) ? vec3(0.055) : vec3(0.018, 0.040, 0.082);
    vec3 hiCol  = (uLightMode == 1) ? vec3(0.20)  : vec3(0.075, 0.165, 0.32);
    vec3 bg = mix(lowCol, hiCol, smoothstep(0.0, 0.85, elev));

    float bokeh = smoothstep(0.70, 0.94, fbm2(rd.xy * 6.5 + vec2(1.4, -2.1)));
    bg += ((uLightMode == 1) ? vec3(0.10) : vec3(0.08, 0.16, 0.26)) * bokeh * 0.40;

    float sunDot = sat(dot(rd, keyDir));
    bg += keyCol * (0.12 * safePow(sunDot, 5.0));
    return max(vec3(0.0), bg);
}

float ggxSpec(vec3 N, vec3 V, vec3 L, float rough) {
    vec3 H = safeNorm(V + L);
    float ndh = sat(dot(N, H));
    float ndl = sat(dot(N, L));
    float ndv = max(dot(N, V), 1e-4);
    float a = max(rough * rough, 0.0025);
    float a2 = a * a;
    float denom = ndh * ndh * (a2 - 1.0) + 1.0;
    float D = a2 / max(PI * denom * denom, 1e-5);
    float k = (rough + 1.0);
    k = (k * k) * 0.125;
    float G = (ndv / (ndv * (1.0 - k) + k)) * (ndl / (ndl * (1.0 - k) + k));
    return (D * G) / max(4.0 * ndv * ndl + 1e-4, 1e-4) * ndl;
}

float softShadow(vec3 ro, vec3 rd, float tMax) {
    float res = 1.0;
    float t = 0.018;
    for (int i = 0; i < 28; i++) {
        float h = mapCupsOnly(ro + rd * t);
        if (h < 0.0008) return 0.16;
        res = min(res, 10.0 * h / t);
        t += max(h * 0.72, 0.014);
        if (t > tMax) break;
    }
    return clamp(res, 0.16, 1.0);
}

float calcAO(vec3 p, vec3 n) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 4; i++) {
        float hr = 0.014 * float(i) * float(i);
        float d = mapDist(p + n * hr);
        occ += max(0.0, hr - d) * sca;
        sca *= 0.60;
    }
    return clamp(1.0 - 2.8 * occ, 0.18, 1.0);
}

// -----------------------------------------------------------------------------
// Material Shading: Dark Metamorphic Snowpit Bed vs Translucent Faceted Cups
// -----------------------------------------------------------------------------
vec3 shadeSnowBed(vec3 p, vec3 N, vec3 rd, vec3 keyDir, vec3 keyCol, vec3 fillCol, float sh, float ao) {
    vec3 V = -rd;
    // Smooth dark cold slate-indigo snowpit bench with subtle continuous rotated FBM texture (ZERO square cells!)
    float macroTex = fbm2(p.xz * 3.2 + vec2(2.1, -1.7));
    float fineTex  = fbm2(p.xz * 15.0 + vec2(-3.4, 5.2));

    float eps = 0.010;
    float h0 = fineTex;
    float hx = fbm2((p.xz + vec2(eps, 0.0)) * 15.0 + vec2(-3.4, 5.2));
    float hz = fbm2((p.xz + vec2(0.0, eps)) * 15.0 + vec2(-3.4, 5.2));
    vec3 grainN = safeNorm(N - vec3(hx - h0, 0.0, hz - h0) * (0.0022 / eps));

    vec3 darkShelf = (uLightMode == 1) ? vec3(0.062) : vec3(0.026, 0.054, 0.102);
    vec3 paleGrain = (uLightMode == 1) ? vec3(0.145) : vec3(0.078, 0.142, 0.235);
    vec3 albedo = mix(darkShelf, paleGrain, macroTex * 0.55 + fineTex * 0.35);

    float ndl = sat(dot(grainN, keyDir));
    float spec = ggxSpec(grainN, V, keyDir, 0.28);

    // Circular jittered sub-millimeter sugar-snow pinpoint glints (strictly circular Gaussian dots)
    vec2 gp = rot2(0.35) * p.xz * 44.0;
    vec2 cid = floor(gp);
    vec2 cf = gp - cid;
    vec2 jitter = 0.24 + 0.52 * hash22(cid + vec2(3.1, 7.4));
    float grainDot = exp(-dot(cf - jitter, cf - jitter) * 48.0);
    float grainRand = hash21(cid + vec2(11.3, 4.9));
    float phase = fract(uTime / 3.0);
    float glint = grainDot * step(0.86, grainRand) * (0.45 + 0.55 * sin(TAU * phase + grainRand * 40.0));

    vec3 col = albedo * (keyCol * ndl * sh * 0.62 + fillCol * (0.42 + 0.58 * grainN.y) * ao * 0.88);
    col += keyCol * (spec * 0.24 + glint * 0.75) * sh;
    return max(vec3(0.0), col);
}

vec3 shadeHoarCup(vec3 p, vec3 N, vec3 rd, float terraceP, float isInt, float crystalId, vec3 keyDir, vec3 keyCol, vec3 fillCol, vec3 rimDir, vec3 rimCol, float sh, float ao) {
    vec3 V = -rd;

    // Crisp concentric hopper terrace ledge highlight vs recessed step riser contrast!
    float stepEdge = exp(-sq((terraceP - 0.5) / 0.11)) + exp(-sq(min(terraceP, 1.0 - terraceP) / 0.09));
    stepEdge = sat(stepEdge);

    // Subtle crystalline optical growth micro-striae (keeping planar hexagonal faces glassy sharp!)
    vec3 nCrystal = safeNorm(N + vec3(vnoise3(p * 95.0) - 0.5, 0.0, vnoise3(p * 95.0 + 4.2) - 0.5) * 0.032);

    // Translucent glacial crystal ice palette:
    // Clear sapphire-ice crystal faces, deeper glacial-indigo recessed hollow cup interior,
    // crisp frosty silver-white terrace step edges!
    vec3 clearIce    = (uLightMode == 1) ? vec3(0.36) : vec3(0.24, 0.46, 0.68);
    vec3 interiorIce = (uLightMode == 1) ? vec3(0.20) : vec3(0.10, 0.26, 0.48);
    vec3 frostedRim  = (uLightMode == 1) ? vec3(0.76) : vec3(0.72, 0.85, 0.96);

    vec3 baseIce = mix(clearIce, interiorIce, isInt * 0.72);
    float cVar = hash11(crystalId * 11.7);
    baseIce = mix(baseIce, frostedRim, sat(stepEdge * 0.62 + 0.12 * cVar));

    // Exact dielectric Fresnel for clear ice (IOR = 1.31)
    float cosI = sat(dot(nCrystal, V));
    float F = 0.025 + 0.975 * safePow(1.0 - cosI, 4.0);

    vec3 reflDir = reflect(rd, nCrystal);
    vec3 envRefl = snowpitBackdrop(reflDir, keyDir, keyCol);

    // Internal glacial optical refraction & backlit translucent stepped-wall transmission
    vec3 refrDir = refract(rd, nCrystal, 1.0 / 1.31);
    float refrDepth = sat(dot(refrDir, -keyDir) * 0.5 + 0.5);
    vec3 internalGlow = (uLightMode == 1)
        ? vec3(0.34)
        : mix(vec3(0.08, 0.30, 0.58), vec3(0.54, 0.82, 0.98), refrDepth);

    vec3 backH = safeNorm(-keyDir + nCrystal * 0.34);
    float sssForward = safePow(sat(dot(V, backH)), 3.2);
    float sssRim = safePow(sat(dot(V, safeNorm(-rimDir + nCrystal * 0.28))), 2.8);
    float backBoost = (uLightMode == 3) ? 2.25 : ((uLightMode == 2) ? 1.35 : 1.0);

    float ndl = sat(dot(nCrystal, keyDir));
    float ndr = sat(dot(nCrystal, rimDir));
    float specSharp = ggxSpec(nCrystal, V, keyDir, mix(0.055, 0.17, stepEdge));
    float specRim   = ggxSpec(nCrystal, V, rimDir, 0.10);

    // Crisp diamond-like specular catchlight running right along the hexagonal terrace step edges!
    float stepSparkle = stepEdge * safePow(sat(dot(reflect(-keyDir, nCrystal), V)), 20.0);

    vec3 col = vec3(0.0);
    // Crisp high-contrast facet lighting + recessed hollow cup AO
    col += baseIce * keyCol * (0.58 * ndl + 0.14 * (1.0 - isInt * 0.5)) * (0.28 + 0.72 * sh) * (0.40 + 0.60 * ao) * 0.58;
    col += baseIce * fillCol * (0.35 + 0.65 * nCrystal.y) * (0.30 + 0.70 * ao) * 0.92;
    col += baseIce * rimCol * ndr * 0.30 * ao;
    // Translucent ice internal body glow & dramatic backlit terraced wall transmission
    col += internalGlow * (0.16 + 0.24 * (1.0 - F)) * (0.35 + 0.65 * ao) * mix(1.0, 0.65, isInt);
    col += internalGlow * keyCol * sssForward * (0.42 + 0.58 * stepEdge) * backBoost * 0.68;
    col += internalGlow * rimCol * sssRim * 0.36 * backBoost;
    // Mirror-sharp crystal face reflections & grazing edge glints
    col += envRefl * F * 0.92;
    col += keyCol * specSharp * 1.10 * (0.35 + 0.65 * sh);
    col += rimCol * specRim * 0.55;
    col += keyCol * stepSparkle * 0.90 * (0.4 + 0.6 * sh);

    return max(vec3(0.0), col);
}

// -----------------------------------------------------------------------------
// Rising Supersaturated Vapor Shimmer Motes (Thermal-Gradient Diffusion Cue)
// -----------------------------------------------------------------------------
vec3 addRisingVaporMotes(vec3 baseCol, vec3 ro, vec3 rd, float tSolid, vec3 keyCol) {
    float tMax = min(tSolid, 3.6);
    if (tMax < 0.35) return baseCol;

    float phase = fract(uTime / 3.0);
    vec3 glow = vec3(0.0);

    // 10 delicate upward-drifting sub-millimeter vapor/ice motes rising from warm base toward cups
    for (int i = 0; i < 10; i++) {
        float fi = float(i);
        float pCycle = fract(phase + hash11(fi * 7.3 + 1.2));
        float ang = hash11(fi * 13.7 + 2.1) * TAU;
        float rad = 0.22 + 0.62 * hash11(fi * 19.1 + 3.4);
        vec3 mp = vec3(
            cos(ang) * rad + 0.04 * sin(pCycle * TAU + fi),
            0.04 + 0.86 * pCycle,
            sin(ang) * rad * 0.7 + 0.04 * cos(pCycle * TAU + fi)
        );
        vec3 toM = mp - ro;
        float proj = dot(toM, rd);
        if (proj > 0.28 && proj < tMax) {
            vec3 closest = ro + rd * proj;
            float d2 = dot(closest - mp, closest - mp);
            float fade = sin(PI * pCycle) * (0.55 + 0.45 * sin(TAU * pCycle * 2.0 + fi * 4.0));
            float mote = exp(-d2 / 0.00018) * fade;
            vec3 moteCol = (uLightMode == 1) ? vec3(0.65) : (vec3(0.55, 0.82, 1.0) * 0.6 + keyCol * 0.22);
            glow += moteCol * mote * 0.65;
        }
    }
    return baseCol + glow;
}

// -----------------------------------------------------------------------------
// Raymarching & Bisection Refinement
// -----------------------------------------------------------------------------
float traceScene(vec3 ro, vec3 rd, out float hitMat, out float terraceP, out float isInt, out float crystalId) {
    float t = 0.015;
    float tPrev = 0.015;
    hitMat = -1.0;
    terraceP = 0.0;
    isInt = 0.0;
    crystalId = 0.0;

    for (int i = 0; i < 148; i++) {
        vec3 p = ro + rd * t;
        float tp, ii, cid;
        vec2 res = mapScene(p, tp, ii, cid);
        float d = res.x;
        float eps = 0.0005 + 0.00028 * t;

        if (d < eps) {
            if (d < 0.0) {
                float lo = tPrev;
                float hi = t;
                for (int b = 0; b < 5; b++) {
                    float mid = 0.5 * (lo + hi);
                    if (mapDist(ro + rd * mid) < 0.0) hi = mid;
                    else lo = mid;
                }
                t = hi;
            }
            vec2 fRes = mapScene(ro + rd * t, terraceP, isInt, crystalId);
            hitMat = fRes.y;
            return t;
        }

        tPrev = t;
        float stepLen = clamp(d * 0.55, 0.00022, 0.22);
        t += stepLen;
        if (t > FAR) break;
    }
    return -1.0;
}

// -----------------------------------------------------------------------------
// ACES Filmic Tonemapping, Camera & Main
// -----------------------------------------------------------------------------
vec3 acesFilm(vec3 x) {
    vec3 y = x / (1.0 + 0.04 * x);
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    return clamp(((y * (a * y + b)) / max(y * (c * y + d) + e, vec3(1e-5))) * 0.96, 0.0, 0.992);
}

void getCamera(out vec3 ro, out vec3 ta, out float focal) {
    float phase = fract(uTime / 3.0);
    float sway = 0.038 * sin(TAU * phase);
    if (uCamMode == 1) {
        // ~2.5x Macro close-up peering straight inside the hero hollow concentrically stepped hexagonal cup!
        ro = vec3(0.04 + sway * 0.32, 0.64, -0.88);
        ta = vec3(-0.02, 0.31, 0.04);
        focal = 2.48;
    } else {
        // Hero 3/4 alpine snowpit perspective showcasing the interlocking cluster of hollow striated cups
        ro = vec3(0.16 + sway, 0.82, -1.64);
        ta = vec3(-0.01, 0.30, 0.08);
        focal = 2.25;
    }
}

vec3 renderSample(vec2 offset) {
    vec3 ro, ta;
    float focal;
    getCamera(ro, ta, focal);

    vec3 fwd = safeNorm(ta - ro);
    vec3 right = safeNorm(cross(fwd, vec3(0.0, 1.0, 0.0)));
    vec3 up = cross(right, fwd);

    float minRes = max(1.0, min(uResolution.y, uResolution.x * 0.75));
    vec2 uv = (2.0 * (gl_FragCoord.xy + offset) - uResolution) / minRes;
    vec3 rd = safeNorm(focal * fwd + uv.x * right + uv.y * up);

    vec3 keyDir, keyCol, fillCol, rimDir, rimCol;
    getLights(keyDir, keyCol, fillCol, rimDir, rimCol);

    vec3 bgCol = snowpitBackdrop(rd, keyDir, keyCol);

    float hitMat, terraceP, isInt, crystalId;
    float t = traceScene(ro, rd, hitMat, terraceP, isInt, crystalId);

    vec3 col;
    float tSolid = FAR;
    if (t > 0.0) {
        tSolid = t;
        vec3 p = ro + rd * t;
        float pxSize = t / (focal * 0.5 * minRes);
        vec3 N = calcNormal(p, clamp(pxSize * 0.58, 0.00038, 0.0018));

        float sh = softShadow(p + N * 0.012, keyDir, 3.0);
        float ao = calcAO(p, N);

        if (hitMat > 0.5) {
            col = shadeHoarCup(p, N, rd, terraceP, isInt, crystalId, keyDir, keyCol, fillCol, rimDir, rimCol, sh, ao);
        } else {
            col = shadeSnowBed(p, N, rd, keyDir, keyCol, fillCol, sh, ao);
        }

        // Cool snowpit cavity depth fade
        float fog = 1.0 - exp(-sq(max(t - 1.6, 0.0) * 0.165));
        col = mix(col, bgCol, clamp(fog, 0.0, 0.94));
    } else {
        col = bgCol;
    }

    col = addRisingVaporMotes(col, ro, rd, tSolid, keyCol);

    // Subtle deep glacial cavity bounce so inter-crystal pore shadows stay rich & atmospheric (lumMin >= 4)
    col += (uLightMode == 1) ? vec3(0.008) : vec3(0.005, 0.009, 0.016);

    if (uLightMode == 1) {
        float g = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = vec3(g);
    }
    return max(vec3(0.0), col);
}

void main() {
    vec3 c0 = renderSample(vec2(-0.22,  0.18));
    vec3 c1 = renderSample(vec2( 0.22, -0.18));
    vec3 linear = 0.5 * (c0 + c1);

    vec3 mapped = acesFilm(linear * 0.92);
    vec3 srgb = pow(max(mapped, vec3(0.0)), vec3(1.0 / 2.2));
    if (uLightMode == 1) {
        srgb = vec3(srgb.g);
    }
    fragColor = vec4(clamp(srgb, 0.0, 1.0), 1.0);
}
