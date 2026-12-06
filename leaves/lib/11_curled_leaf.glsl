#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-leaves-lib-11-curled-leaf
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// Filmic curve by Krzysztof Narkowicz (CC0 or MIT).
// Smooth-min, Voronoi edges, and tetrahedral SDF normal helpers adapted from Inigo Quilez (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// =============================================================================
// 11 · curled_leaf — Relightable light transfer for a deeply curled leaf
// =============================================================================
// Botanical & physical structure:
//   - Conduplicate folded leaf blade (z in [-0.80, 0.80]) with an arched
//     midrib spine, strongly curled upward/inward lamina walls, subtle margin
//     undulation, 11 pairs of pinnate camptodromous secondary veins, fine
//     reticulate tertiary veinlets, and a curved cylindrical petiole.
//   - Neighboring curled surfaces cast crisp self-shadows across the central
//     crease and exchange rich chlorophyll-green indirect bounce light.
//   - Thin-leaf optical model (strictly energy-conserving rho + tau < 1):
//     glossy-satin adaxial inner cuticle, softer glaucous abaxial underside,
//     and vein-attenuated chartreuse-green Beer-Lambert transmission.
//   - Moving directional lamp rotates smoothly across the fold over a seamless
//     3.0 s cycle (hero pose at uTime = 1.2 s).
//   - Four relightable transport inspection modes (uTransportMode):
//       0 = Transfer reconstruction (direct + front/back SH-2 bounce & trans)
//       1 = Direct-only (direct diffuse/specular + crisp self-shadow)
//       2 = Indirect-only (chlorophyll green crease bounce + transmission)
//       3 = Reference (directly integrated multi-patch physical transport)
//
// Standard uniforms (Standalone Shader Contract):
//   uResolution    : viewport size in pixels (renders cleanly when set alone)
//   uTime          : elapsed seconds (3.0 s seamless lamp loop; hero at 1.2)
//   uOpen          : 0.0 = canonical deep fold, 1.0 = partially unfurled blade
//   uLightMode     : 0 = Hero orbit, 1 = Neutral Grayscale (R==G==B),
//                    2 = Grazing (phi=1.85), 3 = Backlit (phi=PI)
//   uCamMode       : 0 = Hero 3/4 view into the fold, 1 = ~2.5x Macro crease
// Optional paired-viewer uniforms (default 0 when unset):
//   uTransportMode : 0 = Transfer (SH-2), 1 = Direct, 2 = Indirect, 3 = Ref
//   uLightDir      : custom unit light direction when length(uLightDir) > 0.01
//   uCamPos        : custom camera position when length(uCamPos) > 0.01
//   uCamTarget     : custom camera target (used with uCamPos)
// =============================================================================

uniform vec2  uResolution;
uniform float uTime;
uniform float uOpen;
uniform int   uLightMode;
uniform int   uCamMode;
uniform int   uTransportMode;
uniform vec3  uLightDir;
uniform vec3  uCamPos;
uniform vec3  uCamTarget;

out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// -----------------------------------------------------------------------------
// Noise & SDF Utilities (Hoskins hash, Quilez smin, Narkowicz ACES)
// -----------------------------------------------------------------------------
float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
    float v = 0.56 * vnoise(p);
    v += 0.29 * vnoise(p * 2.07 + vec2(11.3, 5.7));
    v += 0.15 * vnoise(p * 4.19 - vec2(4.1, 13.9));
    return v;
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Botanical cellular areole reticle (Voronoi cell border distance, Quilez Voronoi edges)
float areoleNet(vec2 x) {
    vec2 n = floor(x);
    vec2 f = x - n;
    vec2 mr = vec2(0.0);
    float md = 8.0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 g = vec2(float(i), float(j));
            vec2 o = hash22(n + g);
            vec2 r = g + o - f;
            float d = dot(r, r);
            if (d < md) {
                md = d;
                mr = r;
            }
        }
    }
    float edge = 8.0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 g = vec2(float(i), float(j));
            vec2 o = hash22(n + g);
            vec2 r = g + o - f;
            vec2 dr = r - mr;
            float dr2 = dot(dr, dr);
            if (dr2 > 1e-5) {
                edge = min(edge, 0.5 * (dot(r, r) - md) * inversesqrt(dr2));
            }
        }
    }
    return edge;
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

vec2 boxIntersect(vec3 ro, vec3 rd, vec3 bmin, vec3 bmax) {
    vec3 inv = 1.0 / (rd + vec3(lessThan(abs(rd), vec3(1e-7))) * 1e-7);
    vec3 t0 = (bmin - ro) * inv;
    vec3 t1 = (bmax - ro) * inv;
    vec3 tsm = min(t0, t1);
    vec3 tbg = max(t0, t1);
    return vec2(max(max(tsm.x, tsm.y), tsm.z), min(min(tbg.x, tbg.y), tbg.z));
}

vec3 aces(vec3 x) {
    const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

// -----------------------------------------------------------------------------
// Canonical Curled-Leaf Geometry & Venation
// -----------------------------------------------------------------------------
float leafXMid(float u) {
    return 0.035 * sin(u * PI * 1.25 - 0.25);
}

float leafYArch(float u) {
    float du = u - 0.42;
    return -0.20 * du * du + 0.045 * sin(u * PI * 1.4);
}

float leafHalfWidth(float u) {
    float uc = clamp(u, 1e-5, 1.0 - 1e-5);
    float s = max(sin(pow(uc, 0.78) * PI), 0.0);
    return 0.48 * pow(max(s, 1e-6), 0.80) * (1.0 + 0.03 * sin(u * 12.0));
}

float leafFoldScale() {
    return mix(1.0, 0.36, clamp(uOpen, 0.0, 1.0));
}

float leafYFold(float lx, float u, float v) {
    float curl = (0.58 + 0.42 * sin(u * PI)) * leafFoldScale();
    const float rc = 0.048;
    float alx = abs(lx);
    float sgn = (lx >= 0.0) ? 1.0 : -1.0;
    float vTerm = 0.95 * (sqrt(lx * lx + rc * rc) - rc);
    float cTerm = 0.28 * pow(max(alx / 0.48, 1e-6), 2.6);
    float asym  = 0.045 * (lx / 0.48) * smoothstep(0.0, 0.35, alx);
    float ruff  = 0.016 * sin(u * 13.0 + 0.7 * sgn) * v * v * mix(1.0, 0.55, clamp(uOpen, 0.0, 1.0));
    return curl * (vTerm + cTerm + asym) + ruff;
}

vec3 leafSurfacePoint(float u, float v) {
    float z = u * 1.60 - 0.80;
    float w = leafHalfWidth(u);
    float lx = v * w;
    float x = leafXMid(u) + lx;
    float y = leafYArch(u) + leafYFold(lx, u, v);
    return vec3(x, y, z);
}

void leafSurfaceFrame(float u, float v, out vec3 P, out vec3 N, out float areaJac) {
    const float eps = 0.002;
    float u0 = clamp(u - eps, 1e-4, 1.0 - 1e-4);
    float u1 = clamp(u + eps, 1e-4, 1.0 - 1e-4);
    float v0 = clamp(v - eps, -1.0, 1.0);
    float v1 = clamp(v + eps, -1.0, 1.0);
    P = leafSurfacePoint(u, v);
    vec3 dPdu = (leafSurfacePoint(u1, v) - leafSurfacePoint(u0, v)) / max(u1 - u0, 1e-5);
    vec3 dPdv = (leafSurfacePoint(u, v1) - leafSurfacePoint(u, v0)) / max(v1 - v0, 1e-5);
    vec3 cr = cross(dPdu, dPdv);
    areaJac = length(cr);
    N = cr / max(areaJac, 1e-6);
}

void evalLeafVeins(float u, float lx, float v, out float midrib, out float secVein, out float puff) {
    float uc = clamp(u, 1e-5, 1.0);
    float q = abs(v);
    float midW = mix(0.030, 0.006, pow(uc, 0.85));
    midrib = exp(-(lx * lx) / (midW * midW))
           * smoothstep(-0.02, 0.03, u) * smoothstep(1.01, 0.93, u);

    float sgn = (v >= 0.0) ? 1.0 : -1.0;
    float archPhase = u * 11.0 - 0.85 * pow(max(q, 1e-5), 1.35) - 0.14 * sgn;
    float fPhase = fract(archPhase);
    float secDist = abs(fPhase - 0.5);
    float secW = mix(0.052, 0.030, q);
    float env = smoothstep(0.04, 0.15, u) * smoothstep(0.96, 0.82, u)
              * smoothstep(0.02, 0.10, q) * smoothstep(0.97, 0.82, q);
    secVein = exp(-(secDist * secDist) / (secW * secW)) * env;
    // Gentle bullate interveinal pillowing between secondary veins
    float pillow = sin(fPhase * PI);
    puff = pillow * pillow * env * (1.0 - midrib) * 0.0038;
}

float petioleSDF(vec3 p) {
    float zc = clamp(p.z, -1.16, -0.76);
    float s = clamp((-0.76 - zc) / 0.40, 0.0, 1.0);
    float baseX = leafXMid(0.0);
    float baseY = leafYArch(0.0) - 0.004;
    vec3 cl = vec3(
        baseX - 0.025 * s,
        baseY - 0.092 * s * s - 0.024 * s,
        zc
    );
    float rad = mix(0.024, 0.019, s) + 0.006 * smoothstep(0.75, 1.0, s);
    return length(p - cl) - rad;
}

// Fast distance-only query for raymarching and soft shadows
float leafDistOnly(vec3 p) {
    float u = clamp((p.z + 0.80) / 1.60, 0.0, 1.0);
    float w = leafHalfWidth(u);
    float lx = p.x - leafXMid(u);
    float v = clamp(lx / max(w, 1e-4), -1.0, 1.0);

    float dX = abs(lx) - w;
    float dZ = max(-0.80 - p.z, p.z - 0.80);
    float dPlan = (dX > 0.0 && dZ > 0.0) ? length(vec2(dX, dZ)) : max(dX, dZ);
    float planInvGrad = inversesqrt(1.0 + 0.70 / (sin(u * PI) + 0.30));
    dPlan *= planInvGrad;

    float midrib, secVein, puff;
    evalLeafVeins(u, lx, v, midrib, secVein, puff);

    float ySurf = leafYArch(u) + leafYFold(lx, u, v) + puff;
    // Conservative analytic slope bound for clean Lipschitz-1 distance on steep curled walls
    float curl = (0.58 + 0.42 * sin(u * PI)) * leafFoldScale();
    float alx = abs(lx);
    float dYdX = curl * (0.95 * alx / sqrt(lx * lx + 0.048 * 0.048)
                       + 1.51667 * pow(max(alx / 0.48, 1e-6), 1.6) + 0.16);
    float invGrad = inversesqrt(1.0 + dYdX * dYdX + 0.38);

    float halfT = 0.0068 + 0.013 * midrib * mix(1.0, 0.25, u) + 0.0030 * secVein;
    float dy = p.y - ySurf;
    // Midrib slightly channeled on adaxial inner face, bold rounded keel on abaxial underside
    float ridge = (dy >= 0.0)
        ? (-midrib * 0.0034 + secVein * 0.0014)
        : ( midrib * 0.0145 + secVein * 0.0028);
    float dSlab = (abs(dy) - max(halfT + ridge, 0.0058)) * invGrad;

    vec2 dw = vec2(dPlan, dSlab);
    float dBlade = min(max(dw.x, dw.y), 0.0) + length(max(dw, 0.0)) - 0.0030;
    float dPet = petioleSDF(p);
    return smin(dBlade, dPet, 0.022);
}

// Full attribute query at hit point
// attr: x = veinMask, y = side (+1 adaxial inner, -1 abaxial outer), z = u, w = v
vec2 leafSDF(vec3 p, out vec4 attr) {
    float u = clamp((p.z + 0.80) / 1.60, 0.0, 1.0);
    float w = leafHalfWidth(u);
    float lx = p.x - leafXMid(u);
    float v = clamp(lx / max(w, 1e-4), -1.0, 1.0);

    float dX = abs(lx) - w;
    float dZ = max(-0.80 - p.z, p.z - 0.80);
    float dPlan = (dX > 0.0 && dZ > 0.0) ? length(vec2(dX, dZ)) : max(dX, dZ);
    float planInvGrad = inversesqrt(1.0 + 0.70 / (sin(u * PI) + 0.30));
    dPlan *= planInvGrad;

    float midrib, secVein, puff;
    evalLeafVeins(u, lx, v, midrib, secVein, puff);

    float ySurf = leafYArch(u) + leafYFold(lx, u, v) + puff;
    float curl = (0.58 + 0.42 * sin(u * PI)) * leafFoldScale();
    float alx = abs(lx);
    float dYdX = curl * (0.95 * alx / sqrt(lx * lx + 0.048 * 0.048)
                       + 1.51667 * pow(max(alx / 0.48, 1e-6), 1.6) + 0.16);
    float invGrad = inversesqrt(1.0 + dYdX * dYdX + 0.38);

    float halfT = 0.0068 + 0.013 * midrib * mix(1.0, 0.25, u) + 0.0030 * secVein;
    float dy = p.y - ySurf;
    float ridge = (dy >= 0.0)
        ? (-midrib * 0.0034 + secVein * 0.0014)
        : ( midrib * 0.0145 + secVein * 0.0028);
    float dSlab = (abs(dy) - max(halfT + ridge, 0.0058)) * invGrad;

    vec2 dw = vec2(dPlan, dSlab);
    float dBlade = min(max(dw.x, dw.y), 0.0) + length(max(dw, 0.0)) - 0.0030;
    float dPet = petioleSDF(p);
    float d = smin(dBlade, dPet, 0.022);
    float part = (dPet < dBlade) ? 1.0 : 0.0;
    float veinMask = clamp(max(midrib, secVein * 0.58), 0.0, 1.0);
    attr = vec4(veinMask, (dy >= 0.0) ? 1.0 : -1.0, u, v);
    return vec2(d, part);
}

// Unit-sign tetrahedral SDF gradient (Quilez normalsSDF, immune to eps^2 underflow)
vec3 leafNormal(vec3 p, float eps) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * leafDistOnly(p + k.xyy * eps) +
        k.yyx * leafDistOnly(p + k.yyx * eps) +
        k.yxy * leafDistOnly(p + k.yxy * eps) +
        k.xxx * leafDistOnly(p + k.xxx * eps)
    );
}

// Zebra-free soft shadow over hero leaf SDF (prompt.md rule H.4)
float softShadow(vec3 ro, vec3 rd, float mint, float maxt, float kSharp) {
    float res = 1.0;
    float t = mint;
    for (int i = 0; i < 36; i++) {
        float h = leafDistOnly(ro + rd * t);
        if (h < 0.0005) return 0.0;
        res = min(res, kSharp * h / t);
        t += clamp(h * 0.72, 0.012, 0.075);
        if (t > maxt) break;
    }
    return clamp(res, 0.0, 1.0);
}

// Fast binary visibility test for reference interreflection patches
float hardVisibility(vec3 ro, vec3 rd, float maxt) {
    float t = 0.020;
    for (int i = 0; i < 22; i++) {
        float h = leafDistOnly(ro + rd * t);
        if (h < 0.0012) return 0.0;
        t += max(h * 0.80, 0.024);
        if (t > maxt) break;
    }
    return 1.0;
}

// -----------------------------------------------------------------------------
// Real SH Order-2 Basis & Procedural Transfer Reconstruction
// Baked from the exact canonical curled-leaf physical reference
// (16x23 surface patches, 256 Fibonacci lamp directions, 2-bounce fold radiosity).
// -----------------------------------------------------------------------------
void evalSH2Basis(vec3 d, out float sh[9]) {
    sh[0] = 0.28209479;
    sh[1] = 0.48860251 * d.y;
    sh[2] = 0.48860251 * d.z;
    sh[3] = 0.48860251 * d.x;
    sh[4] = 1.09254843 * d.x * d.y;
    sh[5] = 1.09254843 * d.y * d.z;
    sh[6] = 0.31539157 * (3.0 * d.z * d.z - 1.0);
    sh[7] = 1.09254843 * d.x * d.z;
    sh[8] = 0.54627422 * (d.x * d.x - d.y * d.y);
}

void buildPolyBasis(float u, float v, out vec4 p0, out vec4 p1, out vec4 p2, out vec4 p3, out vec4 p4) {
    float uc = u - 0.5;
    float u2 = uc * uc;
    float su = sin(u * PI);
    float v2 = v * v;
    float v3 = v2 * v;
    float v4 = v2 * v2;
    float cr = exp(-v2 * 7.5);
    p0 = vec4(1.0, uc, u2, su);
    p1 = vec4(v, v * uc, v * su, v2);
    p2 = vec4(v2 * uc, v2 * su, v3, v3 * su);
    p3 = vec4(v4, v4 * su, cr, cr * uc);
    p4 = vec4(cr * su, cr * v, cr * v * su, u2 * v2);
}

float evalSH2_BounceRefl(vec4 p0, vec4 p1, vec4 p2, vec4 p3, vec4 p4, float sh[9]) {
    float acc = 0.0;
    acc += (dot(p0,vec4(0.3948,-0.0547,-1.3321,-0.0308))+dot(p1,vec4(0.0424,0.0114,-0.0493,-0.2166))+dot(p2,vec4(0.0433,-0.2918,0.0030,-0.0257))+dot(p3,vec4(0.0208,0.2595,-0.0207,-0.0075))+dot(p4,vec4(-0.1179,-0.0472,0.0056,0.8674))) * sh[0];
    acc += (dot(p0,vec4(0.4210,-0.0512,-1.4009,-0.0468))+dot(p1,vec4(0.0445,0.0105,-0.0433,-0.2026))+dot(p2,vec4(0.0443,-0.3556,0.0030,-0.0312))+dot(p3,vec4(0.0261,0.2880,-0.0328,-0.0161))+dot(p4,vec4(-0.0940,-0.0579,0.0332,0.7637))) * sh[1];
    acc += (dot(p0,vec4(-0.1034,0.1402,0.3468,0.1360))+dot(p1,vec4(-0.0007,0.0321,0.0026,0.3868))+dot(p2,vec4(-0.0749,-0.4489,0.0056,-0.0084))+dot(p3,vec4(-0.0277,0.0611,0.0044,-0.0176))+dot(p4,vec4(-0.0141,-0.0146,0.0201,-1.4370))) * sh[2];
    acc += (dot(p0,vec4(-0.0112,-0.0005,0.0262,-0.0007))+dot(p1,vec4(0.0354,-0.0402,0.1623,0.0960))+dot(p2,vec4(0.0063,-0.1099,-0.0032,-0.1255))+dot(p3,vec4(-0.0132,0.0197,-0.0033,0.0043))+dot(p4,vec4(-0.0046,0.0368,0.4365,-0.2798))) * sh[3];
    acc += (dot(p0,vec4(0.0035,-0.0015,-0.0376,-0.0088))+dot(p1,vec4(0.0355,-0.0370,0.1404,0.0616))+dot(p2,vec4(0.0064,-0.0819,-0.0054,-0.1087))+dot(p3,vec4(-0.0145,0.0261,-0.0011,0.0051))+dot(p4,vec4(-0.0127,0.0028,0.5452,-0.1286))) * sh[4];
    acc += (dot(p0,vec4(-0.0344,0.0911,0.0944,0.0553))+dot(p1,vec4(-0.0001,0.0280,0.0019,0.2412))+dot(p2,vec4(-0.0514,-0.2840,0.0038,-0.0061))+dot(p3,vec4(-0.0181,0.0419,0.0003,-0.0065))+dot(p4,vec4(-0.0050,-0.0146,0.0219,-0.8920))) * sh[5];
    acc += (dot(p0,vec4(-0.1448,0.0061,0.5163,0.0981))+dot(p1,vec4(-0.0022,-0.0022,0.0071,0.1612))+dot(p2,vec4(-0.0055,-0.0991,-0.0031,0.0039))+dot(p3,vec4(-0.0131,-0.0220,0.0062,0.0026))+dot(p4,vec4(0.0118,0.0249,-0.0127,-0.6027))) * sh[6];
    acc += (dot(p0,vec4(0.0126,0.0037,-0.0630,-0.0125))+dot(p1,vec4(-0.0093,0.0902,0.0229,0.0287))+dot(p2,vec4(0.0030,-0.0311,0.0065,-0.0158))+dot(p3,vec4(-0.0028,0.0040,0.0028,-0.0121))+dot(p4,vec4(-0.0044,-0.0707,0.1356,-0.0960))) * sh[7];
    acc += (dot(p0,vec4(-0.1461,0.0133,0.4456,0.0064))+dot(p1,vec4(-0.0209,-0.0010,0.0059,-0.0192))+dot(p2,vec4(-0.0165,0.2807,0.0012,0.0182))+dot(p3,vec4(-0.0135,-0.1423,0.0301,0.0182))+dot(p4,vec4(-0.0104,0.0275,-0.0579,0.1571))) * sh[8];
    return acc;
}

float evalSH2_BounceTrans(vec4 p0, vec4 p1, vec4 p2, vec4 p3, vec4 p4, float sh[9]) {
    float acc = 0.0;
    acc += (dot(p0,vec4(0.1634,-0.0783,-0.3644,0.3592))+dot(p1,vec4(0.0517,0.0130,-0.0571,0.2725))+dot(p2,vec4(0.0599,-1.0299,0.0062,-0.0386))+dot(p3,vec4(-0.0019,0.4197,-0.0245,-0.0126))+dot(p4,vec4(-0.1571,-0.0660,0.0247,-1.0182))) * sh[0];
    acc += (dot(p0,vec4(-0.4429,0.0487,1.4556,0.0657))+dot(p1,vec4(-0.0471,-0.0094,0.0411,0.1760))+dot(p2,vec4(-0.0439,0.4067,-0.0018,0.0332))+dot(p3,vec4(-0.0328,-0.2987,0.0449,0.0227))+dot(p4,vec4(0.0654,0.0708,-0.0762,-0.5992))) * sh[1];
    acc += (dot(p0,vec4(0.0714,-0.1021,-0.2402,-0.0980))+dot(p1,vec4(-0.0003,-0.0350,-0.0015,-0.2957))+dot(p2,vec4(0.0537,0.3473,-0.0037,0.0061))+dot(p3,vec4(0.0203,-0.0484,-0.0016,0.0144))+dot(p4,vec4(0.0077,0.0183,-0.0268,1.1044))) * sh[2];
    acc += (dot(p0,vec4(-0.0215,0.0039,0.1253,0.0174))+dot(p1,vec4(-0.0649,0.0693,-0.2466,-0.1504))+dot(p2,vec4(-0.0126,0.2196,0.0132,0.1796))+dot(p3,vec4(0.0295,-0.0712,0.0025,-0.0084))+dot(p4,vec4(0.0269,0.0893,-1.2785,0.3813))) * sh[3];
    acc += (dot(p0,vec4(-0.0267,-0.0045,0.0873,0.0392))+dot(p1,vec4(0.0519,-0.0322,0.0855,0.0893))+dot(p2,vec4(0.0089,-0.1411,-0.0206,-0.0609))+dot(p3,vec4(-0.0193,0.0512,-0.0016,0.0050))+dot(p4,vec4(-0.0193,-0.0243,0.7137,-0.2166))) * sh[4];
    acc += (dot(p0,vec4(-0.0246,0.0648,0.0676,0.0404))+dot(p1,vec4(0.0006,0.0241,0.0007,0.1661))+dot(p2,vec4(-0.0350,-0.1974,0.0022,-0.0039))+dot(p3,vec4(-0.0128,0.0301,0.0001,-0.0079))+dot(p4,vec4(-0.0032,-0.0146,0.0225,-0.6104))) * sh[5];
    acc += (dot(p0,vec4(0.0115,0.0253,-0.1170,-0.1555))+dot(p1,vec4(-0.0104,-0.0018,0.0122,-0.1403))+dot(p2,vec4(-0.0179,0.3487,-0.0035,0.0119))+dot(p3,vec4(0.0040,-0.1184,0.0048,0.0030))+dot(p4,vec4(0.0444,0.0243,-0.0135,0.5333))) * sh[6];
    acc += (dot(p0,vec4(-0.0184,0.0162,0.0633,0.0206))+dot(p1,vec4(-0.0032,0.0476,0.0092,0.0694))+dot(p2,vec4(-0.0065,-0.0754,0.0024,-0.0059))+dot(p3,vec4(-0.0043,0.0075,0.0020,-0.0070))+dot(p4,vec4(-0.0037,-0.0406,0.0908,-0.2609))) * sh[7];
    acc += (dot(p0,vec4(-0.3883,-0.0182,1.4407,0.4357))+dot(p1,vec4(-0.0104,-0.0001,-0.0001,0.5207))+dot(p2,vec4(0.0055,-0.5543,0.0055,0.0002))+dot(p3,vec4(-0.0458,0.0534,0.0316,0.0154))+dot(p4,vec4(-0.0728,0.0170,-0.0621,-1.8735))) * sh[8];
    return acc;
}

float evalSH2_TransFront(vec4 p0, vec4 p1, vec4 p2, vec4 p3, vec4 p4, float sh[9]) {
    float acc = 0.0;
    acc += (dot(p0,vec4(0.8602,0.0050,0.1094,0.0233))+dot(p1,vec4(0.0030,-0.0034,0.0008,-0.0654))+dot(p2,vec4(-0.0049,0.0640,0.0043,-0.0091))+dot(p3,vec4(0.0043,0.0004,-0.0012,-0.0030))+dot(p4,vec4(0.0026,0.0024,0.0040,0.2278))) * sh[0];
    acc += (dot(p0,vec4(-0.7239,-0.1041,-0.8466,0.2778))+dot(p1,vec4(0.0246,0.0061,0.0727,0.4236))+dot(p2,vec4(-0.0645,-0.7360,0.0168,-0.1212))+dot(p3,vec4(0.0330,0.3771,-0.0927,0.0742))+dot(p4,vec4(-0.3559,-0.0833,0.0751,-1.6433))) * sh[1];
    acc += (dot(p0,vec4(-0.0429,-0.4765,0.2033,0.0017))+dot(p1,vec4(0.0030,0.3472,0.0128,-1.8617))+dot(p2,vec4(-0.1390,1.8778,0.0237,-0.0353))+dot(p3,vec4(-0.0219,0.0459,0.0174,-0.0145))+dot(p4,vec4(-0.0560,-0.0559,0.0828,7.9714))) * sh[2];
    acc += (dot(p0,vec4(-0.3763,0.0099,1.8008,0.4597))+dot(p1,vec4(0.8121,-0.2794,0.5157,-0.8602))+dot(p2,vec4(0.0677,0.6936,-0.3339,0.0097))+dot(p3,vec4(-0.0501,0.1458,-0.0404,-0.0072))+dot(p4,vec4(-0.0347,0.5612,2.5306,4.2792))) * sh[3];
    acc += (dot(p0,vec4(0.1020,-0.0309,-0.7400,-0.0944))+dot(p1,vec4(-0.6413,0.0813,0.0845,0.6571))+dot(p2,vec4(-0.0187,-0.6230,0.2811,-0.0726))+dot(p3,vec4(-0.0323,-0.0059,0.0666,0.0284))+dot(p4,vec4(-0.0793,-0.5861,-1.6995,-2.7015))) * sh[4];
    acc += (dot(p0,vec4(0.1330,0.3200,-0.5167,-0.1311))+dot(p1,vec4(-0.0061,-0.2459,-0.0055,1.3019))+dot(p2,vec4(0.0326,-1.2556,-0.0244,0.0368))+dot(p3,vec4(0.0349,-0.0941,-0.0271,0.0731))+dot(p4,vec4(0.0845,0.0601,-0.0880,-5.6364))) * sh[5];
    acc += (dot(p0,vec4(-0.1078,0.0140,-0.4720,-0.1453))+dot(p1,vec4(-0.0478,-0.0177,0.0548,0.3196))+dot(p2,vec4(0.0173,-0.3122,-0.0080,0.0039))+dot(p3,vec4(0.0117,-0.0146,0.0036,0.0041))+dot(p4,vec4(0.0032,-0.0045,-0.0004,-1.2402))) * sh[6];
    acc += (dot(p0,vec4(-0.0569,0.0597,0.1602,0.0682))+dot(p1,vec4(0.0376,-0.4277,-0.0821,0.0819))+dot(p2,vec4(0.0849,-0.0934,-0.0028,0.0168))+dot(p3,vec4(-0.0128,0.0207,0.0162,-0.0457))+dot(p4,vec4(-0.0261,0.1280,-0.3196,-0.2794))) * sh[7];
    acc += (dot(p0,vec4(0.1259,-0.1543,-1.6384,0.2745))+dot(p1,vec4(0.0854,0.0204,0.0061,0.7840))+dot(p2,vec4(-0.0435,-1.4477,0.0095,-0.1182))+dot(p3,vec4(0.0678,0.5593,-0.1721,0.0995))+dot(p4,vec4(-0.4628,-0.1205,0.1556,-3.2635))) * sh[8];
    return acc;
}

float evalSH2_TransBack(vec4 p0, vec4 p1, vec4 p2, vec4 p3, vec4 p4, float sh[9]) {
    float acc = 0.0;
    acc += (dot(p0,vec4(0.5540,0.0593,0.9291,-0.0909))+dot(p1,vec4(-0.0617,-0.0121,0.0607,0.2373))+dot(p2,vec4(-0.0403,0.2965,0.0073,0.0325))+dot(p3,vec4(-0.1029,-0.1594,0.0493,0.0191))+dot(p4,vec4(0.0257,0.0729,-0.0142,-0.5740))) * sh[0];
    acc += (dot(p0,vec4(0.4803,0.0842,1.5774,0.0579))+dot(p1,vec4(-0.0390,-0.0136,-0.0147,-0.4488))+dot(p2,vec4(0.0438,0.7044,0.0099,0.0471))+dot(p3,vec4(-0.0605,-0.2634,0.1217,-0.0133))+dot(p4,vec4(0.0426,0.0468,0.0386,1.9953))) * sh[1];
    acc += (dot(p0,vec4(0.0937,0.7152,-0.6418,-0.0256))+dot(p1,vec4(0.0185,-0.2851,-0.0364,1.6503))+dot(p2,vec4(0.1064,-1.6783,-0.0321,0.0453))+dot(p3,vec4(-0.0351,0.0173,0.0408,-0.0941))+dot(p4,vec4(-0.0376,0.0215,-0.0318,-6.6769))) * sh[2];
    acc += (dot(p0,vec4(0.3408,-0.0037,-1.6886,-0.3754))+dot(p1,vec4(-0.6310,0.1661,-0.1680,0.9269))+dot(p2,vec4(-0.0577,-0.9697,0.2834,-0.2685))+dot(p3,vec4(-0.0565,0.0824,0.0265,-0.0098))+dot(p4,vec4(-0.0219,-0.4432,0.0941,-3.8395))) * sh[3];
    acc += (dot(p0,vec4(0.3875,-0.0070,-1.8179,-0.4364))+dot(p1,vec4(-0.4985,0.1245,-0.4136,0.1473))+dot(p2,vec4(-0.0479,-0.0659,0.1774,0.2461))+dot(p3,vec4(0.0004,-0.0181,0.0243,0.0020))+dot(p4,vec4(-0.0159,-0.5917,-0.1606,-0.9083))) * sh[4];
    acc += (dot(p0,vec4(0.2115,0.5060,-0.9880,-0.1722))+dot(p1,vec4(0.0128,-0.2522,-0.0269,1.8434))+dot(p2,vec4(-0.1405,-1.9044,-0.0400,0.0515))+dot(p3,vec4(-0.0404,0.0405,0.0011,0.0856))+dot(p4,vec4(0.0278,0.0192,-0.0406,-7.4363))) * sh[5];
    acc += (dot(p0,vec4(0.1167,-0.0644,-1.2806,-0.1249))+dot(p1,vec4(-0.0616,-0.0142,0.0594,0.5127))+dot(p2,vec4(0.0488,-0.6940,-0.0177,0.0061))+dot(p3,vec4(0.1123,-0.0554,-0.0226,0.0136))+dot(p4,vec4(-0.0469,-0.0442,0.0329,-2.5323))) * sh[6];
    acc += (dot(p0,vec4(0.0439,-0.0182,-0.2634,-0.0430))+dot(p1,vec4(0.1230,-0.8538,-0.2575,-0.2933))+dot(p2,vec4(0.0769,0.3070,-0.0642,0.1467))+dot(p3,vec4(-0.0131,0.0084,0.0238,-0.0291))+dot(p4,vec4(-0.0301,0.1356,-0.2422,1.2594))) * sh[7];
    acc += (dot(p0,vec4(-0.2891,-0.0371,-0.2360,0.0105))+dot(p1,vec4(0.0072,0.0067,0.1136,0.2718))+dot(p2,vec4(-0.1321,0.1507,0.0371,-0.1241))+dot(p3,vec4(-0.0351,0.1067,-0.1435,0.0687))+dot(p4,vec4(-0.1042,0.0384,-0.0857,-0.8608))) * sh[8];
    return acc;
}

// Directly integrated physical reference for inner-fold green bounce & thin-leaf transmission
void evalReferenceTransport(
    vec3 P, vec3 Nf, float side, vec3 L,
    out float bounceRefl, out float bounceTrans, out float transDirect
) {
    bounceRefl = 0.0;
    bounceTrans = 0.0;

    // Direct thin-leaf transmission through the hit sheet with real raymarched visibility
    float backNoL = max(dot(-Nf, L), 0.0);
    float visOpp = (backNoL > 0.001) ? hardVisibility(P - Nf * 0.016, L, 1.5) : 0.0;
    transDirect = backNoL * visOpp;

    // Concave adaxial inner fold radiosity integral over stratified 7x9 = 63 emitter patches
    if (side > 0.0) {
        const int NU = 7;
        const int NV = 9;
        const float du = 0.90 / float(NU);
        const float dv = 1.88 / float(NV);
        for (int iu = 0; iu < NU; iu++) {
            float uj = 0.05 + (float(iu) + 0.5) * du;
            for (int iv = 0; iv < NV; iv++) {
                float vj = -0.94 + (float(iv) + 0.5) * dv;
                vec3 Q, Nq;
                float jac;
                leafSurfaceFrame(uj, vj, Q, Nq, jac);
                vec3 D = Q - P;
                float d2 = dot(D, D);
                if (d2 < 0.0018) continue;
                float invD = inversesqrt(d2);
                vec3 w = D * invD;
                float cosI = max(dot(Nf, w), 0.0);
                float cosJ = max(dot(Nq, -w), 0.0);
                float Fij = (cosI * cosJ / (PI * (d2 + 0.0028))) * (jac * du * dv);
                if (Fij < 1e-4) continue;

                float nqL = dot(Nq, L);
                if (nqL > 0.0) {
                    float visQ = hardVisibility(Q + Nq * 0.014, L, 1.5);
                    bounceRefl += Fij * nqL * visQ;
                } else {
                    float visQb = hardVisibility(Q - Nq * 0.014, L, 1.5);
                    bounceTrans += Fij * (-nqL) * visQb;
                }
            }
        }
        // Subtle 2nd-bounce geometric closure matching the baked reference
        bounceRefl *= 1.16;
        bounceTrans *= 1.16;
    }
}

// -----------------------------------------------------------------------------
// Lighting & Orbit Configuration
// -----------------------------------------------------------------------------
vec3 orbitLampDir(float phi) {
    return normalize(vec3(
        sin(phi) * 0.92,
        0.52 * cos(phi) + 0.18,
        0.38 * cos(phi - 0.85)
    ));
}

void getLighting(out vec3 keyDir, out vec3 keyCol, out vec3 fillDir, out vec3 fillCol, out vec3 bgTop, out vec3 bgBot) {
    bgTop = vec3(0.088, 0.104, 0.096);
    bgBot = vec3(0.028, 0.034, 0.031);

    if (uLightMode == 1) {
        // Neutral studio clay light for strict grayscale inspection
        keyDir  = orbitLampDir(0.82);
        keyCol  = vec3(3.15);
        fillDir = normalize(vec3(-0.65, 0.55, 0.52));
        fillCol = vec3(0.38);
        bgTop   = vec3(0.115);
        bgBot   = vec3(0.036);
    } else if (uLightMode == 2) {
        // Bright grazing light across the fold lip (phi = 1.85)
        keyDir  = orbitLampDir(1.85);
        keyCol  = vec3(4.15, 3.90, 3.30);
        fillDir = normalize(vec3(-0.55, 0.60, 0.58));
        fillCol = vec3(0.24, 0.30, 0.28);
        bgTop   = vec3(0.080, 0.094, 0.088);
        bgBot   = vec3(0.025, 0.030, 0.027);
    } else if (uLightMode == 3) {
        // Dramatic backlit translucency (phi = PI)
        keyDir  = orbitLampDir(PI);
        keyCol  = vec3(4.95, 4.65, 3.70);
        fillDir = normalize(vec3(-0.42, 0.68, 0.60));
        fillCol = vec3(0.26, 0.31, 0.30);
        bgTop   = vec3(0.072, 0.086, 0.078);
        bgBot   = vec3(0.022, 0.027, 0.024);
    } else {
        // Hero seamless 3.0 s rotating lamp across the fold (hero pose at uTime = 1.2)
        float phase = fract((uTime - 1.2) / 3.0);
        float phi = phase * TAU + 0.82;
        keyDir  = (length(uLightDir) > 0.01) ? normalize(uLightDir) : orbitLampDir(phi);
        keyCol  = vec3(3.65, 3.48, 3.02);
        fillDir = normalize(vec3(-0.68, 0.50, 0.54));
        fillCol = vec3(0.26, 0.32, 0.30);
    }
}

// -----------------------------------------------------------------------------
// Shading & Relightable Transport Evaluation
// -----------------------------------------------------------------------------
vec3 shadeLeaf(vec3 ro, vec3 rd, float t, float part, vec4 attr, float pxScale) {
    vec3 P = ro + rd * t;
    // Keep normal tap radius strictly smaller than 0.25 * blade half-thickness to prevent edge bleed
    float eps = clamp(t * pxScale * 0.42, 0.00028, 0.0011);
    vec3 N = leafNormal(P, eps);
    vec3 V = -rd;
    vec3 Nf = faceforward(N, rd, N);

    float veinMask = attr.x;
    float side = attr.y;
    float u = attr.z;
    float v = attr.w;

    // Anti-aliased botanical areole tertiary venation & gentle cellular micro-texture
    float detailFade = clamp(1.0 - pxScale * t * 125.0, 0.0, 1.0);
    vec2 leafUV = vec2(v * 0.48, u * 1.60);
    float micro = (fbm2(leafUV * 22.0) - 0.5) * detailFade;
    float areole = areoleNet(leafUV * 34.0);
    float tertVein = smoothstep(0.095, 0.015, areole) * detailFade * (1.0 - veinMask);
    // Subtle translucent waxy cuticle sheen variation across interveinal cells
    float cutiVar = (vnoise(leafUV * 85.0) - 0.5) * detailFade;

    // Subtle tangent-space normal micro-perturbation along polygonal areole veinlets
    vec3 upRef = (abs(Nf.y) < 0.92) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    vec3 T = normalize(cross(upRef, Nf));
    vec3 B = cross(Nf, T);
    float nGradX = (vnoise(leafUV * 54.0 + vec2(0.03, 0.0)) - vnoise(leafUV * 54.0 - vec2(0.03, 0.0)));
    float nGradY = (vnoise(leafUV * 54.0 + vec2(0.0, 0.03)) - vnoise(leafUV * 54.0 - vec2(0.0, 0.03)));
    Nf = normalize(Nf + (T * nGradX + B * nGradY) * (0.042 * detailFade * (1.0 - part)));

    vec3 keyDir, keyCol, fillDir, fillCol, bgTop, bgBot;
    getLighting(keyDir, keyCol, fillDir, fillCol, bgTop, bgBot);

    // Exact shared linear optical constants (#7, strictly rho + tau < 1)
    vec3 adaxLam = vec3(0.095, 0.360, 0.048) * (1.0 + micro * 0.14 + cutiVar * 0.05);
    vec3 adaxVn  = vec3(0.220, 0.420, 0.085);
    vec3 abaxLam = vec3(0.160, 0.380, 0.110) * (1.0 + micro * 0.10);
    vec3 abaxVn  = vec3(0.260, 0.450, 0.140);
    vec3 petCol  = vec3(0.135, 0.290, 0.062) * (1.0 + micro * 0.12);

    float vnMix = clamp(veinMask * 0.65 + tertVein * 0.12, 0.0, 1.0);
    vec3 albedo = (side > 0.0) ? mix(adaxLam, adaxVn, vnMix) : mix(abaxLam, abaxVn, vnMix);
    if (part > 0.5) albedo = petCol;

    float rough = (side > 0.0) ? mix(0.24, 0.36, veinMask) + cutiVar * 0.03 : mix(0.58, 0.65, veinMask);
    if (part > 0.5) rough = 0.50;
    float F0 = (side > 0.0) ? 0.042 : 0.025;

    // Thin-leaf transmittance (strictly rho + tau < 1, attenuated along thicker veins)
    vec3 tau = vec3(0.160, 0.420, 0.045) * exp(-veinMask * vec3(1.6, 1.2, 2.2));
    if (part > 0.5) tau *= 0.05;

    // Direct self-shadowed illumination (GGX specular + energy-conserving Lambertian diffuse)
    float sh = softShadow(P + Nf * 0.013, keyDir, 0.018, 1.75, 16.0);
    float NoL = max(dot(Nf, keyDir), 0.0);
    float NoV = max(dot(Nf, V), 1e-4);
    vec3 H = normalize(keyDir + V);
    float NoH = max(dot(Nf, H), 0.0);
    float VoH = max(dot(V, H), 0.0);

    float a2 = rough * rough;
    a2 = a2 * a2;
    float denom = NoH * NoH * (a2 - 1.0) + 1.0;
    float D = a2 / (PI * denom * denom + 1e-5);
    float F = F0 + (1.0 - F0) * pow(max(1.0 - VoH, 0.0), 5.0);
    float kG = (rough + 1.0);
    kG = kG * kG * 0.125;
    float G = (NoV / (NoV * (1.0 - kG) + kG)) * (NoL / (NoL * (1.0 - kG) + kG));

    vec3 spec = vec3(D * F * G / (4.0 * NoV * NoL + 1e-4)) * NoL * keyCol * sh;
    vec3 diff = (albedo / PI) * (1.0 - F) * NoL * keyCol * sh;

    // Subtle studio rim / waxy cuticle sheen
    vec3 R = reflect(-V, Nf);
    float skyF = F0 + (1.0 - F0) * pow(max(1.0 - NoV, 0.0), 5.0);
    vec3 envSpec = mix(vec3(0.022, 0.030, 0.026), vec3(0.24, 0.28, 0.25), smoothstep(-0.1, 0.7, R.y))
                 * skyF * ((side > 0.0) ? 0.68 : 0.20);

    // Restrained studio ambient so deep fold shadow reads dramatically in direct-only mode
    float creaseOpen = smoothstep(0.0, 0.80, abs(v)) * 0.55 + 0.45;
    float ao = (side > 0.0) ? mix(0.32, 1.0, creaseOpen) : 0.90;
    vec3 fill = (albedo / PI) * max(dot(Nf, fillDir), 0.0) * fillCol * ao;
    vec3 amb  = albedo * mix(vec3(0.022, 0.028, 0.024), vec3(0.058, 0.068, 0.060), Nf.y * 0.5 + 0.5) * ao;

    vec3 directTotal = amb + fill + diff + spec + envSpec;

    // Indirect chlorophyll-green crease bounce + thin-leaf front/back transmission
    float bounceRefl = 0.0;
    float bounceTrans = 0.0;
    float transDirect = 0.0;

    if (uTransportMode == 3) {
        // Mode 3: Directly integrated physical reference
        evalReferenceTransport(P, Nf, side, keyDir, bounceRefl, bounceTrans, transDirect);
    } else if (uTransportMode != 1) {
        // Modes 0 & 2: Relightable SH-2 transfer reconstruction (front/back separated)
        float shL[9];
        evalSH2Basis(keyDir, shL);
        // Gentle band-2 Hanning window (0.88) suppresses grazing-light negative ringing
        shL[4] *= 0.88; shL[5] *= 0.88; shL[6] *= 0.88; shL[7] *= 0.88; shL[8] *= 0.88;

        vec4 p0, p1, p2, p3, p4;
        buildPolyBasis(u, v, p0, p1, p2, p3, p4);

        // Scale crease coupling smoothly when blade is unfurled with uOpen > 0
        float foldCoupling = leafFoldScale() * leafFoldScale();
        if (side > 0.0 && part < 0.5) {
            bounceRefl  = max(evalSH2_BounceRefl(p0, p1, p2, p3, p4, shL), 0.0) * foldCoupling;
            bounceTrans = max(evalSH2_BounceTrans(p0, p1, p2, p3, p4, shL), 0.0) * foldCoupling;
            float rawTF = max(evalSH2_TransFront(p0, p1, p2, p3, p4, shL), 0.0);
            float hemiGuard = smoothstep(-0.04, 0.12, dot(-Nf, keyDir));
            transDirect = mix(rawTF, max(dot(-Nf, keyDir), 0.0), clamp(uOpen, 0.0, 1.0)) * hemiGuard;
        } else if (part < 0.5) {
            float rawTB = max(evalSH2_TransBack(p0, p1, p2, p3, p4, shL), 0.0);
            float hemiGuard = smoothstep(-0.04, 0.12, dot(-Nf, keyDir));
            transDirect = mix(rawTB, max(dot(-Nf, keyDir), 0.0), clamp(uOpen, 0.0, 1.0)) * hemiGuard;
        }
    }

    // Chlorophyll-green crease interreflection: G^2 spectral enrichment from wall-to-wall bounce
    vec3 srcReflSpec  = vec3(0.095, 0.400, 0.045);
    vec3 srcTransSpec = vec3(0.165, 0.440, 0.045);
    vec3 bounceCol = (albedo / PI) * (bounceRefl * srcReflSpec + bounceTrans * srcTransSpec) * keyCol * 3.15;

    // Thin-leaf forward-biased Beer-Lambert transmission (vivid yellow-green glow under backlight)
    float forwardPhase = 0.58 + 0.62 * pow(max(dot(V, -keyDir), 0.0), 2.5);
    vec3 transCol = (tau / PI) * transDirect * keyCol * forwardPhase * 0.95;

    vec3 indirectTotal = bounceCol + transCol;

    vec3 col;
    if (uTransportMode == 1) {
        // Direct-only: crisp self-shadow, zero crease bounce / zero transmission
        col = directTotal;
    } else if (uTransportMode == 2) {
        // Indirect-only: pure chlorophyll green crease bounce + thin-leaf transmission
        vec3 anchor = albedo * (0.016 + 0.022 * pow(max(1.0 - NoV, 0.0), 2.5));
        col = anchor + indirectTotal * 1.75;
    } else {
        // Mode 0 (SH-2 Transfer reconstruction) or Mode 3 (Reference)
        col = directTotal + indirectTotal;
    }

    if (uLightMode == 1) {
        // Strict neutral grayscale (R == G == B) showing sculpted geometry & self-shadowing
        float clayDiff = (0.34 / PI) * NoL * keyCol.r * sh;
        float clayFill = (0.34 / PI) * max(dot(Nf, fillDir), 0.0) * fillCol.r * ao;
        float claySpec = (D * F * G / (4.0 * NoV * NoL + 1e-4)) * NoL * keyCol.r * sh * 0.35;
        float clayBounce = (0.34 / PI) * (bounceRefl * 0.36 + bounceTrans * 0.20) * keyCol.r * 2.2;
        float clayAmb  = 0.036 * (0.55 + 0.45 * Nf.y) * ao;
        float lum = clayAmb + clayFill + clayDiff + claySpec + clayBounce;
        return vec3(lum);
    }

    return col;
}

// -----------------------------------------------------------------------------
// Main Raymarch & Display
// -----------------------------------------------------------------------------
void main() {
    vec2 res = (uResolution.x > 1.0 && uResolution.y > 1.0) ? uResolution : vec2(1200.0, 900.0);
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / res.y;

    // Hero 3/4 oblique view cleanly inside the open fold cone showing BOTH curled wings,
    // midrib crease, cast self-shadow, green crease bleed, and curved petiole with balanced margin;
    // Macro C=1 zooms ~2.5x straight into the shadowed crease & arching veins.
    vec3 camPos = (uCamMode == 1) ? vec3(-0.24, 0.94, 0.96) : vec3(-0.62, 2.08, 2.30);
    vec3 camTar = (uCamMode == 1) ? vec3( 0.04, 0.18, 0.00) : vec3( 0.00, 0.14, -0.02);
    float fov   = (uCamMode == 1) ? 31.0 : 38.0;

    if (length(uCamPos) > 0.01) {
        camPos = uCamPos;
        camTar = uCamTarget;
    }

    vec3 ww = normalize(camTar - camPos);
    vec3 up = (abs(ww.y) > 0.98) ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
    vec3 uu = normalize(cross(ww, up));
    vec3 vv = cross(uu, ww);
    float fl = 0.5 / tan(radians(fov) * 0.5);
    vec3 rd = normalize(uu * uv.x + vv * uv.y + ww * fl);
    float pxScale = 1.0 / (res.y * fl);

    vec3 keyDir, keyCol, fillDir, fillCol, bgTop, bgBot;
    getLighting(keyDir, keyCol, fillDir, fillCol, bgTop, bgBot);
    float bgGrad = smoothstep(-0.55, 0.55, uv.y);
    vec3 col = mix(bgBot, bgTop, bgGrad) * (1.0 - 0.18 * dot(uv, uv));

    // Tight AABB pre-intersection rejects background rays in O(1)
    vec2 box = boxIntersect(camPos, rd, vec3(-0.60, -0.24, -1.24), vec3(0.60, 0.90, 0.88));
    if (box.y > max(box.x, 0.0)) {
        float t = max(box.x, 0.001);
        float tMax = box.y;
        float prevT = t;
        float d = 1e5;
        bool found = false;

        // Safe conservative stepping: minStep (0.00024) < 0.5 * hitEps (0.00055)
        for (int i = 0; i < 256; i++) {
            d = leafDistOnly(camPos + rd * t);
            if (d < 0.00055) { found = true; break; }
            prevT = t;
            t += clamp(d * 0.56, 0.00024, 0.052);
            if (t > tMax) break;
        }
        if (found) {
            // 6-step binary bisection for crisp thin-edge silhouette & zero contour slicing
            if (d < 0.0) {
                float lo = prevT, hi = t;
                for (int j = 0; j < 6; j++) {
                    float mid = 0.5 * (lo + hi);
                    if (leafDistOnly(camPos + rd * mid) < 0.0) hi = mid; else lo = mid;
                }
                t = 0.5 * (lo + hi);
            }
            vec4 attr;
            vec2 hit = leafSDF(camPos + rd * t, attr);
            col = shadeLeaf(camPos, rd, t, hit.y, attr, pxScale);
        }
    }

    col = aces(max(col, 0.0));
    col = pow(max(col, 0.0), vec3(1.0 / 2.2));
    if (uLightMode == 1) {
        float g = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = vec3(g);
    }
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
