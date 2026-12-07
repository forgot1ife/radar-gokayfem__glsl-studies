#version 300 es
// Brittle star articulated ossicles (Ophiuroidea)
// Standalone procedural GLSL ES 3.00 study of articulated calcite vertebral ossicles,
// zygospondylous ball-and-socket condyles, recessed intervertebral muscle fibers,
// imbricating fan-shaped dorsal/lateral arm shields, and fluted lateral spine combs.
precision highp float;
precision highp int;

uniform vec2 uResolution;
uniform float uTime;
uniform float uOpen;
uniform int uLightMode;
uniform int uCamMode;

out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// Material IDs
const float MAT_SLAB     = 0.0;
const float MAT_OSSICLE  = 1.0; // Internal porous calcite vertebral ossicle (stereom)
const float MAT_MUSCLE   = 2.0; // Recessed fibrous intervertebral muscle/ligament
const float MAT_DORSAL   = 3.0; // Imbricating fan-shaped dorsal arm shields
const float MAT_LATERAL  = 4.0; // Curved crescent lateral arm shields
const float MAT_SPINE    = 5.0; // Fluted serrated translucent lateral arm spines

// -----------------------------------------------------------------------------
// Hash & Procedural Noise (David Hoskins hash without sine)
// -----------------------------------------------------------------------------
float hash13(vec3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}

float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i);
    float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
    return mix(
        mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
        mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
        f.z
    );
}

float fbm3(vec3 p) {
    float v = 0.0;
    float a = 0.5;
    mat3 m = mat3(
         0.00,  0.80,  0.60,
        -0.80,  0.36, -0.48,
        -0.60, -0.48,  0.64
    );
    for (int i = 0; i < 4; i++) {
        v += a * noise3(p);
        p = m * p * 2.03 + vec3(11.7, 23.1, 7.9);
        a *= 0.5;
    }
    return v;
}

// Micro-porous echinoderm calcite stereom trabeculae (3x3x3 Voronoi cell distance)
float stereomPores(vec3 p) {
    vec3 i = floor(p);
    vec3 f = p - i;
    float dMin = 1.5;
    for (int z = -1; z <= 1; z++) {
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                vec3 g = vec3(float(x), float(y), float(z));
                vec3 cell = i + g;
                vec3 o = vec3(
                    hash13(cell + vec3(1.3, 4.7, 2.1)),
                    hash13(cell + vec3(8.2, 2.9, 5.4)),
                    hash13(cell + vec3(3.7, 9.1, 6.8))
                );
                vec3 r = g + 0.16 + 0.68 * o - f;
                dMin = min(dMin, dot(r, r));
            }
        }
    }
    return sqrt(dMin);
}

// -----------------------------------------------------------------------------
// SDF Primitives & Operators (Quilez)
// -----------------------------------------------------------------------------
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float sdEllipsoid(vec3 p, vec3 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

vec2 sdCapsuleT(vec3 p, vec3 a, vec3 b, float ra, float rb) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return vec2(length(pa - ba * h) - mix(ra, rb, h), h);
}

// -----------------------------------------------------------------------------
// Exact Proportional Articulated Arm Parameterization
// Every consecutive ossicle scales by exp(-SEG_DECAY * idx) and its longitudinal
// spacing matches its exact scale so ball-and-socket joints interlock snugly from
// proximal base to slender distal tip with zero artificial gaps!
// -----------------------------------------------------------------------------
const int   NUM_SEGS  = 21;
const float SEG_X0    = -1.28;
const float SEG_C     =  0.172;
const float SEG_DECAY =  0.044;
const float SEG_BASE  =  1.22;

float armPhase() {
    return fract(uTime / 3.0);
}

float segScale(float fi) {
    return SEG_BASE * exp(-SEG_DECAY * fi);
}

// Exact integral of spacing dx/dfi = SEG_C * exp(-SEG_DECAY * fi)
float segX(float fi) {
    return SEG_X0 + (SEG_C / SEG_DECAY) * (1.0 - exp(-SEG_DECAY * fi));
}

// Exact inverse mapping world x -> continuous segment index fi
float segIdxFromX(float x) {
    float t = 1.0 - (x - SEG_X0) * (SEG_DECAY / SEG_C);
    if (t <= 0.02) return float(NUM_SEGS - 1);
    return clamp(-log(t) / SEG_DECAY, 0.0, float(NUM_SEGS - 1));
}

// Subtle textured calcareous seabed slab heightfield
float slabHeight(vec2 xz) {
    float h = 0.0
        + 0.015 * sin(xz.x * 1.1 + 0.5) * cos(xz.y * 1.2 - 0.3)
        + 0.012 * (fbm3(vec3(xz * 2.1, 1.4)) - 0.5)
        + 0.004 * (noise3(vec3(xz * 12.0, 3.7)) - 0.5);
    return h;
}

// Sinuous S-curve + traveling rowing undulation wave (3.0s seamless loop)
float armCenterZ(float x) {
    float ph = armPhase();
    float u = clamp((x - SEG_X0) / 2.35, 0.0, 1.0);
    // Graceful diagonal S-sweep across the specimen slab
    float baseS = -0.18 * x + 0.24 * sin(x * 1.55 - 0.25);
    float waveEnv = 0.22 + 0.78 * smoothstep(0.0, 0.85, u);
    float wave = (0.14 + 0.05 * clamp(uOpen, 0.0, 1.0)) * waveEnv * sin(TAU * ph - x * 2.45 + 0.35);
    return baseS + wave;
}

float armSlopeZ(float x) {
    float e = 0.012;
    return (armCenterZ(x + e) - armCenterZ(x - e)) / (2.0 * e);
}

// Grounded right onto the seabed slab so the brittle star rests naturally with crisp contact shadows!
float armCenterY(float x) {
    float fi = segIdxFromX(x);
    float sc = segScale(fi);
    float z = armCenterZ(x);
    float floorY = slabHeight(vec2(x, z));
    float ph = armPhase();
    float u = clamp(fi / float(NUM_SEGS - 1), 0.0, 1.0);
    float lift = 0.014 * max(0.0, sin(TAU * ph - x * 2.4 + 0.8)) * smoothstep(0.15, 0.90, u);
    return floorY + 0.095 * sc + lift;
}

float armSlopeY(float x) {
    float e = 0.012;
    return (armCenterY(x + e) - armCenterY(x - e)) / (2.0 * e);
}

// -----------------------------------------------------------------------------
// Single Articulated Brittle Star Arm Segment SDF
// Returns vec4(dist, matId, aux1, segIdx)
// -----------------------------------------------------------------------------
vec4 sdArmSegment(vec3 pWorld, int idx, float openCut) {
    float fi = float(idx);
    float sx = segX(fi);
    float sz = armCenterZ(sx);
    float sy = armCenterY(sx);
    vec3 center = vec3(sx, sy, sz);

    float sc = segScale(fi);
    // Conservative bounding sphere (covers longest lateral spine)
    float boundR = 0.36 * sc;
    float bDist = length(pWorld - center) - boundR;
    if (bDist > 0.12) {
        return vec4(bDist, MAT_DORSAL, 0.0, fi);
    }

    // Rigid orthonormal frame for this segment
    vec3 T = normalize(vec3(1.0, armSlopeY(sx), armSlopeZ(sx)));
    vec3 upRef = vec3(0.0, 1.0, 0.0);
    vec3 B = normalize(cross(T, upRef)); // lateral right
    vec3 N = cross(B, T);                // dorsal up

    vec3 dPos = pWorld - center;
    vec3 q = vec3(dot(dPos, T), dot(dPos, N), dot(dPos, B));
    vec3 u = q / sc;
    vec3 ua = vec3(u.x, u.y, abs(u.z));

    // Cutaway window: central segments 7..11 expose the internal articulated calcite
    // vertebral ossicles & zygospondylous joints (widens smoothly with uOpen)
    float cutCenter = 8.5;
    float cutHalf   = 2.35 + 2.4 * openCut;
    float distCut   = abs(fi - cutCenter);
    bool showDorsal = (distCut > cutHalf);
    bool halfCutSeg = (!showDorsal && distCut > cutHalf - 1.05);

    float dBest = 1e5;
    float matBest = MAT_OSSICLE;
    float aux1 = 0.0;

    // -------------------------------------------------------------------------
    // 1. Internal Calcite Vertebral Ossicle (hourglass butterfly stereom + condyles)
    // -------------------------------------------------------------------------
    // Pinched central waist along x, flared proximal & distal articular rims
    float waistPinch = 1.0 - 0.34 * exp(-(u.x * u.x) / (0.038 * 0.038));
    float dCore = sdEllipsoid(u, vec3(0.068, 0.080 * waistPinch, 0.090 * waistPinch));

    // Butterfly-like paired dorsal-lateral & ventral-lateral muscle attachment wings
    float dWingD = sdEllipsoid(ua - vec3(0.002,  0.038, 0.044), vec3(0.056, 0.036, 0.042));
    float dWingV = sdEllipsoid(ua - vec3(0.002, -0.038, 0.042), vec3(0.056, 0.034, 0.040));
    float dOss = smin(dCore, dWingD, 0.020);
    dOss = smin(dOss, dWingV, 0.020);

    // Sculpted longitudinal dorsal keel groove (radial canal)
    float dGroove = length(vec2(u.y - 0.086, u.z)) - 0.022;
    dOss = smax(dOss, -dGroove, 0.010);

    // Prominent zygospondylous distal articular condyle (ball-and-nose) interlocking into next fossa!
    float dCondyle = sdEllipsoid(u - vec3(0.068, 0.005, 0.0), vec3(0.034, 0.034, 0.028));
    // Paired dorsal zygapophysis articular knobs
    float dZyg = sdEllipsoid(ua - vec3(0.062, 0.034, 0.026), vec3(0.020, 0.017, 0.016));
    dOss = smin(dOss, dCondyle, 0.010);
    dOss = smin(dOss, dZyg, 0.008);

    // Matching concave proximal fossa socket carved into -x face
    float dFossa = sdEllipsoid(u - vec3(-0.068, 0.005, 0.0), vec3(0.032, 0.038, 0.032));
    dOss = smax(dOss, -dFossa, 0.009);

    // Deep lateral hourglass muscle fossae carved into left/right waist
    float dHollow = sdEllipsoid(ua - vec3(0.0, 0.0, 0.090), vec3(0.038, 0.054, 0.036));
    dOss = smax(dOss, -dHollow, 0.012);

    // Echinoderm calcite stereom micro-porosity (only evaluated near ossicle surface)
    float poreVal = 0.6;
    if (dOss < 0.038) {
        poreVal = stereomPores(u * 54.0 + vec3(fi * 4.1, 2.3, 6.7));
        float pit = smoothstep(0.42, 0.14, poreVal);
        dOss += pit * 0.0042;
    }

    float dOssWorld = dOss * sc;
    if (dOssWorld < dBest) {
        dBest = dOssWorld;
        matBest = MAT_OSSICLE;
        aux1 = smoothstep(0.42, 0.15, poreVal);
    }

    // -------------------------------------------------------------------------
    // 2. Recessed Fibrous Intervertebral Muscle Bands (tucked cleanly inside joint)
    // -------------------------------------------------------------------------
    if (idx < NUM_SEGS - 1) {
        // Seated snugly inside the lateral waist notch bridging segment idx -> idx+1
        vec2 mCap = sdCapsuleT(ua, vec3(0.028, 0.016, 0.044), vec3(0.092, 0.016, 0.044), 0.016, 0.015);
        vec2 mCapV = sdCapsuleT(ua, vec3(0.028, -0.018, 0.042), vec3(0.092, -0.018, 0.042), 0.015, 0.014);
        float dMus = smin(mCap.x, mCapV.x, 0.010);
        // Longitudinal muscle fiber striations
        float fib = sin(u.y * 175.0 + u.z * 110.0) * 0.0016;
        dMus += fib;
        float dMusWorld = dMus * sc;
        if (dMusWorld < dBest) {
            dBest = dMusWorld;
            matBest = MAT_MUSCLE;
            aux1 = 0.5 + 0.5 * sin(u.y * 175.0 + u.z * 110.0);
        }
    }

    // -------------------------------------------------------------------------
    // 3. Imbricating Fan-Shaped Dorsal Arm Shield Plate (organic rounded scale!)
    // -------------------------------------------------------------------------
    if (showDorsal || halfCutSeg) {
        // Organic rounded fan / bell-shaped shield overlapping distally (+x)
        float fanT = clamp((u.x + 0.072) / 0.152, 0.0, 1.0);
        // Smooth dome arch hugging dorsal ossicle crown and flaring out at distal lip
        float archY = 0.084 + 0.018 * fanT - 0.024 * (u.z * u.z) / (0.095 * 0.095);
        // Taper width smoothly toward proximal base (-x) so plates fan like real ophiuroid shields
        float wScale = mix(0.62, 1.08, smoothstep(0.0, 0.85, fanT));
        vec3 up = vec3(u.x - 0.008, u.y - archY, u.z / wScale);
        float dOuter = sdEllipsoid(up, vec3(0.080, 0.022, 0.088));
        // Carve concave ventral underside so it forms a thin curved calcareous plate
        float dInner = sdEllipsoid(up - vec3(0.0, -0.015, 0.0), vec3(0.078, 0.022, 0.085));
        float dPlate = smax(dOuter, -dInner, 0.008);
        // Subtle radial growth ridges & micro-granules on dorsal surface
        float fanAng = atan(u.z, u.x + 0.11);
        float ribs = 0.0020 * cos(fanAng * 18.0) * smoothstep(0.1, 0.9, fanT);
        float growth = 0.0016 * sin(fanT * 24.0);
        dPlate += ribs + growth;

        if (halfCutSeg) {
            float sideSign = (fi < cutCenter) ? 1.0 : -1.0;
            float cutPlane = sideSign * (u.x - 0.002) + 0.18 * u.z;
            dPlate = smax(dPlate, cutPlane, 0.005);
        }

        float dPlateWorld = dPlate * sc;
        if (dPlateWorld < dBest) {
            dBest = dPlateWorld;
            matBest = MAT_DORSAL;
            aux1 = fanT;
        }
    }

    // -------------------------------------------------------------------------
    // 4. Curved Crescent Lateral Arm Plates (organic rounded saddle shields!)
    //    Replaces boxy plates with natural curved calcareous crescents bearing
    //    a sculpted vertical comb of spine-articulating condyle bosses.
    // -------------------------------------------------------------------------
    {
        float latTopCut = showDorsal ? 0.072 : 0.032;
        // Curved crescent shell hugging the flank of the vertebra
        vec3 ul = vec3(u.x - 0.008, u.y + 0.008, ua.z - 0.018);
        float dLatOut = sdEllipsoid(ul, vec3(0.072, 0.086, 0.106));
        float dLatIn  = sdEllipsoid(ul, vec3(0.068, 0.074, 0.086));
        float dLat = smax(dLatOut, -dLatIn, 0.009);
        // Restrict strictly to lateral flank arc
        dLat = smax(dLat, -(ua.z - 0.062), 0.012);
        dLat = smax(dLat, u.y - latTopCut, 0.012);
        dLat = smax(dLat, -u.y - 0.074, 0.012);

        // Raised rounded distal spine-bearing ridge (tentacle/spine flange)
        float dFlange = sdEllipsoid(
            vec3(u.x - 0.034, u.y + 0.006, ua.z - 0.106),
            vec3(0.022, latTopCut * 0.72 + 0.044, 0.024)
        );
        dLat = smin(dLat, dFlange, 0.014);

        // Subtle calcareous striation
        dLat += 0.0014 * sin(u.y * 85.0 + u.x * 40.0);

        float dLatWorld = dLat * sc;
        if (dLatWorld < dBest) {
            dBest = dLatWorld;
            matBest = MAT_LATERAL;
            aux1 = clamp((u.y + 0.07) / 0.16, 0.0, 1.0);
        }
    }

    // -------------------------------------------------------------------------
    // 5. Articulated Fluted & Serrated Lateral Arm Spines (4 spines per side comb!)
    // -------------------------------------------------------------------------
    if (ua.z > 0.080) {
        float dSpines = 1e5;
        float spineT = 0.0;
        float ph = armPhase();
        float sideSign = (u.z >= 0.0) ? 1.0 : -1.0;
        float spineLag = 0.08 * sin(TAU * ph - fi * 0.45 + sideSign * 0.5);

        for (int sIdx = 0; sIdx < 4; sIdx++) {
            // Skip highest dorsal spine right inside cutaway window so ossicle stays unobstructed
            if (!showDorsal && sIdx == 3) continue;
            float fs = float(sIdx) - 1.5; // -1.5, -0.5, +0.5, +1.5
            float lenScale = (sIdx == 1 || sIdx == 2) ? 1.15 : 0.88;
            vec3 a = vec3(0.034, fs * 0.025 - 0.006, 0.114);
            // Graceful outward & slightly distal comb fan
            vec3 dir = normalize(vec3(0.36 + spineLag, fs * 0.34 + 0.10, 0.92));
            vec3 b = a + dir * (0.205 * lenScale);

            // Slight organic upward curve on the outer half of each spine
            vec3 midPt = mix(a, b, 0.52) + vec3(0.006, 0.008 * (fs * 0.4 + 0.6), 0.006);
            vec2 c0 = sdCapsuleT(ua, a, midPt, 0.0145, 0.0088);
            vec2 c1 = sdCapsuleT(ua, midPt, b, 0.0088, 0.0028);
            float dc = smin(c0.x, c1.x, 0.004);
            float tS = (c0.x < c1.x) ? (c0.y * 0.52) : (0.52 + c1.y * 0.48);

            // Articulation boss collar at spine base
            float dBoss = length(ua - a) - 0.018;
            dc = smin(dc, dBoss, 0.006);

            // Longitudinal calcite fluting + tiny thorny serrations (*Ophiothrix* character!)
            vec3 axisP = mix(a, b, tS);
            float ang = atan(ua.y - axisP.y, ua.x - axisP.x);
            float flute = 0.0018 * cos(ang * 6.0) * (1.0 - 0.55 * tS);
            float thorn = 0.0026 * pow(max(0.0, sin(tS * 34.0)), 4.0) * smoothstep(0.14, 0.90, tS);
            float ds = dc - flute - thorn;
            if (ds < dSpines) {
                dSpines = ds;
                spineT = tS;
            }
        }
        float dSpinesWorld = dSpines * sc;
        if (dSpinesWorld < dBest) {
            dBest = dSpinesWorld;
            matBest = MAT_SPINE;
            aux1 = spineT;
        }
    }

    return vec4(dBest, matBest, aux1, fi);
}

// -----------------------------------------------------------------------------
// Full Hero Arm SDF (evaluates nearest 5 segments center-first!)
// -----------------------------------------------------------------------------
vec4 mapHeroFull(vec3 p) {
    if (p.x < -1.65 || p.x > 1.55 || abs(p.z) > 1.05 || p.y > 0.65 || p.y < -0.15) {
        vec3 q = max(abs(p - vec3(-0.05, 0.22, 0.0)) - vec3(1.48, 0.36, 0.85), 0.0);
        return vec4(length(q) + 0.05, MAT_DORSAL, 0.0, 0.0);
    }

    float openCut = clamp(uOpen, 0.0, 1.0);
    int iCenter = int(clamp(floor(segIdxFromX(p.x) + 0.5), 0.0, float(NUM_SEGS - 1)));
    vec4 best = vec4(1e5, MAT_OSSICLE, 0.0, 0.0);

    for (int k = 0; k < 5; k++) {
        int off = (k == 0) ? 0 : ((k == 1) ? -1 : ((k == 2) ? 1 : ((k == 3) ? -2 : 2)));
        int idx = iCenter + off;
        if (idx < 0 || idx >= NUM_SEGS) continue;
        vec4 s = sdArmSegment(p, idx, openCut);
        if (s.x < best.x) best = s;
    }
    return best;
}

float mapHero(vec3 p) {
    return mapHeroFull(p).x;
}

float mapFloor(vec3 p) {
    return (p.y - slabHeight(p.xz)) * 0.85;
}

float mapScene(vec3 p) {
    return min(mapFloor(p), mapHero(p));
}

// -----------------------------------------------------------------------------
// Unit-Weight Tetrahedral SDF Normals (Quilez)
// -----------------------------------------------------------------------------
vec3 calcNormalHero(vec3 p) {
    const float h = 0.00065;
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapHero(p + k.xyy * h) +
        k.yyx * mapHero(p + k.yyx * h) +
        k.yxy * mapHero(p + k.yxy * h) +
        k.xxx * mapHero(p + k.xxx * h)
    );
}

vec3 calcNormalFloor(vec3 p) {
    const float h = 0.0025;
    float hx = slabHeight(p.xz + vec2(h, 0.0)) - slabHeight(p.xz - vec2(h, 0.0));
    float hz = slabHeight(p.xz + vec2(0.0, h)) - slabHeight(p.xz - vec2(0.0, h));
    return normalize(vec3(-hx, 2.0 * h, -hz));
}

// Hero-Only Soft Shadow (clean k*h/t, no ph zebra banding)
float calcSoftShadow(vec3 ro, vec3 rd, float tMax, float k) {
    float res = 1.0;
    float t = 0.020;
    for (int i = 0; i < 42; i++) {
        float h = mapHero(ro + rd * t);
        res = min(res, k * h / t);
        t += max(h, 0.014);
        if (res < 0.01 || t > tMax) break;
    }
    return clamp(res, 0.0, 1.0);
}

float calcAO(vec3 p, vec3 n) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 5; i++) {
        float h = 0.008 + 0.030 * float(i * i) / 25.0;
        float d = mapScene(p + n * h);
        occ += (h - d) * sca;
        sca *= 0.72;
    }
    return clamp(1.0 - 2.6 * occ, 0.16, 1.0);
}

// -----------------------------------------------------------------------------
// Studio Environment & PBR GGX Shading
// -----------------------------------------------------------------------------
vec3 evalEnv(vec3 rd, int lightMode) {
    float y = clamp(rd.y, -1.0, 1.0);
    vec3 lowCol  = vec3(0.042, 0.052, 0.064);
    vec3 midCol  = vec3(0.088, 0.106, 0.128);
    vec3 highCol = vec3(0.165, 0.188, 0.215);

    if (lightMode == 1) {
        lowCol  = vec3(0.065);
        midCol  = vec3(0.135);
        highCol = vec3(0.225);
    } else if (lightMode == 2) {
        lowCol  = vec3(0.036, 0.044, 0.054);
        midCol  = vec3(0.072, 0.085, 0.102);
        highCol = vec3(0.132, 0.148, 0.172);
    } else if (lightMode == 3) {
        lowCol  = vec3(0.040, 0.052, 0.066);
        midCol  = vec3(0.090, 0.112, 0.138);
        highCol = vec3(0.170, 0.198, 0.228);
    }

    vec3 env = mix(lowCol, midCol, smoothstep(-0.25, 0.20, y));
    env = mix(env, highCol, smoothstep(0.18, 0.85, y));

    vec3 keyDir = (lightMode == 2) ? normalize(vec3(-0.92, 0.20,  0.32))
                : (lightMode == 3) ? normalize(vec3( 0.12, 0.36, -0.92))
                :                    normalize(vec3(-0.54, 0.68,  0.48));
    vec3 fillDir = normalize(vec3(0.76, 0.48, 0.44));
    vec3 rimDir  = normalize(vec3(0.20, 0.42, -0.88));

    vec3 keyTint  = (lightMode == 1) ? vec3(1.0) : vec3(1.06, 0.98, 0.88);
    vec3 fillTint = (lightMode == 1) ? vec3(0.84) : vec3(0.74, 0.88, 1.04);
    vec3 rimTint  = (lightMode == 1) ? vec3(0.94) : vec3(0.92, 0.98, 1.06);

    env += smoothstep(0.84, 0.97, dot(rd, keyDir))  * 0.92 * keyTint;
    env += smoothstep(0.76, 0.95, dot(rd, fillDir)) * 0.36 * fillTint;
    env += smoothstep(0.84, 0.97, dot(rd, rimDir))  * ((lightMode == 3) ? 1.25 : 0.60) * rimTint;
    return env;
}

float D_GGX(float NoH, float rough) {
    float a = rough * rough;
    float a2 = a * a;
    float d = (NoH * NoH) * (a2 - 1.0) + 1.0;
    return a2 / max(PI * d * d, 1e-5);
}

float G_SchlickGGX(float NoV, float NoL, float rough) {
    float r = rough + 1.0;
    float k = (r * r) * 0.125;
    return (NoV / (NoV * (1.0 - k) + k)) * (NoL / (NoL * (1.0 - k) + k));
}

vec3 F_Schlick(float cosTheta, vec3 F0) {
    float f = clamp(1.0 - cosTheta, 0.0, 1.0);
    float f2 = f * f;
    return F0 + (1.0 - F0) * (f2 * f2 * f);
}

vec3 shadeLight(
    vec3 N, vec3 V, vec3 L, vec3 lightCol,
    vec3 albedo, float rough, vec3 F0,
    float sssAmt, vec3 sssTint,
    float clearcoat, float ccRough
) {
    vec3 H = normalize(V + L);
    float NoL = max(dot(N, L), 0.0);
    float NoV = max(dot(N, V), 1e-4);
    float NoH = max(dot(N, H), 0.0);
    float VoH = max(dot(V, H), 0.0);

    float D = D_GGX(NoH, rough);
    float G = G_SchlickGGX(NoV, NoL, rough);
    vec3  F = F_Schlick(VoH, F0);
    vec3 spec = (D * G * F) / max(4.0 * NoV * NoL, 1e-4);
    vec3 diff = (1.0 - F) * albedo / PI;
    vec3 outCol = (diff + spec) * NoL * lightCol;

    if (clearcoat > 0.001) {
        float Dc = D_GGX(NoH, ccRough);
        float Gc = G_SchlickGGX(NoV, NoL, ccRough);
        float fc = clamp(1.0 - VoH, 0.0, 1.0);
        float Fc = 0.04 + 0.96 * (fc * fc * fc * fc * fc);
        outCol += vec3((Dc * Gc * Fc) / max(4.0 * NoV * NoL, 1e-4)) * clearcoat * NoL * lightCol;
    }

    if (sssAmt > 0.001) {
        float wrap = clamp((dot(N, L) + 0.50) / 1.50, 0.0, 1.0);
        float back = clamp(dot(V, -L) * 0.5 + 0.5, 0.0, 1.0);
        back = back * back * sqrt(back);
        outCol += sssTint * sssAmt * (wrap * 0.42 + back * 0.85) * lightCol;
    }
    return outCol;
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
// Single Pixel Sample
// -----------------------------------------------------------------------------
vec3 renderSample(vec2 uv) {
    vec3 ro, ta;
    float focal;
    if (uCamMode == 1) {
        // ~2.5x Macro right onto the exposed porous calcite vertebral ossicles,
        // zygospondylous ball-and-socket joints, dorsal plate cutaway & spine comb
        float cx = segX(8.3);
        float cz = armCenterZ(cx);
        ro = vec3(cx - 0.14, 0.68, cz + 0.72);
        ta = vec3(cx + 0.03, 0.12, cz - 0.02);
        focal = 2.40;
    } else {
        // Hero 3/4 view framing the entire sinuous tapering articulated arm
        ro = vec3(-0.18, 1.38, 1.78);
        ta = vec3(-0.04, 0.12, 0.04);
        focal = 1.78;
    }

    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(cw, vec3(0.0, 1.0, 0.0)));
    vec3 cv = cross(cu, cw);
    vec3 rd = normalize(cu * uv.x + cv * uv.y + cw * focal);

    float t = 0.0;
    float tPrev = 0.0;
    float tMax = 12.0;
    bool hit = false;

    for (int i = 0; i < 150; i++) {
        vec3 p = ro + rd * t;
        float d = mapScene(p);
        float hitEps = 0.00050 * (1.0 + t * 0.25);
        if (d < hitEps) {
            if (d < 0.0 && i > 0) {
                float a = tPrev;
                float b = t;
                for (int j = 0; j < 4; j++) {
                    float m = 0.5 * (a + b);
                    if (mapScene(ro + rd * m) < 0.0) b = m;
                    else a = m;
                }
                t = 0.5 * (a + b);
            }
            hit = true;
            break;
        }
        tPrev = t;
        t += clamp(d * 0.62, 0.00022, 0.30);
        if (t > tMax) break;
    }

    vec3 col = evalEnv(rd, uLightMode) * 0.80;

    if (hit) {
        vec3 p = ro + rd * t;
        vec4 hInfo = mapHeroFull(p);
        float dHero = hInfo.x;
        float dFloor = mapFloor(p);
        bool isFloor = (dFloor <= dHero + 0.0012);

        vec3 N = isFloor ? calcNormalFloor(p) : calcNormalHero(p);
        vec3 V = -rd;
        float matId = isFloor ? MAT_SLAB : hInfo.y;
        float aux1  = isFloor ? 0.0 : hInfo.z;
        float segId = isFloor ? 0.0 : hInfo.w;

        vec3 albedo = vec3(0.45);
        float rough = 0.50;
        vec3 F0 = vec3(0.04);
        float clearcoat = 0.0;
        float ccRough = 0.16;
        float sssAmt = 0.0;
        vec3 sssTint = vec3(0.0);

        if (matId == MAT_SLAB) {
            // Matte-textured dark coastal slate / calcareous silt specimen bed (no plastic glare!)
            float f1 = fbm3(p * 3.8 + vec3(2.1, 0.5, 4.7));
            float f2 = noise3(p * 26.0);
            float f3 = noise3(p * 72.0);
            float rad = smoothstep(3.4, 0.3, length(p.xz));
            vec3 slateDark = vec3(0.045, 0.054, 0.062);
            vec3 slateMid  = vec3(0.092, 0.104, 0.114);
            vec3 siltFleck = vec3(0.165, 0.158, 0.145);
            albedo = mix(slateDark, slateMid, 0.28 + 0.52 * f1) * mix(0.76, 1.06, rad);
            albedo = mix(albedo, siltFleck, smoothstep(0.68, 0.90, f2) * 0.30);
            albedo *= (0.93 + 0.14 * f3);
            rough = mix(0.78, 0.92, f1);
            F0 = vec3(0.025);
        } else if (matId == MAT_OSSICLE) {
            // Internal porous calcite vertebral ossicle (warm ivory-bone stereom)
            float grain = fbm3(p * 30.0);
            vec3 ivory    = vec3(0.84, 0.78, 0.67);
            vec3 poreDark = vec3(0.36, 0.30, 0.23);
            albedo = mix(ivory, poreDark, clamp(aux1 * 0.85, 0.0, 0.85));
            albedo *= (0.90 + 0.16 * grain);
            rough = mix(0.42, 0.74, aux1);
            F0 = vec3(0.042);
            clearcoat = 0.12;
            ccRough = 0.22;
            sssAmt = 0.20;
            sssTint = vec3(0.90, 0.72, 0.48);
        } else if (matId == MAT_MUSCLE) {
            // Recessed fibrous burgundy-umber intervertebral flexor muscle
            vec3 musDark  = vec3(0.16, 0.048, 0.042);
            vec3 musLight = vec3(0.32, 0.115, 0.088);
            albedo = mix(musDark, musLight, aux1);
            rough = 0.56;
            F0 = vec3(0.036);
            clearcoat = 0.14;
            ccRough = 0.22;
            sssAmt = 0.22;
            sssTint = vec3(0.58, 0.16, 0.12);
        } else if (matId == MAT_DORSAL) {
            // Imbricating fan-shaped dorsal arm shields: rich banded burgundy, rust-ochre & cream
            float band = 0.5 + 0.5 * cos(segId * 1.45 + 0.4);
            float gran = noise3(p * 52.0);
            vec3 burgundy = vec3(0.36, 0.10, 0.075);
            vec3 rust     = vec3(0.62, 0.26, 0.13);
            vec3 cream    = vec3(0.82, 0.72, 0.56);
            vec3 baseC = mix(burgundy, rust, smoothstep(0.18, 0.82, band));
            // Distinct pale cream-ivory margin along distal overlapping lip
            float lipMask = smoothstep(0.72, 0.96, aux1);
            albedo = mix(baseC, cream, lipMask * 0.82);
            albedo *= (0.86 + 0.22 * gran);
            rough = 0.46 + 0.14 * gran;
            F0 = vec3(0.042);
            clearcoat = 0.18;
            ccRough = 0.18;
            sssAmt = 0.12;
            sssTint = vec3(0.80, 0.36, 0.18);
        } else if (matId == MAT_LATERAL) {
            // Curved crescent lateral arm plates (deep terracotta-ochre & warm ivory ridge)
            float band = 0.5 + 0.5 * cos(segId * 1.45 + 0.4);
            float gran = fbm3(p * 32.0);
            vec3 latBot = mix(vec3(0.28, 0.10, 0.075), vec3(0.46, 0.20, 0.12), band);
            vec3 latTop = vec3(0.68, 0.46, 0.30);
            albedo = mix(latBot, latTop, aux1) * (0.86 + 0.22 * gran);
            rough = 0.48;
            F0 = vec3(0.042);
            clearcoat = 0.16;
            ccRough = 0.20;
            sssAmt = 0.16;
            sssTint = vec3(0.78, 0.42, 0.22);
        } else {
            // MAT_SPINE: Fluted translucent calcite-amber lateral arm spines with dark bands
            float ring = 0.5 + 0.5 * sin(aux1 * 22.0 + segId * 1.3);
            vec3 baseSpine = vec3(0.56, 0.26, 0.15);
            vec3 tipSpine  = vec3(0.90, 0.80, 0.62);
            albedo = mix(baseSpine, tipSpine, smoothstep(0.08, 0.85, aux1));
            albedo = mix(albedo, vec3(0.24, 0.08, 0.06), smoothstep(0.60, 0.95, ring) * 0.45 * (1.0 - aux1 * 0.5));
            rough = 0.28;
            F0 = vec3(0.050);
            clearcoat = 0.32;
            ccRough = 0.12;
            sssAmt = 0.58;
            sssTint = vec3(0.96, 0.68, 0.38);
        }

        if (uLightMode == 1) {
            float gLum = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
            albedo = vec3(gLum);
            sssTint = vec3(gLum * 0.85);
            sssAmt *= 0.30;
        }

        vec3 keyDir, fillDir, rimDir;
        vec3 keyCol, fillCol, rimCol;
        if (uLightMode == 1) {
            keyDir  = normalize(vec3(-0.54, 0.68,  0.48));
            fillDir = normalize(vec3( 0.76, 0.48,  0.44));
            rimDir  = normalize(vec3( 0.20, 0.42, -0.88));
            keyCol  = vec3(2.85);
            fillCol = vec3(0.72);
            rimCol  = vec3(1.10);
        } else if (uLightMode == 2) {
            keyDir  = normalize(vec3(-0.92, 0.20,  0.32));
            fillDir = normalize(vec3( 0.78, 0.32,  0.54));
            rimDir  = normalize(vec3( 0.22, 0.30, -0.92));
            keyCol  = vec3(3.45, 3.05, 2.50);
            fillCol = vec3(0.42, 0.54, 0.68);
            rimCol  = vec3(0.95, 1.08, 1.24);
        } else if (uLightMode == 3) {
            keyDir  = normalize(vec3( 0.12, 0.36, -0.92));
            fillDir = normalize(vec3(-0.52, 0.56,  0.64));
            rimDir  = normalize(vec3(-0.44, 0.34, -0.83));
            keyCol  = vec3(3.90, 3.65, 3.25);
            fillCol = vec3(0.58, 0.74, 0.92);
            rimCol  = vec3(1.90, 1.72, 1.44);
        } else {
            keyDir  = normalize(vec3(-0.54, 0.68,  0.48));
            fillDir = normalize(vec3( 0.76, 0.48,  0.44));
            rimDir  = normalize(vec3( 0.20, 0.42, -0.88));
            keyCol  = vec3(3.15, 2.95, 2.62);
            fillCol = vec3(0.62, 0.80, 0.98);
            rimCol  = vec3(1.28, 1.40, 1.54);
        }

        float sh = calcSoftShadow(p + N * 0.010, keyDir, 2.8, 12.0);
        float ao = calcAO(p, N);

        vec3 lit = vec3(0.0);
        lit += shadeLight(N, V, keyDir,  keyCol * mix(0.14, 1.0, sh), albedo, rough, F0, sssAmt, sssTint, clearcoat, ccRough);
        lit += shadeLight(N, V, fillDir, fillCol * ao, albedo, rough, F0, sssAmt * 0.4, sssTint, clearcoat * 0.5, ccRough);
        lit += shadeLight(N, V, rimDir,  rimCol * (0.45 + 0.55 * ao), albedo, rough, F0, sssAmt * 0.95, sssTint, clearcoat, ccRough);

        vec3 R = reflect(-V, N);
        vec3 envDiff = evalEnv(N, uLightMode);
        vec3 envSpec = evalEnv(R, uLightMode);
        vec3 Fv = F_Schlick(max(dot(N, V), 0.0), F0);
        lit += (1.0 - Fv) * albedo * envDiff * 0.42 * ao;
        lit += Fv * envSpec * (1.0 - rough * 0.80) * 0.45 * ao;

        float fog = 1.0 - exp(-0.025 * t * t);
        col = mix(lit, evalEnv(rd, uLightMode) * 0.80, clamp(fog, 0.0, 0.86));
    }
    return col;
}

void main() {
    float minRes = min(uResolution.x, uResolution.y);
    vec2 baseUv = (gl_FragCoord.xy - 0.5 * uResolution) / minRes;
    float px = 1.0 / minRes;

    // 2-tap rotated supersampling for crisp fluted spines & stereom pores
    vec3 col = 0.5 * (
        renderSample(baseUv + vec2(-0.28, -0.18) * px) +
        renderSample(baseUv + vec2( 0.28,  0.18) * px)
    );

    col *= 1.08;
    col = acesToneMap(col);
    float vig = 1.0 - 0.14 * dot(baseUv, baseUv);
    col *= clamp(vig, 0.78, 1.0);
    col = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2));

    if (uLightMode == 1) {
        float g = dot(col, vec3(0.2126, 0.7152, 0.0722));
        col = vec3(g);
    }

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
