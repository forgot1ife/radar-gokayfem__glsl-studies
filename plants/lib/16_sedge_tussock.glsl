#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-plants-lib-16-sedge-tussock
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// Filmic curve by Krzysztof Narkowicz (CC0 or MIT).
// Smooth minimum/maximum and tetrahedral SDF gradient after Inigo Quilez (MIT).
// Wind spring & inverse rest-pose mapping adapted from common/wind.glsl.
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// =============================================================================
// 16 · sedge_tussock — Carex sedge tussock with bending V-keeled blades,
//                      trigonous culms, contact-responsive ground cover, and
//                      critically damped spring recovery in rest-pose wind
// =============================================================================
// Standard standalone uniforms:
//   uResolution : viewport dimensions in pixels
//   uTime       : elapsed seconds (3.0 s deterministic probe & recovery cycle;
//                 Hero sampled at 1.2 s, Anim recovery sampled at 2.2 s)
//   uOpen       : 0.0 = Hero botanical render, 1.0 = split diagnostic view
//                 (left: contact displacement & weight; right: rest-pose normals)
//   uLightMode  : 0 = Hero, 1 = Neutral Grayscale, 2 = Grazing, 3 = Backlit
//   uCamMode    : 0 = Hero 3/4 framing, 1 = ~2.5x Macro tussock close-up
// =============================================================================

uniform vec2  uResolution;
uniform float uTime;
uniform float uOpen;
uniform int   uLightMode;
uniform int   uCamMode;

out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// -----------------------------------------------------------------------------
// Hash, Noise & SDF Primitives
// -----------------------------------------------------------------------------
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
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

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * noise2(p);
        p = rot * p * 2.04 + vec2(13.7, 29.3);
        a *= 0.5;
    }
    return v;
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

vec3 acesToneMap(vec3 x) {
    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

// -----------------------------------------------------------------------------
// Inlined Rest-Pose Wind Model (adapted from common/wind.glsl)
// -----------------------------------------------------------------------------
float windSpringHarmonic(float phase, float n) {
    float ratio = n / 3.35;
    float realPart = 1.0 - ratio * ratio;
    float loss = 2.0 * 0.24 * ratio;
    return (realPart * cos(n * phase) + loss * sin(n * phase))
         / (realPart * realPart + loss * loss);
}

vec3 windResponse(float seconds, float period, float intensity, float flutterPhase) {
    float strength = clamp(intensity, 0.0, 1.0);
    if (strength == 0.0 || period <= 0.0) return vec3(0.0);
    float phase = TAU * (mod(seconds, period) / period);
    float gust = 0.5 - 0.5 * cos(phase);
    gust *= gust;
    gust *= gust;
    float bend = (35.0 - 56.0 * windSpringHarmonic(phase, 1.0)
                + 28.0 * windSpringHarmonic(phase, 2.0)
                - 8.0 * windSpringHarmonic(phase, 3.0)
                + windSpringHarmonic(phase, 4.0)) / 128.0;
    float load = strength * gust;
    float flutter = smoothstep(0.18, 0.76, load);
    return vec3(
        strength * bend,
        0.16 * load + 0.43 * flutter * sin(8.0 * phase + flutterPhase - 0.55),
        flutter * sin(8.0 * phase + flutterPhase - 1.18)
    );
}

float windTrait(highp uint id, highp uint stream) {
    highp uint x = id * 747796405u + stream * 2891336453u + 1u;
    x ^= x >> 16u;
    x *= 2246822519u;
    x ^= x >> 13u;
    x *= 3266489917u;
    x ^= x >> 16u;
    return float(x >> 8u) / 16777216.0;
}

vec3 windInstanceSample(float seconds, float period, float intensity,
                        vec3 restAnchorWorld, vec3 waveVector, highp uint persistentID) {
    if (period <= 0.0 || intensity <= 0.0) return vec3(0.0);
    float cycles = mod(seconds, 3.0 * period) / period - dot(restAnchorWorld, waveVector);
    float envelope = 0.84 + 0.16 * cos(2.09439510239 * cycles);
    float lag = 0.035 * (windTrait(persistentID, 0u) - 0.5);
    float flutterPhase = TAU * windTrait(persistentID, 1u);
    vec3 response = windResponse((cycles - lag) * period, period,
                                 clamp(intensity, 0.0, 1.0) * envelope, flutterPhase);
    response.x *= mix(0.82, 1.18, windTrait(persistentID, 2u));
    response.yz *= mix(0.75, 1.25, windTrait(persistentID, 3u));
    return response;
}

mat3 windFrame(vec3 axis, vec3 direction) {
    float axisLength = length(axis);
    vec3 z = axisLength > 0.0 ? axis / axisLength : vec3(0.0, 0.0, 1.0);
    vec3 y = direction - z * dot(direction, z);
    if (dot(y, y) <= 1e-10 * dot(direction, direction)) {
        vec3 ref = abs(z.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
        y = ref - z * dot(ref, z);
    }
    y = normalize(y);
    return mat3(cross(y, z), y, z);
}

float windTransverseLoad(mat3 frame, vec3 direction) {
    float speed = length(direction);
    if (speed == 0.0) return 0.0;
    return min(1.0, length(cross(frame[2], direction / speed)));
}

vec2 windSection(float station, float span, vec2 pose) {
    return span > 0.0 ? pose * smoothstep(0.0, span, station) : vec2(0.0);
}

vec2 windRotate(vec2 p, float angle) {
    float c = cos(angle), s = sin(angle);
    return mat2(c, s, -s, c) * p;
}

vec3 windRestPoint(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose) {
    if (span <= 0.0 || all(equal(pose, vec2(0.0)))) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.0) return point;
    vec2 section = windSection(p.z, span, pose);
    p.xy = windRotate(p.xy - vec2(0.0, section.x), -section.y);
    return anchor + frame * p;
}

// -----------------------------------------------------------------------------
// Scripted Probe Trajectory & Critically Damped Spring Contact Field
// -----------------------------------------------------------------------------
const float CYCLE_LEN    = 3.0;
const float PROBE_RAD    = 0.122;
const float SPRING_OMEGA = 2.15; // critically damped recovery rate (rad/s)

const vec2 PASS1_A = vec2(-0.84,  0.10);
const vec2 PASS1_B = vec2( 0.88, -0.08);
const vec2 PASS2_A = vec2( 0.88, -0.08);
const vec2 PASS2_B = vec2(-0.84,  0.10);

float cycTime() {
    if (uTime <= 0.0) return 0.0;
    return mod(uTime, CYCLE_LEN);
}

float invSmoothstep(float u) {
    u = clamp(u, 0.0, 1.0);
    return 0.5 - sin(asin(clamp(1.0 - 2.0 * u, -1.0, 1.0)) / 3.0);
}

vec3 getProbeCenter(float t) {
    vec2 xz;
    if (t < 0.05) {
        xz = PASS1_A;
    } else if (t < 0.85) {
        float s = (t - 0.05) / 0.80;
        xz = mix(PASS1_A, PASS1_B, s * s * (3.0 - 2.0 * s));
    } else if (t < 0.88) {
        xz = PASS1_B;
    } else if (t < 1.68) {
        float s = (t - 0.88) / 0.80;
        xz = mix(PASS2_A, PASS2_B, s * s * (3.0 - 2.0 * s));
    } else {
        xz = PASS2_B;
    }
    float r2 = dot(xz, xz);
    float y = 0.156 + 0.052 * exp(-r2 * 5.0);
    return vec3(xz.x, y, xz.y);
}

vec3 evalPassContact(vec2 q, vec2 A, vec2 B, float t0, float t1, float tNow, float rEff) {
    if (tNow <= t0) return vec3(0.0);
    vec2 ab = B - A;
    float ab2 = dot(ab, ab);
    float uClosest = clamp(dot(q - A, ab) / ab2, 0.0, 1.0);
    float sClosest = invSmoothstep(uClosest);
    float tClosest = mix(t0, t1, sClosest);

    float tEff = min(tNow, tClosest);
    float sEff = clamp((tEff - t0) / (t1 - t0), 0.0, 1.0);
    float uEff = sEff * sEff * (3.0 - 2.0 * sEff);
    vec2 pEff = mix(A, B, uEff);

    vec2 velDir = normalize(ab);
    vec2 delta = q - pEff;
    float dist = length(delta);
    float wPeak = smoothstep(rEff, 0.03, dist);
    if (wPeak <= 1e-4) return vec3(0.0);

    vec2 perp = delta - velDir * dot(delta, velDir);
    float perpLen = length(perp);
    vec2 sideFallback = vec2(-velDir.y, velDir.x);
    vec2 perpDir = (perpLen > 1e-4) ? (perp / perpLen) : sideFallback;
    float sideFade = smoothstep(0.0, 0.06, perpLen);
    vec2 pushDir = normalize(perpDir * (1.15 * sideFade) + velDir * 0.55);

    float dt = max(0.0, tNow - tEff);
    float x = SPRING_OMEGA * dt;
    float spring = (1.0 + x) * exp(-x);
    spring *= smoothstep(CYCLE_LEN, CYCLE_LEN - 0.35, tNow);

    float w = wPeak * spring;
    return vec3(pushDir * w, w);
}

// Combined contact displacement field shared across 3D stems AND surrounding ground cover
vec3 evalContactField(vec2 q, float tNow, float rEff) {
    // Fast AABB cull around the dual-pass probe corridor
    if (tNow <= 0.05 || abs(q.x) > 0.90 + rEff || abs(q.y) > 0.12 + rEff) return vec3(0.0);
    vec3 c1 = evalPassContact(q, PASS1_A, PASS1_B, 0.05, 0.85, tNow, rEff);
    vec3 c2 = evalPassContact(q, PASS2_A, PASS2_B, 0.88, 1.68, tNow, rEff);
    float pass2Override = smoothstep(0.04, 0.45, c2.z);
    vec2 disp = c1.xy * (1.0 - 0.82 * pass2Override) + c2.xy;
    float dLen = length(disp);
    if (dLen > 1.0) disp /= dLen;
    float w = clamp(max(c1.z, c2.z) + 0.15 * min(c1.z, c2.z) * (1.0 - pass2Override), 0.0, 1.0);
    return vec3(disp, w);
}

// -----------------------------------------------------------------------------
// Ground Terrain, Hummock Mound & Fibrous Contact-Responsive Ground Cover
// -----------------------------------------------------------------------------
float groundBaseHeight(vec2 xz) {
    float r2 = dot(xz, xz);
    float micro = fbm2(xz * 1.9 + vec2(4.2, -1.9)) - 0.5;
    float hummock = 0.118 * exp(-r2 * 13.0)
                  + 0.024 * exp(-dot(xz - vec2(0.11, 0.06), xz - vec2(0.11, 0.06)) * 20.0)
                  + 0.020 * exp(-dot(xz + vec2(0.10, -0.06), xz + vec2(0.10, -0.06)) * 22.0);
    return -0.015 + 0.020 * micro + hummock;
}

// Organic multi-scale meadow moss & contact-combed turf cover (zero grid rectangles)
float groundCoverFibers(vec2 xz, vec2 disp, float weight, out float macroH, out float litterMask) {
    float warp = fbm2(xz * 2.8) * 0.28;
    vec2 qw = xz + vec2(warp, -warp * 0.68) - disp * 0.03;
    float patchMound = fbm2(qw * 4.4 + vec2(2.1, 7.3));
    float mossTufts  = noise2(qw * 15.0 + vec2(patchMound * 1.15));
    float fineMat    = noise2(qw * 34.0);
    macroH = clamp(0.56 * patchMound + 0.44 * mossTufts, 0.0, 1.0);

    // Velvety organic sward + subtle directional combing along the probe wake
    float sward = clamp(0.42 * patchMound + 0.36 * mossTufts + 0.22 * fineMat, 0.0, 1.0);
    float combed = fbm2(vec2(qw.x * 5.0 - disp.x * 0.25, qw.y * 16.0 - disp.y * 0.25));
    float fibers = mix(sward, combed, weight * 0.58);

    litterMask = smoothstep(0.64, 0.90, noise2(xz * 19.0 + vec2(7.1, -3.4)));
    return fibers;
}

float groundCoverRelief(vec2 xz, float tNow, out vec3 contactOut, out float fiberOut, out float litterOut) {
    float r = length(xz);
    contactOut = evalContactField(xz, tNow, 0.34);
    float coverMask = smoothstep(0.15, 0.40, r) * smoothstep(5.8, 2.4, r);
    float macroH;
    fiberOut = groundCoverFibers(xz, contactOut.xy, contactOut.z, macroH, litterOut) * coverMask;
    float compress = 1.0 - 0.52 * contactOut.z;
    return 0.024 * coverMask * (0.42 + 0.58 * macroH) * compress;
}

float sdGround(vec3 p, float tNow) {
    float hBase = groundBaseHeight(p.xz);
    float dApprox = p.y - hBase - 0.035;
    if (dApprox > 0.08) return dApprox * 0.88;

    vec3 gc;
    float fo, lo;
    float sward = groundCoverRelief(p.xz, tNow, gc, fo, lo);
    float r = length(p.xz);
    float moundMask = smoothstep(0.42, 0.10, r);
    float peat = (noise2(p.xz * 22.0) - 0.5) * 0.013 * moundMask;
    return (p.y - (hBase + sward + peat)) * 0.78;
}

// -----------------------------------------------------------------------------
// Sedge Tussock Geometry (28 Arching V-Keeled Blades & 2 Trigonous Culms)
// -----------------------------------------------------------------------------
struct SedgeEval {
    float dist;
    float matId;     // 0 = ground/hummock, 1 = sedge blade/culm, 2 = probe, 3 = spikelet
    float sAlong;
    float veinMask;
    float sideSign;
    float dryMix;
    vec3  restPos;
    vec3  restNormal;
    vec3  contact;
};

vec3 sedgeCurveLocal(float s, float height, float spread, float droop, float latAmp, float seed) {
    float rad = spread * (0.28 * s + 0.72 * s * s);
    float up  = height * (1.36 * s - droop * s * s * s);
    float lat = latAmp * sin(s * 2.5 + seed * TAU) * s;
    return vec3(lat, up, rad);
}

vec3 sedgeCurveDerivLocal(float s, float height, float spread, float droop, float latAmp, float seed) {
    float dr = spread * (0.28 + 1.44 * s);
    float du = height * (1.36 - 3.0 * droop * s * s);
    float dl = latAmp * (sin(s * 2.5 + seed * TAU) + 2.5 * s * cos(s * 2.5 + seed * TAU));
    return vec3(dl, du, dr);
}

float evalBladeRestSDF(vec3 rp, vec3 anchor, float az, float height, float spread, float droop,
                       float latAmp, float widthScale, float seed, bool isCulm,
                       out float sOut, out float veinOut, out float sideOut, out float spikeOut) {
    float ca = cos(az), sa = sin(az);
    vec3 rel = rp - anchor;
    vec3 lp = vec3(ca * rel.x - sa * rel.z, rel.y, sa * rel.x + ca * rel.z);

    // 4-sample coarse bracket + 3 Newton iterations for crease-free curve projection
    float s = 0.0;
    float bestD2 = 1e9;
    for (int i = 0; i < 4; i++) {
        float si = 0.12 + 0.26 * float(i);
        vec3 d = lp - sedgeCurveLocal(si, height, spread, droop, latAmp, seed);
        float d2 = dot(d, d);
        if (d2 < bestD2) {
            bestD2 = d2;
            s = si;
        }
    }
    for (int i = 0; i < 3; i++) {
        vec3 c = sedgeCurveLocal(s, height, spread, droop, latAmp, seed);
        vec3 t = sedgeCurveDerivLocal(s, height, spread, droop, latAmp, seed);
        float den = max(dot(t, t), 1e-4);
        s = clamp(s + dot(lp - c, t) / den, 0.0, 1.0);
    }

    vec3 c = sedgeCurveLocal(s, height, spread, droop, latAmp, seed);
    vec3 T = normalize(sedgeCurveDerivLocal(s, height, spread, droop, latAmp, seed));
    vec3 refX = vec3(1.0, 0.0, 0.0);
    vec3 N = normalize(cross(T, refX));
    vec3 B = normalize(cross(N, T));

    float twist = (seed - 0.5) * 0.65 * s + 0.16 * sin(s * PI);
    float ct = cos(twist), st = sin(twist);
    vec3 Bw = B * ct + N * st;
    vec3 Nw = -B * st + N * ct;

    vec3 dVec = lp - c;
    float u = dot(dVec, Bw);
    float v = dot(dVec, Nw);
    float wAlong = dot(dVec, T);

    sOut = s;
    spikeOut = 0.0;

    if (isCulm) {
        float rCulm = mix(0.013, 0.0030, s * s) * widthScale;
        float tri = max(abs(u) * 0.866025 + v * 0.5, -v) - rCulm;
        float dAxial = max(0.0, abs(wAlong) - mix(0.012, 0.0025, smoothstep(0.90, 1.0, s)));
        float dCulm = (length(vec2(max(tri, 0.0), dAxial)) + min(max(tri, dAxial), 0.0)) * 0.72;

        if (s > 0.70) {
            float dSpikes = 1e5;
            for (int k = 0; k < 3; k++) {
                float sk = 0.78 + 0.09 * float(k);
                vec3 ck = sedgeCurveLocal(sk, height, spread, droop, latAmp, seed);
                float sideK = (k == 1) ? -1.0 : 1.0;
                vec3 spCenter = ck + vec3(sideK * 0.008 * float(2 - k), 0.011, 0.006);
                vec3 spRel = lp - spCenter;
                float tilt = sideK * 0.24;
                float cti = cos(tilt), sti = sin(tilt);
                vec3 qk = vec3(cti * spRel.x - sti * spRel.y, sti * spRel.x + cti * spRel.y, spRel.z);
                float rSp = (k == 2) ? 0.010 : 0.0125;
                float dK = length(qk * vec3(1.0, 0.34, 1.0)) - rSp;
                dK += 0.0007 * sin(qk.y * 220.0 + float(k));
                dSpikes = min(dSpikes, dK * 0.66);
            }
            if (dSpikes < dCulm) {
                spikeOut = 1.0;
                dCulm = smin(dCulm, dSpikes, 0.003);
            }
        }
        veinOut = 0.4 + 0.4 * sin(s * 60.0);
        sideOut = (v >= 0.0) ? 1.0 : -1.0;
        return dCulm;
    }

    float sheathCup = smoothstep(0.16, 0.0, s);
    float halfW = 0.027 * widthScale * mix(0.45, 1.0, smoothstep(0.0, 0.14, s))
                * pow(max(1.0 - max(s - 0.10, 0.0) / 0.90, 0.0), 0.65);
    halfW = max(halfW, 0.0006);
    float qx = clamp(abs(u) / halfW, 0.0, 1.0);

    float foldDepth = min(mix(0.014, 0.0025, s), 0.60 * halfW);
    float vFold = foldDepth * (sqrt(qx * qx + 0.022) - 0.15)
                - 0.22 * foldDepth * smoothstep(0.35, 0.75, qx)
                + sheathCup * 0.012 * qx * qx;

    float midM = exp(-(u * u) / max(0.000016 * widthScale, 1e-6));
    float parPhase = qx * 10.0 * PI;
    float parRib = pow(0.5 + 0.5 * cos(parPhase), 2.0) * smoothstep(0.08, 0.20, qx) * smoothstep(0.96, 0.78, qx);
    veinOut = clamp(max(midM, parRib * 0.65), 0.0, 1.0);

    float halfT = mix(0.0046, 0.0018, s) + midM * 0.0016 + parRib * 0.0005 + sheathCup * 0.0022;
    float dv = v - vFold;
    float dPlanU = abs(u) - halfW;
    float tipSlack = mix(0.012, 0.0018, smoothstep(0.88, 1.0, s));
    float dEnd = abs(wAlong) - tipSlack;
    float dPlan = (dPlanU > 0.0 && dEnd > 0.0) ? length(vec2(dPlanU, dEnd)) : max(dPlanU, dEnd);
    float dSlab = abs(dv) - halfT;
    vec2 box2 = vec2(dPlan, dSlab);
    float bevel = mix(0.0010, 0.0003, smoothstep(0.82, 1.0, s));
    float dBlade = (min(max(box2.x, box2.y), 0.0) + length(max(box2, 0.0)) - bevel) * 0.65;

    sideOut = (dv >= 0.0) ? 1.0 : -1.0;
    return dBlade;
}

float evalSingleStem(vec3 p, int tier, int sectorIdx, int nSectors, float tNow,
                     vec3 probeC, bool computeRestNormal, out SedgeEval res, inout float minBound) {
    float fIdx = float(sectorIdx);
    float fTier = float(tier);
    float seed = hash12(vec2(fIdx + 1.0, fTier * 17.0 + 3.0));
    float seed2 = hash12(vec2(fIdx + 19.0, fTier * 29.0 + 7.0));

    float az = (fIdx + 0.5 + (seed - 0.5) * 0.42) * (TAU / float(nSectors)) + fTier * 0.37;
    float ca = cos(az), sa = sin(az);

    float rRoot, height, spread, droop, widthScale;
    bool isCulm = false;
    if (tier == 0) {
        rRoot = mix(0.035, 0.11, seed2);
        isCulm = (sectorIdx == 0 || sectorIdx == 4);
        height = isCulm ? mix(0.64, 0.74, seed) : mix(0.54, 0.66, seed);
        spread = isCulm ? mix(0.16, 0.24, seed2) : mix(0.32, 0.46, seed2);
        droop  = isCulm ? 0.24 : 0.52;
        widthScale = isCulm ? 1.02 : 0.96;
    } else if (tier == 1) {
        rRoot = mix(0.11, 0.20, seed2);
        height = mix(0.48, 0.62, seed);
        spread = mix(0.48, 0.68, seed2);
        droop  = mix(0.58, 0.74, seed);
        widthScale = mix(0.96, 1.18, seed2);
    } else {
        rRoot = mix(0.18, 0.27, seed2);
        height = mix(0.40, 0.52, seed);
        spread = mix(0.56, 0.80, seed2);
        droop  = mix(0.62, 0.76, seed);
        widthScale = mix(0.92, 1.15, seed);
    }

    float latAmp = (seed2 - 0.5) * 0.14;
    vec3 dirRad = vec3(-sa, 0.0, ca);
    vec3 anchorXZ = dirRad * rRoot;
    float anchorY = groundBaseHeight(anchorXZ.xz) - 0.018;
    vec3 anchor = vec3(anchorXZ.x, anchorY, anchorXZ.z);

    vec3 tipRest = anchor + dirRad * spread + vec3(0.0, height * (1.36 - droop), 0.0);
    float chordLen = length(tipRest - anchor);
    // Upright-biased flexural axis keeps horizontal contact bends horizontal above the ground cover
    vec3 flexAxis = dirRad * (spread * 0.36) + vec3(0.0, max(height * 0.95, 0.35), 0.0);
    float span = max(length(flexAxis), 0.1);

    // Tight conservative bounding sphere around stem chord + max bend allowance
    vec3 approxMid = 0.5 * (anchor + tipRest) + vec3(0.0, 0.12 * height, 0.0);
    float approxRad = 0.52 * chordLen + 0.18 * height + 0.36;
    float dSphere = length(p - approxMid) - approxRad;
    if (dSphere > 0.065) {
        minBound = min(minBound, dSphere);
        res.dist = dSphere;
        return dSphere;
    }

    // Rest-pose wind sample (common/wind.glsl)
    highp uint stemID = uint(tier * 32 + sectorIdx + 1);
    vec3 gust = windInstanceSample(uTime, 5.0, 0.48, anchor, vec3(0.22, 0.0, 0.07), stemID);
    vec2 windDirXZ = normalize(vec2(0.88, 0.47));
    vec3 windDisp = vec3(windDirXZ.x, 0.0, windDirXZ.y) * (0.12 * height * gust.x);

    // Sample critically damped contact field at 3 stations along the blade (0.18, 0.45, 0.72)
    vec2 sXZ1 = anchor.xz + dirRad.xz * (spread * 0.18);
    vec2 sXZ2 = anchor.xz + dirRad.xz * (spread * 0.45);
    vec2 sXZ3 = anchor.xz + dirRad.xz * (spread * 0.72);
    vec3 cA = evalContactField(sXZ1, tNow, 0.46);
    vec3 cB = evalContactField(sXZ2, tNow, 0.46);
    vec3 cC = evalContactField(sXZ3, tNow, 0.46);
    vec3 contact = (cA.z >= cB.z && cA.z >= cC.z) ? mix(cA, cB, 0.20)
                 : (cB.z >= cC.z) ? mix(cB, max(cA, cC), 0.20) : mix(cC, cB, 0.20);

    // Deterministic per-stem lateral parting bias so centerline stems part left/right around probe
    float stemSide = (seed > 0.5) ? 1.0 : -1.0;
    vec2 pathOrtho = normalize(vec2(-0.18, -1.92)); // perpendicular to PASS1/PASS2 line
    float centerProximity = smoothstep(0.26, 0.02, abs(dot(sXZ2, pathOrtho)));
    vec2 partingBias = pathOrtho * (stemSide * 0.48 * centerProximity * contact.z);
    vec3 contactDisp = vec3(contact.x + partingBias.x, 0.0, contact.y + partingBias.y)
                     * mix(0.76, 1.04, float(tier) * 0.5);

    vec3 totalDisp = windDisp * (1.0 - 0.45 * contact.z) + contactDisp;
    float dispMag = length(totalDisp);
    vec3 bendDir = (dispMag > 1e-4) ? (totalDisp / dispMag) : vec3(1.0, 0.0, 0.0);
    mat3 wFrame = windFrame(flexAxis, bendDir);
    float load = windTransverseLoad(wFrame, bendDir);
    vec2 wPose = vec2(dispMag * load, 0.45 * gust.y * (1.0 - 0.4 * contact.z));

    vec3 rp = windRestPoint(p, anchor, wFrame, span, wPose);
    float station = clamp(dot(rp - anchor, wFrame[2]), 0.0, span);
    float groundLiftFade = smoothstep(0.04, 0.24, p.y - groundBaseHeight(p.xz));
    rp.y += 0.12 * contact.z * smoothstep(0.0, span, station) * groundLiftFade;

    float sAlong, veinMask, sideSign, spikeOut;
    float d = evalBladeRestSDF(rp, anchor, az, height, spread, droop, latAmp, widthScale, seed,
                               isCulm, sAlong, veinMask, sideSign, spikeOut);

    res.dist = d;
    res.matId = (spikeOut > 0.5) ? 3.0 : 1.0;
    res.sAlong = sAlong;
    res.veinMask = veinMask;
    res.sideSign = sideSign;
    res.dryMix = (tier == 2) ? smoothstep(0.28, 0.92, seed2 * 0.60 + sAlong * 0.55)
                             : smoothstep(0.68, 1.0, sAlong) * seed * 0.42;
    res.restPos = rp;
    res.contact = contact;

    if (computeRestNormal) {
        const float e = 0.0010;
        const vec2 k = vec2(1.0, -1.0);
        float ts, tv, tsi, tsp;
        float d0 = evalBladeRestSDF(rp + k.xyy * e, anchor, az, height, spread, droop, latAmp, widthScale, seed, isCulm, ts, tv, tsi, tsp);
        float d1 = evalBladeRestSDF(rp + k.yyx * e, anchor, az, height, spread, droop, latAmp, widthScale, seed, isCulm, ts, tv, tsi, tsp);
        float d2 = evalBladeRestSDF(rp + k.yxy * e, anchor, az, height, spread, droop, latAmp, widthScale, seed, isCulm, ts, tv, tsi, tsp);
        float d3 = evalBladeRestSDF(rp + k.xxx * e, anchor, az, height, spread, droop, latAmp, widthScale, seed, isCulm, ts, tv, tsi, tsp);
        res.restNormal = normalize(k.xyy * d0 + k.yyx * d1 + k.yxy * d2 + k.xxx * d3);
    } else {
        res.restNormal = vec3(0.0, 1.0, 0.0);
    }

    return d;
}

SedgeEval evalTussock(vec3 p, float tNow, bool computeRestNormal) {
    SedgeEval best;
    best.dist = 1e5;
    best.matId = 1.0;
    best.sAlong = 0.0;
    best.veinMask = 0.0;
    best.sideSign = 1.0;
    best.dryMix = 0.0;
    best.restPos = p;
    best.restNormal = vec3(0.0, 1.0, 0.0);
    best.contact = vec3(0.0);

    float rXZ = length(p.xz);
    float dBox = max(rXZ - 1.45, max(-0.08 - p.y, p.y - 1.02));
    if (dBox > 0.08) {
        best.dist = dBox;
        return best;
    }

    vec3 probeC = getProbeCenter(tNow);
    float pAng = atan(-p.x, p.z);
    if (pAng < 0.0) pAng += TAU;
    float minBound = 1e5;

    // Tier 0: 7 inner upright blades & 2 trigonous flowering culms (check +/-2 -> 5 covering 257 deg)
    {
        const int N0 = 7;
        int baseIdx = int(floor(pAng * (float(N0) / TAU)));
        for (int j = -2; j <= 2; j++) {
            int idx = (baseIdx + j + N0) % N0;
            SedgeEval cur;
            float d = evalSingleStem(p, 0, idx, N0, tNow, probeC, computeRestNormal, cur, minBound);
            if (d < best.dist) best = cur;
        }
    }

    // Tier 1: 10 mid-canopy arching blades (subtract tier offset 0.37 rad before sector index!)
    {
        const int N1 = 10;
        float a1 = mod(pAng - 0.37 + TAU, TAU);
        int baseIdx = int(floor(a1 * (float(N1) / TAU)));
        for (int j = -2; j <= 2; j++) {
            int idx = (baseIdx + j + N1) % N1;
            SedgeEval cur;
            float d = evalSingleStem(p, 1, idx, N1, tNow, probeC, computeRestNormal, cur, minBound);
            if (d < best.dist) best = cur;
        }
    }

    // Tier 2: 11 outer drooping skirt blades (subtract tier offset 0.74 rad before sector index!)
    {
        const int N2 = 11;
        float a2 = mod(pAng - 0.74 + TAU, TAU);
        int baseIdx = int(floor(a2 * (float(N2) / TAU)));
        for (int j = -2; j <= 2; j++) {
            int idx = (baseIdx + j + N2) % N2;
            SedgeEval cur;
            float d = evalSingleStem(p, 2, idx, N2, tNow, probeC, computeRestNormal, cur, minBound);
            if (d < best.dist) best = cur;
        }
    }

    best.dist = min(best.dist, minBound);
    return best;
}

float sdProbe(vec3 p, float tNow) {
    vec3 c = getProbeCenter(tNow);
    return length((p - c) * vec3(1.0, 1.12, 1.0)) - PROBE_RAD;
}

float mapHeroOnly(vec3 p, float tNow) {
    return min(evalTussock(p, tNow, false).dist, sdProbe(p, tNow));
}

float mapScene(vec3 p, float tNow, out float dGround, out float dTussock, out float dProbe) {
    dGround = sdGround(p, tNow);
    dTussock = evalTussock(p, tNow, false).dist;
    dProbe = sdProbe(p, tNow);
    return min(dGround, min(dTussock, dProbe));
}

float mapDist(vec3 p, float tNow) {
    float dg, dt, dp;
    return mapScene(p, tNow, dg, dt, dp);
}

// Unit-sign tetrahedral SDF normals (prompt.md H.2)
vec3 calcNormal(vec3 p, float tNow, float eps) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapDist(p + k.xyy * eps, tNow) +
        k.yyx * mapDist(p + k.yyx * eps, tNow) +
        k.yxy * mapDist(p + k.yxy * eps, tNow) +
        k.xxx * mapDist(p + k.xxx * eps, tNow)
    );
}

vec3 calcGroundNormal(vec3 p, float tNow, out vec3 restGroundNormal) {
    float e = 0.008;
    float hC = groundBaseHeight(p.xz);
    float hX = groundBaseHeight(p.xz + vec2(e, 0.0));
    float hZ = groundBaseHeight(p.xz + vec2(0.0, e));

    float coverMask = smoothstep(0.15, 0.40, length(p.xz)) * smoothstep(5.8, 2.4, length(p.xz));
    float mR0, mRX, mRZ, l0, lX, lZ;
    float fR0 = groundCoverFibers(p.xz, vec2(0.0), 0.0, mR0, l0);
    float fRX = groundCoverFibers(p.xz + vec2(e, 0.0), vec2(0.0), 0.0, mRX, lX);
    float fRZ = groundCoverFibers(p.xz + vec2(0.0, e), vec2(0.0), 0.0, mRZ, lZ);
    float rC = 0.026 * coverMask * (0.42 + 0.58 * mix(mR0, fR0, 0.42));
    float rX = 0.026 * coverMask * (0.42 + 0.58 * mix(mRX, fRX, 0.42));
    float rZ = 0.026 * coverMask * (0.42 + 0.58 * mix(mRZ, fRZ, 0.42));
    restGroundNormal = normalize(vec3((hC + rC) - (hX + rX), e, (hC + rC) - (hZ + rZ)));

    vec3 gc;
    float fC, fX, fZ, lo;
    float sC = groundCoverRelief(p.xz, tNow, gc, fC, lo);
    vec3 dummy;
    float sX = groundCoverRelief(p.xz + vec2(e, 0.0), tNow, dummy, fX, lo);
    float sZ = groundCoverRelief(p.xz + vec2(0.0, e), tNow, dummy, fZ, lo);

    float microBumpC = 0.0022 * (fC - 0.5);
    float microBumpX = 0.0022 * (fX - 0.5);
    float microBumpZ = 0.0022 * (fZ - 0.5);

    vec3 n = normalize(vec3((hC + sC + microBumpC) - (hX + sX + microBumpX), e,
                            (hC + sC + microBumpC) - (hZ + sZ + microBumpZ)));
    float tiltAmt = gc.z * 0.58 * smoothstep(0.16, 0.40, length(p.xz));
    return normalize(mix(n, normalize(vec3(gc.x, 0.62, gc.y)), tiltAmt));
}

// Soft shadow without ph zebra banding (prompt.md H.4)
float softShadow(vec3 p, vec3 N, vec3 L, float tNow, float kSoft, float maxT) {
    float res = 1.0;
    vec3 ro = p + N * 0.012;
    float t = 0.016;
    for (int i = 0; i < 32; i++) {
        vec3 sp = ro + L * t;
        if ((sp.y > 0.92 && L.y > 0.0) || length(sp.xz) > 1.32) break;
        float h = mapHeroOnly(sp, tNow);
        if (h < 0.0006) return 0.0;
        res = min(res, kSoft * h / t);
        t += max(h * 0.60, 0.008);
        if (t > maxT) break;
    }
    return clamp(res, 0.0, 1.0);
}

float calcAO(vec3 p, vec3 N, float tNow) {
    float occ = 0.0;
    float w = 1.0;
    for (int i = 1; i <= 3; i++) {
        float hr = 0.018 * float(i);
        float d = mapDist(p + N * hr, tNow);
        occ += (hr - d) * w;
        w *= 0.52;
    }
    return clamp(1.0 - 2.8 * occ, 0.14, 1.0);
}

// -----------------------------------------------------------------------------
// Lighting Rig & Studio Meadow Environment
// -----------------------------------------------------------------------------
void getLighting(int lightMode, out vec3 keyDir, out vec3 keyCol,
                 out vec3 fillDir, out vec3 fillCol, out vec3 backDir, out vec3 backCol) {
    if (lightMode == 1) {
        keyDir  = normalize(vec3(-0.52, 0.72, 0.46));
        keyCol  = vec3(2.45);
        fillDir = normalize(vec3(0.65, 0.50, 0.55));
        fillCol = vec3(0.58);
        backDir = normalize(vec3(0.25, 0.42, -0.87));
        backCol = vec3(1.10);
    } else if (lightMode == 2) {
        keyDir  = normalize(vec3(-0.88, 0.21, 0.42));
        keyCol  = vec3(3.10, 2.58, 1.88);
        fillDir = normalize(vec3(0.55, 0.72, 0.42));
        fillCol = vec3(0.36, 0.44, 0.56);
        backDir = normalize(vec3(0.60, 0.28, -0.75));
        backCol = vec3(0.95, 0.88, 0.68);
    } else if (lightMode == 3) {
        keyDir  = normalize(vec3(-0.22, 0.36, -0.90));
        keyCol  = vec3(2.95, 2.68, 1.95);
        fillDir = normalize(vec3(0.50, 0.72, 0.48));
        fillCol = vec3(0.46, 0.54, 0.60);
        backDir = normalize(vec3(0.35, 0.28, -0.89));
        backCol = vec3(1.90, 1.75, 1.15);
    } else {
        keyDir  = normalize(vec3(-0.54, 0.68, 0.49));
        keyCol  = vec3(2.65, 2.48, 2.15);
        fillDir = normalize(vec3(0.68, 0.54, 0.48));
        fillCol = vec3(0.46, 0.55, 0.64);
        backDir = normalize(vec3(0.30, 0.36, -0.88));
        backCol = vec3(1.45, 1.38, 1.02);
    }
}

vec3 sampleEnv(vec3 dir, int lightMode) {
    float h = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
    if (lightMode == 1) {
        return mix(vec3(0.085), vec3(0.28), smoothstep(0.35, 0.90, h));
    }
    vec3 horizon = (lightMode == 3) ? vec3(0.17, 0.20, 0.15) : vec3(0.14, 0.17, 0.14);
    vec3 zenith  = (lightMode == 2) ? vec3(0.09, 0.12, 0.17) : vec3(0.11, 0.16, 0.20);
    vec3 nadir   = vec3(0.045, 0.052, 0.040);
    vec3 sky = mix(nadir, horizon, smoothstep(0.20, 0.52, h));
    return mix(sky, zenith, smoothstep(0.52, 0.95, h));
}

// -----------------------------------------------------------------------------
// Diagnostic Visualization (uOpen > 0.5)
// -----------------------------------------------------------------------------
vec3 shadeDiagnostic(vec3 p, vec3 N_world, vec3 N_rest, vec3 contact, float matId, vec2 uv) {
    vec3 col;
    float distFade = (matId < 0.5) ? smoothstep(3.2, 8.8, length(p.xz)) : 0.0;
    if (uv.x < 0.0) {
        vec2 disp = contact.xy;
        float w = clamp(contact.z, 0.0, 1.0);
        float ang = atan(disp.y, disp.x);
        vec3 dirHue = 0.5 + 0.5 * cos(ang + vec3(0.0, 2.094, 4.188));
        vec3 baseNeutral = mix(vec3(0.11, 0.14, 0.13), vec3(0.22, 0.26, 0.24), 0.5 + 0.5 * N_world.y);
        float isoline = smoothstep(0.90, 0.99, sin(w * 28.0));
        col = mix(baseNeutral, dirHue * (0.48 + 0.52 * w), smoothstep(0.015, 0.18, w));
        col = mix(col, vec3(0.95, 0.92, 0.78), isoline * 0.45 * smoothstep(0.04, 0.22, w));
        if (matId > 1.5 && matId < 2.5) {
            col = vec3(0.75, 0.78, 0.82) * (0.45 + 0.55 * max(N_world.y, 0.0));
        }
        col = mix(col, vec3(0.11, 0.13, 0.125), distFade);
    } else {
        vec3 nr = normalize(N_rest);
        col = clamp(nr * 0.40 + 0.50, 0.06, 0.94);
        col *= 0.84 + 0.20 * max(dot(nr, normalize(vec3(-0.4, 0.7, 0.5))), 0.0);
        if (matId > 1.5 && matId < 2.5) {
            col = clamp(N_world * 0.38 + 0.50, 0.06, 0.94);
        }
        col = mix(col, vec3(0.20, 0.24, 0.22), distFade);
    }
    col = max(col, vec3(0.06));
    float px = 1.0 / max(uResolution.y, 1.0);
    float line = 1.0 - smoothstep(0.0, 1.8 * px, abs(uv.x));
    col = mix(col, vec3(0.92, 0.93, 0.90), line * 0.85);
    return col;
}

// -----------------------------------------------------------------------------
// PBR + Botanical Subsurface Shading
// -----------------------------------------------------------------------------
vec3 shadeSurface(vec3 p, vec3 V, float tNow, float dg, float dt, float dp, vec2 uv) {
    bool isGround = (dg <= dt + 0.001) && (dg <= dp + 0.001);
    bool isProbe  = (!isGround) && (dp <= dt + 0.0005);

    vec3 keyDir, keyCol, fillDir, fillCol, backDir, backCol;
    getLighting(uLightMode, keyDir, keyCol, fillDir, fillCol, backDir, backCol);

    vec3 N;
    vec3 N_rest;
    vec3 contact = vec3(0.0);
    float matId = 0.0;
    vec3 albedo = vec3(0.15);
    float roughness = 0.55;
    float F0 = 0.035;
    vec3 sssTint = vec3(0.0);
    float sssGain = 0.0;
    float thickHint = 1.0;

    if (isGround) {
        matId = 0.0;
        N = calcGroundNormal(p, tNow, N_rest);

        float fiber, litter;
        groundCoverRelief(p.xz, tNow, contact, fiber, litter);

        float r = length(p.xz);
        float moundMask = smoothstep(0.42, 0.14, r);
        float coverMask = smoothstep(0.15, 0.42, r);
        float micro = fbm2(p.xz * 12.0);
        float cell  = noise2(p.xz * 52.0);

        // Rich fibrous peat/loam crown with golden dried sedge chaff litter
        vec3 peatBase = mix(vec3(0.058, 0.044, 0.028), vec3(0.135, 0.100, 0.062), micro * 0.60 + cell * 0.40);
        vec3 chaffCol = vec3(0.28, 0.21, 0.09);
        vec3 soilCol  = mix(peatBase, chaffCol, litter * 0.48 * (0.4 + 0.6 * moundMask));

        // Fibrous meadow turf sward: deep moss cushion + distinct grassy fiber blades + dry wisps
        vec3 coverMoss  = vec3(0.068, 0.148, 0.038);
        vec3 coverBlade = vec3(0.210, 0.335, 0.072);
        vec3 coverDry   = vec3(0.245, 0.195, 0.078);
        vec3 coverCol = mix(coverMoss, coverBlade, smoothstep(0.25, 0.80, fiber));
        coverCol = mix(coverCol, coverDry, litter * 0.38);

        // Ground cover responds visibly to contact displacement via orientation & brightness shift:
        // Matte-satin directional grass response without wet-plastic specular rim
        float contactShade = mix(1.0, 0.74, contact.z * 0.80);
        vec3 bentAxis = normalize(vec3(contact.x, 0.42, contact.y) + vec3(1e-4, 0.0, 0.0));
        float alignBright = 1.0 + 0.24 * contact.z * max(dot(bentAxis, keyDir), 0.0);
        coverCol *= contactShade * alignBright;

        albedo = mix(soilCol, coverCol, coverMask * (0.52 + 0.48 * (1.0 - moundMask)));

        roughness = mix(0.76, 0.48, coverMask * (0.25 + 0.75 * contact.z));
        F0 = mix(0.025, 0.036, coverMask);
        sssTint = vec3(0.32, 0.55, 0.12);
        sssGain = 0.16 * coverMask;
    } else if (isProbe) {
        matId = 2.0;
        vec3 probeC = getProbeCenter(tNow);
        vec3 q = p - probeC;
        N = normalize(q * vec3(1.0, 1.2544, 1.0));
        N_rest = N;
        contact = vec3(0.0, 0.0, 1.0);
        float grain = 0.5 * fbm2(q.xy * 18.0) + 0.5 * fbm2(q.yz * 18.0 + 3.7);
        albedo = mix(vec3(0.080, 0.088, 0.095), vec3(0.148, 0.156, 0.162), grain);
        roughness = mix(0.20, 0.34, grain);
        F0 = 0.055;
    } else {
        SedgeEval se = evalTussock(p, tNow, uOpen > 0.5);
        matId = se.matId;
        N = calcNormal(p, tNow, 0.00045);
        N_rest = se.restNormal;
        contact = se.contact;

        float fine = noise2(se.restPos.xz * 65.0 + se.sAlong * 22.0);
        if (matId > 2.5) {
            albedo = mix(vec3(0.24, 0.20, 0.085), vec3(0.40, 0.30, 0.115), se.veinMask * 0.65 + fine * 0.35);
            roughness = 0.50;
            F0 = 0.034;
            sssTint = vec3(0.55, 0.45, 0.14);
            sssGain = 0.22;
        } else {
            vec3 sheathCol = vec3(0.26, 0.21, 0.10);
            vec3 topGreen  = mix(vec3(0.082, 0.228, 0.046), vec3(0.182, 0.342, 0.066), se.sAlong);
            vec3 botGreen  = mix(vec3(0.118, 0.265, 0.068), vec3(0.210, 0.358, 0.084), se.sAlong);
            vec3 dryTipCol = vec3(0.36, 0.27, 0.09);

            vec3 bladeCol = mix(botGreen, topGreen, step(0.0, se.sideSign));
            bladeCol = mix(bladeCol, vec3(0.25, 0.39, 0.105), se.veinMask * 0.42);
            bladeCol = mix(bladeCol, dryTipCol, se.dryMix * 0.82);
            bladeCol = mix(sheathCol, bladeCol, smoothstep(0.03, 0.15, se.sAlong));
            albedo = bladeCol * (0.90 + 0.20 * fine);

            roughness = (se.sideSign > 0.0) ? mix(0.26, 0.40, se.veinMask) : mix(0.48, 0.60, se.veinMask);
            roughness = mix(roughness, 0.58, se.dryMix);
            F0 = (se.sideSign > 0.0) ? 0.046 : 0.028;
            sssTint = mix(vec3(0.45, 0.82, 0.14), vec3(0.62, 0.48, 0.12), se.dryMix);
            sssGain = mix(0.68, 0.24, se.dryMix) * smoothstep(0.05, 0.25, se.sAlong);
            thickHint = mix(0.85, 0.22, se.sAlong);
        }
    }

    if (uOpen > 0.5) {
        vec3 diag = shadeDiagnostic(p, N, N_rest, contact, matId, uv);
        if (uLightMode == 1) {
            diag = vec3(dot(diag, vec3(0.2126, 0.7152, 0.0722)));
        }
        return diag;
    }

    if (uLightMode == 1) {
        float luma = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
        albedo = vec3(clamp(luma * 1.15 + 0.02, 0.03, 0.75));
        sssTint = vec3(0.45);
    }

    vec3 Nf = faceforward(N, -V, N);
    float ao = calcAO(p, Nf, tNow);
    float sh = softShadow(p, Nf, keyDir, tNow, 9.5, 2.2);

    vec3 probeC = getProbeCenter(tNow);
    float dProbeXZ = length(p.xz - probeC.xz);
    float probeContactAO = 1.0 - 0.56 * exp(-dProbeXZ * dProbeXZ * 44.0) * smoothstep(0.30, 0.03, p.y);
    float crownContactAO = 1.0 - 0.34 * contact.z * smoothstep(0.20, 0.0, p.y);
    float totalAO = ao * probeContactAO * (isProbe ? 1.0 : crownContactAO);

    float wrap = (matId > 0.5 && matId < 1.5) ? 0.28 : 0.08;
    float ndlKey  = max(0.0, (dot(Nf, keyDir)  + wrap) / (1.0 + wrap));
    float ndlFill = max(0.0, (dot(Nf, fillDir) + wrap) / (1.0 + wrap));
    float ndlBack = max(0.0, (dot(Nf, backDir) + wrap) / (1.0 + wrap));

    vec3 diff = (albedo / PI) * (
        keyCol * ndlKey * sh +
        fillCol * ndlFill * (0.40 + 0.60 * totalAO) +
        backCol * ndlBack * 0.26 * totalAO
    );

    float ndv = max(dot(Nf, V), 1e-4);
    float ndlRaw = max(dot(Nf, keyDir), 0.0);
    vec3 H = normalize(keyDir + V);
    float ndh = max(dot(Nf, H), 0.0);
    float vdh = max(dot(V, H), 0.0);
    float r2 = roughness * roughness;
    float a2 = r2 * r2;
    float denom = ndh * ndh * (a2 - 1.0) + 1.0;
    float D = a2 / (PI * denom * denom + 1e-5);
    float F = F0 + (1.0 - F0) * pow(max(1.0 - vdh, 0.0), 5.0);
    float kG = (roughness + 1.0);
    kG = kG * kG * 0.125;
    float G = (ndv / (ndv * (1.0 - kG) + kG)) * (ndlRaw / (ndlRaw * (1.0 - kG) + kG) + 1e-4);
    vec3 spec = vec3(D * F * G / (4.0 * ndv * ndlRaw + 1e-4)) * ndlRaw * keyCol * sh;

    float backWrap = max(dot(-Nf, backDir), 0.0) * 0.72
                   + 0.30 * pow(max(dot(V, -backDir), 0.0), 3.0);
    float keyWrap  = max(dot(-Nf, keyDir), 0.0) * 0.45
                   + 0.25 * pow(max(dot(V, -keyDir), 0.0), 3.0);
    float sssMult  = (uLightMode == 3) ? 1.55 : 0.90;
    vec3 sss = albedo * sssTint * sssGain * sssMult * (1.0 - 0.55 * thickHint) * (
        backCol * backWrap + keyCol * keyWrap * (0.35 + 0.65 * sh)
    ) * (0.38 + 0.62 * totalAO);

    vec3 R = reflect(-V, Nf);
    float fresEnv = F0 + (1.0 - F0) * pow(max(1.0 - ndv, 0.0), 4.0);
    vec3 amb = albedo * sampleEnv(Nf, uLightMode) * 0.68 * totalAO;
    vec3 envSpec = sampleEnv(R, uLightMode) * fresEnv * (1.0 - roughness * 0.68) * totalAO;

    vec3 col = amb + diff + spec + sss + envSpec;

    if (isGround) {
        float distFade = smoothstep(2.6, 8.2, length(p.xz));
        vec3 hor = sampleEnv(normalize(vec3(p.x, 0.06, p.z)), uLightMode) * 0.85;
        col = mix(col, hor, distFade);
    }

    return col;
}

// -----------------------------------------------------------------------------
// Camera Setup & Main Raymarch
// -----------------------------------------------------------------------------
void getCamera(int camMode, out vec3 ro, out vec3 ta, out float fov) {
    if (camMode == 1) {
        ro  = vec3(0.24, 0.56, 0.94);
        ta  = vec3(0.04, 0.20, 0.00);
        fov = 1.68;
    } else {
        ro  = vec3(0.18, 0.96, 1.88);
        ta  = vec3(0.00, 0.22, 0.00);
        fov = 1.28;
    }
}

void main() {
    vec2 res = (uResolution.x > 1.0 && uResolution.y > 1.0) ? uResolution : vec2(1200.0, 900.0);
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / res.y;

    vec3 ro, ta;
    float fov;
    getCamera(uCamMode, ro, ta, fov);

    vec3 ww = normalize(ta - ro);
    vec3 uu = normalize(cross(ww, vec3(0.0, 1.0, 0.0)));
    vec3 vv = cross(uu, ww);
    vec3 rd = normalize(uv.x * uu + uv.y * vv + fov * ww);

    float tNow = cycTime();

    float t = 0.01;
    float prevT = t;
    float tMax = 14.0;
    bool hit = false;
    float dg = 1e5, dt = 1e5, dp = 1e5;
    const float HIT_EPS = 0.0008;
    const float MIN_STEP = 0.00032;

    for (int i = 0; i < 140; i++) {
        vec3 p = ro + rd * t;
        if (p.y > 1.35 && rd.y > 0.0) break;
        float d = mapScene(p, tNow, dg, dt, dp);
        if (d < HIT_EPS) {
            hit = true;
            break;
        }
        prevT = t;
        bool inWake = (abs(p.z) < 0.50 && abs(p.x) < 1.25 && p.y < 0.20);
        float stepScale = ((dt < 0.030 && dt <= dg) || inWake) ? 0.50 : 0.90;
        t += max(d * stepScale, MIN_STEP);
        if (t > tMax) break;
    }

    if (!hit && rd.y < -0.002 && t < tMax) {
        t = max(t, (0.16 - ro.y) / rd.y);
        for (int i = 0; i < 32; i++) {
            float d = sdGround(ro + rd * t, tNow);
            if (d < HIT_EPS) {
                hit = true;
                dg = d;
                dt = 1e5;
                dp = 1e5;
                break;
            }
            prevT = t;
            t += max(d * 0.95, MIN_STEP);
            if (t > tMax) break;
        }
    }

    vec3 col;
    if (hit) {
        float dHit = min(dg, min(dt, dp));
        if (dHit < 0.0) {
            float lo = prevT, hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                if (mapDist(ro + rd * mid, tNow) < 0.0) hi = mid; else lo = mid;
            }
            t = 0.5 * (lo + hi);
            mapScene(ro + rd * t, tNow, dg, dt, dp);
        }
        vec3 p = ro + rd * t;
        col = shadeSurface(p, -rd, tNow, dg, dt, dp, uv);
    } else {
        col = sampleEnv(rd, uLightMode) * 0.85;
        if (uOpen > 0.5) {
            float px = 1.0 / res.y;
            float line = 1.0 - smoothstep(0.0, 1.8 * px, abs(uv.x));
            vec3 diagBg = (uv.x < 0.0) ? vec3(0.11, 0.13, 0.125) : vec3(0.20, 0.24, 0.22);
            col = mix(diagBg, vec3(0.92, 0.93, 0.90), line * 0.85);
        }
    }

    if (uOpen <= 0.5) {
        col *= 1.12;
        col = acesToneMap(col);
        vec2 q = gl_FragCoord.xy / res;
        float vig = 0.89 + 0.11 * pow(max(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 1e-6), 0.18);
        col *= vig;
    } else {
        col = clamp(col, 0.06, 1.0);
    }

    if (uLightMode == 1) {
        float g = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = vec3(g);
    }

    if (uOpen <= 0.5) {
        col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));
    }
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
