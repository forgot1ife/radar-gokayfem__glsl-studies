#version 300 es
// Credits: https://github.com/gokayfem/glsl-studies/blob/main/credit.md#shader-plants-lib-21-horsetail-whorled-joints
// Hash functions adapted from David Hoskins, Hash without Sine (MIT).
// Filmic tonemapping curve adapted from Krzysztof Narkowicz (CC0 / MIT).
// SDF primitives (capsule, cylinder), smooth min/max, tetrahedral normals, and
// clearance-to-travel soft shadows adapted from Inigo Quilez (MIT).
// See THIRD_PARTY_NOTICES.md in the repository for source links and notices.
precision highp float;
precision highp int;

// =============================================================================
// 21 · horsetail_whorled_joints — Equisetum (field horsetail) shoot architecture
// =============================================================================
// Botanical mechanisms modeled:
//   - Sharply fluted hollow internodes with 14 longitudinal silica-beaded ridges
//     (carinae) and U-shaped vallecular grooves.
//   - Dark-banded cylindrical nodal sheaths (ochrea) crowned by 14 pointed
//     black triangular scale teeth with papery ivory scarious margins.
//   - Tiered radial whorls of 11 slender 4-ribbed lateral branchlets emerging
//     beneath each node collar along smooth upward-arching curves (evaluated
//     across the nearest 3 angular sectors to eliminate sector-wall clipping),
//     each bearing miniature dark nodal ring swellings.
//   - Seamless 6.0 s elastic wind-wave ripple flexing the upper culm and whorls.
//   - uOpen = 1.0 telescopes the primary upper nodal joint at its intercalary
//     meristem and opens a longitudinal cutaway revealing the hollow central
//     pith cavity, transverse nodal diaphragm septum, and peripheral vallecular
//     air canals.
//
// Standard Uniforms:
//   uResolution : viewport dimensions in pixels
//   uTime       : elapsed seconds (6.0 s seamless wind cycle; Hero at t = 1.2)
//   uOpen       : 0.0 = intact shoot, 1.0 = telescoped joint & anatomical cutaway
//   uLightMode  : 0 = Hero, 1 = Neutral Clay (R==G==B), 2 = Grazing, 3 = Backlit
//   uCamMode    : 0 = Hero 3/4 framing, 1 = ~2.5x Macro nodal whorl close-up
// =============================================================================

uniform vec2  uResolution;
uniform float uTime;
uniform float uOpen;
uniform int   uLightMode;
uniform int   uCamMode;

out vec4 fragColor;

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

const float LOOP_PERIOD  = 6.0;
const float NODE_BASE_Y  = 0.24;
const float NODE_SPACING = 0.28;
const float N_RIBS       = 14.0;
const float SPLIT_Y      = 0.82;
const float OPEN_LIFT    = 0.115;

// Material IDs
const float MAT_GROUND    = 0.0;
const float MAT_PEBBLE    = 1.0;
const float MAT_INTERNODE = 2.0;
const float MAT_SHEATH    = 3.0;
const float MAT_TOOTH     = 4.0;
const float MAT_BRANCH    = 5.0;
const float MAT_BR_NODE   = 6.0;
const float MAT_PITH      = 7.0;
const float MAT_MERISTEM  = 8.0;

// -----------------------------------------------------------------------------
// Hash & Procedural Noise (Hoskins Hash without Sine)
// -----------------------------------------------------------------------------
float sat(float x) {
    return clamp(x, 0.0, 1.0);
}

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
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
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 3; i++) {
        v += a * noise2(p);
        p = rot * p * 2.03 + vec2(17.1, 31.7);
        a *= 0.5;
    }
    return v;
}

// -----------------------------------------------------------------------------
// SDF Helpers & Tonemapping (Inigo Quilez & Krzysztof Narkowicz)
// -----------------------------------------------------------------------------
float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float smax(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return max(a, b) + h * h * k * 0.25;
}

float sdCapsule(vec3 p, vec3 a, vec3 b, float r) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - r;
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
// Seamless 6.0 s Elastic Wind Spine
// -----------------------------------------------------------------------------
float getLoopAngle() {
    return fract(uTime / LOOP_PERIOD) * TAU;
}

vec2 mainSpineXZ(float y, float windAng) {
    float h = clamp(y / 1.55, 0.0, 1.15);
    float flex = pow(max(h, 1e-6), 1.45);
    // Gentle botanical rest bow + elastic traveling wind wave
    float restX = -0.024 * h * h + 0.012 * sin(h * 2.4);
    float restZ =  0.018 * h * (1.0 - 0.35 * h);
    float wx = 0.072 * flex * sin(windAng - 2.15 * y)
             + 0.018 * flex * cos(2.0 * windAng - 3.4 * y + 0.4);
    float wz = 0.032 * flex * cos(windAng - 1.75 * y + 0.65);
    return vec2(restX + wx, restZ + wz);
}

vec2 compSpineXZ(float y, float windAng) {
    float h = clamp(y / 0.98, 0.0, 1.15);
    float flex = pow(max(h, 1e-6), 1.40);
    vec2 base = vec2(-0.33, -0.20);
    vec2 lean = vec2(-0.075 * h - 0.020 * h * h, 0.042 * h);
    float wx = 0.036 * flex * sin(windAng - 2.4 * y + 1.15);
    float wz = 0.020 * flex * cos(windAng - 2.0 * y + 1.80);
    return base + lean + vec2(wx, wz);
}

// -----------------------------------------------------------------------------
// Ground: Damp Streamside Silt & Smooth River Pebbles
// -----------------------------------------------------------------------------
float groundHeight(vec2 xz) {
    float bank = 0.028 * sin(xz.x * 0.85 + 0.3) * cos(xz.y * 0.72 - 0.2)
               - 0.018 * smoothstep(0.35, 2.2, length(xz));
    float ripple = 0.008 * (fbm2(xz * 2.8) - 0.5);
    float grain  = 0.0028 * (noise2(xz * 26.0) - 0.5);
    // Subtle collar mound right around primary and companion shoots
    float m1 = 0.014 * exp(-dot(xz, xz) * 18.0);
    float m2 = 0.010 * exp(-dot(xz - vec2(-0.33, -0.20), xz - vec2(-0.33, -0.20)) * 22.0);
    return bank + ripple + grain + m1 + m2;
}

float evalPebbles(vec3 p, out vec3 pebbleSeed) {
    float dMin = 1e5;
    pebbleSeed = vec3(0.0);

    // 7 smooth river pebbles nestled around the culm bases
    const int NUM_PEB = 7;
    vec4 pebs[7];
    pebs[0] = vec4( 0.16,  0.09, 0.058, 0.45);
    pebs[1] = vec4(-0.15,  0.14, 0.046, 1.25);
    pebs[2] = vec4( 0.24, -0.13, 0.068, 2.10);
    pebs[3] = vec4(-0.22, -0.04, 0.042, 0.85);
    pebs[4] = vec4( 0.04,  0.22, 0.039, 2.75);
    pebs[5] = vec4(-0.43,  0.03, 0.052, 1.70);
    pebs[6] = vec4(-0.14, -0.32, 0.049, 2.40);

    for (int i = 0; i < NUM_PEB; i++) {
        vec4 pb = pebs[i];
        float gy = groundHeight(pb.xy);
        vec3 c = vec3(pb.x, gy + pb.z * 0.26, pb.y);
        vec3 q = p - c;
        float ca = cos(pb.w), sa = sin(pb.w);
        q.xz = mat2(ca, -sa, sa, ca) * q.xz;
        // Slightly oblate smooth river stone
        vec3 sc = vec3(1.18, 0.54, 0.92);
        vec3 qs = q / sc;
        float bump = 0.0022 * (noise3(q * 36.0 + float(i) * 3.1) - 0.5);
        float d = (length(qs) - pb.z) * 0.54 + bump;
        if (d < dMin) {
            dMin = d;
            pebbleSeed = vec3(float(i), pb.z, length(q));
        }
    }
    return dMin;
}

float sdGroundAndPebbles(vec3 p, out float matId, out vec3 pebbleInfo) {
    float dG = (p.y - groundHeight(p.xz)) * 0.90;
    matId = MAT_GROUND;
    pebbleInfo = vec3(0.0);

    // Bounding check for pebble cluster
    if (length(p.xz + vec2(0.06, 0.02)) < 0.72 && p.y < 0.16 && p.y > -0.10) {
        float dP = evalPebbles(p, pebbleInfo);
        if (dP < dG) {
            matId = MAT_PEBBLE;
            return dP;
        }
        return dG;
    }
    return dG;
}

// -----------------------------------------------------------------------------
// Curved Lateral Branchlet SDF (Smooth Parabola + 4 Ribs + Nodal Rings)
// -----------------------------------------------------------------------------
struct BranchHit {
    float d;
    float s;       // normalized parameter along branchlet [0, 1]
    float nodeMix; // 1.0 on miniature nodal sheath band
    float ribVal;  // [-1, 1] 4-rib cross-section relief
};

// Evaluates a single branchlet in its local meridian plane (u outward, v up, w lateral)
BranchHit evalSingleBranchlet(float u, float v, float w, float u0, float len,
                              float droop, float lift, float wCurve, float baseR) {
    BranchHit res;
    res.d = 1e5;
    res.s = 0.0;
    res.nodeMix = 0.0;
    res.ribVal = 0.0;

    float qx = u - u0;
    float qy = v;

    // Smooth parabolic arc in (x, y): x(s) = len * s, y(s) = len * (droop * s + lift * s^2)
    float s = clamp((0.68 * qx + 0.38 * max(qy, 0.0)) / max(len, 1e-4), 0.0, 1.0);
    for (int it = 0; it < 3; it++) {
        float px = len * s;
        float py = len * (droop * s + lift * s * s);
        float dx = len;
        float dy = len * (droop + 2.0 * lift * s);
        float ddy = 2.0 * len * lift;
        float f  = (px - qx) * dx + (py - qy) * dy;
        float fp = dx * dx + dy * dy + (py - qy) * ddy;
        s = clamp(s - f / max(fp, 1e-4), 0.0, 1.0);
    }

    vec2 cPos = vec2(u0 + len * s, len * (droop * s + lift * s * s));
    vec2 cTan = normalize(vec2(1.0, droop + 2.0 * lift * s));
    vec2 cNor = vec2(-cTan.y, cTan.x);

    vec2 deltaUV = vec2(u, v) - cPos;
    float dN = dot(deltaUV, cNor);
    float dT = dot(deltaUV, cTan);
    float dW = w - wCurve * s * (1.0 - 0.35 * s);

    // True 3D offset perpendicular to curve (plus endcap axial distance at s=0 or s=1)
    float radDist = length(vec2(dN, dW));
    float distToAxis = sqrt(radDist * radDist + dT * dT);

    // 4-ribbed Equisetum branchlet cross-section
    float phi = atan(dW, dN);
    float rib = cos(4.0 * phi);

    // Miniature jointed nodal rings along the branchlet (4 internodes per branchlet)
    float segPos = s * 4.2;
    float segFrac = fract(segPos);
    float inJoint = step(0.14, s) * step(s, 0.92);
    float nodeBand = exp(-pow((segFrac - 0.12) / 0.048, 2.0)) * inJoint;
    float nodeRing = exp(-pow((segFrac - 0.13) / 0.032, 2.0)) * inJoint;

    // Taper radius cleanly toward tip + delicate nodal collar flare
    float r = mix(baseR, baseR * 0.28, pow(max(s, 1e-6), 0.85));
    r += 0.0014 * nodeRing;
    r += 0.0010 * rib * (1.0 - 0.60 * nodeBand) * (1.0 - 0.45 * s);

    res.d = distToAxis - r;
    res.s = s;
    res.nodeMix = nodeBand;
    res.ribVal = rib;
    return res;
}

// -----------------------------------------------------------------------------
// Culm & Whorl Evaluation (Primary & Companion Shoots)
// -----------------------------------------------------------------------------
struct PlantInfo {
    float d;
    float matId;
    float ribVal;
    float toothEdge;   // 1.0 on papery ivory tooth margin
    float silicaBand;  // transverse silica micro-tubercle relief
    float sNode;       // normalized internode coordinate
    float branchS;     // normalized branchlet coordinate
    float cutWallMask; // cutaway cross-section mask
};

PlantInfo evalCulm(vec3 p, vec2 spineXZ, float windAng, float baseR, float topR,
                   float maxH, int numNodes, float nBranches, float brScale,
                   bool allowCutaway, bool isPrimary) {
    PlantInfo info;
    info.d = 1e5;
    info.matId = MAT_INTERNODE;
    info.ribVal = 0.0;
    info.toothEdge = 0.0;
    info.silicaBand = 0.0;
    info.sNode = 0.0;
    info.branchS = 0.0;
    info.cutWallMask = 0.0;

    // Local bent coordinate relative to spine
    vec3 q = vec3(p.x - spineXZ.x, p.y, p.z - spineXZ.y);
    float rXZ = length(q.xz);

    // Continuous conservative bounding volume skip for this shoot (zero AO discontinuity)
    float maxBranchReach = 0.50 * brScale + 0.02;
    float yTopBound = maxH + OPEN_LIFT * uOpen + 0.02;
    float dStemHull = max(rXZ - (baseR + 0.006), max(-0.04 - q.y, q.y - yTopBound));
    float dWhorlHull = max(rXZ - maxBranchReach, max((NODE_BASE_Y + 0.12) - q.y, q.y - (yTopBound - 0.03)));
    float dBound = min(dStemHull, dWhorlHull);
    if (dBound > 0.06) {
        info.d = dBound;
        return info;
    }

    // Telescoping joint offset at SPLIT_Y for primary shoot when uOpen > 0
    float lift = (allowCutaway) ? (OPEN_LIFT * uOpen) : 0.0;
    float yCulm = q.y;
    if (allowCutaway && uOpen > 0.005) {
        if (q.y > SPLIT_Y + lift) {
            yCulm = q.y - lift;
        } else if (q.y > SPLIT_Y) {
            // Expose smooth pale intercalary meristem tube inside the pulled joint
            yCulm = SPLIT_Y;
        }
    }

    // Tapered culm outer radius & pointed bud tip
    float hNorm = clamp(yCulm / maxH, 0.0, 1.0);
    float rCulm = mix(baseR, topR, pow(max(hNorm, 1e-6), 0.88));
    float tipFade = smoothstep(maxH - 0.14, maxH, yCulm);
    rCulm *= (1.0 - 0.88 * tipFade * tipFade);

    float theta = atan(q.z, q.x);
    float sector = TAU / N_RIBS;

    // Find nearest node index & signed distance dy to that node
    float fNode = (yCulm - NODE_BASE_Y) / NODE_SPACING;
    float idxN  = clamp(floor(fNode + 0.5), 0.0, float(numNodes - 1));
    float yNode = NODE_BASE_Y + idxN * NODE_SPACING;
    float dy    = yCulm - yNode;

    // Subtle nodal constriction just below each sheath
    float constrict = 0.0055 * exp(-pow((dy + 0.014) / 0.015, 2.0));
    rCulm -= constrict;

    // 14 longitudinal silica-beaded ridges (carinae) and U-shaped vallecular grooves
    float ribCos = cos(N_RIBS * theta);
    // Sharper crests, wider U-grooves
    float ribShape = pow(0.5 + 0.5 * ribCos, 1.45) * 2.0 - 1.0;
    float transSilica = sin(yCulm * 280.0) * 0.5 + 0.5;
    float ribDepth = 0.0042 * (1.0 - 0.75 * tipFade);
    float microTubercle = 0.00055 * transSilica * max(ribShape, 0.0) * (1.0 - tipFade);

    float rOuter = rCulm + ribDepth * ribShape + microTubercle;
    float dStemBody = rXZ - rOuter;
    // Cap top and bottom cleanly
    dStemBody = smax(dStemBody, yCulm - maxH, 0.008);
    dStemBody = smax(dStemBody, -0.04 - q.y, 0.01);

    // Meristem telescoping inner socket (narrower smooth pale cylinder spanning the gap)
    float dMeristem = 1e5;
    if (allowCutaway && uOpen > 0.005 && q.y > SPLIT_Y - 0.02 && q.y < SPLIT_Y + lift + 0.025) {
        float rMer = (baseR * 0.72);
        dMeristem = max(rXZ - rMer, max(SPLIT_Y - 0.015 - q.y, q.y - (SPLIT_Y + lift + 0.02)));
    }

    // Nodal Sheath (Ochrea) + 14 Pointed Black Triangular Teeth with Ivory Margins
    float dSheath = 1e5;
    float sheathToothEdge = 0.0;
    float sheathMat = MAT_SHEATH;
    if (yCulm > NODE_BASE_Y - 0.03 && yCulm < maxH - 0.03) {
        // Periodic angular coordinate within tooth sector [-0.5, 0.5]
        float sTooth = fract(theta / sector + 0.5) - 0.5;
        float aTooth = abs(sTooth); // 0 at tooth tip, 0.5 at notch
        float toothProfile = pow(max(1.0 - 2.0 * aTooth, 0.0), 0.88);
        float toothTop = 0.040 + 0.042 * toothProfile;

        // Sheath flares outward gently at collar, teeth hug slightly inward near tips
        float sheathFlare = 0.0042 * smoothstep(-0.012, 0.038, dy)
                          - 0.0038 * smoothstep(0.044, 0.082, dy);
        float sheathRib = 0.0022 * ribCos * (1.0 - smoothstep(0.035, 0.068, dy));
        float rSheathOut = rCulm + 0.0036 + sheathFlare + sheathRib;
        float rSheathIn  = rCulm - 0.0025;

        float dShRad = max(rXZ - rSheathOut, rSheathIn - rXZ);
        float dShBot = (-0.012 - dy);
        // Divide axial tooth bevel by ~3.5 to preserve Lipschitz-1 bound near sharp teeth
        float dShTop = (dy - toothTop) / 3.5;

        dSheath = smax(dShRad, max(dShBot, dShTop), 0.0018);

        if (dy > 0.035) {
            sheathMat = MAT_TOOTH;
            // Papery ivory scarious margin along the sloping sides of each tooth
            sheathToothEdge = smoothstep(0.18, 0.34, aTooth) * (1.0 - smoothstep(0.45, 0.50, aTooth))
                            * smoothstep(0.032, 0.046, dy);
        }
    }

    // Combine stem body, telescoping meristem, and sheath
    float dCulm = min(dStemBody, dSheath);
    float culmMat = (dSheath < dStemBody) ? sheathMat : MAT_INTERNODE;
    if (dMeristem < dCulm) {
        dCulm = dMeristem;
        culmMat = MAT_MERISTEM;
    }

    // Longitudinal Anatomical Cutaway & Hollow Internal Anatomy (uOpen > 0.0)
    // Distinguishes: green cortex cut face, dark hollow central pith cavity,
    // pale ivory transverse nodal diaphragm septum, and 14 vallecular canals.
    float cutMask = 0.0;
    if (allowCutaway && uOpen > 0.02 && q.y > 0.52 && q.y < 1.24) {
        // 1. Hollow central pith cavity
        float rPith = rCulm * 0.52;
        float dPithCav = rXZ - rPith;

        // 2. Transverse nodal diaphragm septum at the node (y = yNode)
        float dSeptum = abs(dy) - (0.0065 + 0.0025 * smoothstep(0.0, rPith, rXZ));
        float dWithPith = smax(dCulm, -dPithCav, 0.0010);
        float dDiaphragm = max(rXZ - (rPith + 0.005), dSeptum);
        dCulm = min(dWithPith, dDiaphragm);

        // 3. Ring of 14 peripheral vallecular air canals beneath the vallecular grooves
        float vAngle = (floor((theta - 0.5 * sector) / sector + 0.5) + 0.5) * sector;
        vec2 vCenter = vec2(cos(vAngle), sin(vAngle)) * (rCulm * 0.75);
        float dCanal = length(q.xz - vCenter) - (rCulm * 0.122);
        float canalActive = smoothstep(0.016, 0.040, abs(dy));
        dCanal = mix(1.0, dCanal, canalActive);
        dCulm = smax(dCulm, -dCanal, 0.0007);

        // 4. Cutaway front wedge facing the camera (theta around 1.32 rad, half-width ~0.98 rad)
        float cutCenter = 1.32;
        float dAng = atan(sin(theta - cutCenter), cos(theta - cutCenter));
        float cutHalf = 0.98 * smoothstep(0.05, 0.85, uOpen);
        float dWedgeAng = (cutHalf - abs(dAng)) * max(rXZ, 0.016);
        float yCutTop = 1.12 + lift;
        float yCutBot = 0.57;
        float dCutBox = min(q.y - yCutBot, yCutTop - q.y);
        float dCut = min(dWedgeAng, dCutBox);

        float dBeforeCut = dCulm;
        dCulm = smax(dCulm, dCut, 0.0018);

        // Classify internal anatomy zones cleanly via cutMask:
        // cutMask = 1.0 -> pale cortex cut wall; 2.0 -> hollow pith lining; 3.0 -> nodal diaphragm
        bool inCutWindow = (dCutBox > -0.002);
        if (inCutWindow && dDiaphragm < 0.0045 && rXZ < rPith + 0.004) {
            culmMat = MAT_PITH;
            cutMask = 3.0;
        } else if (inCutWindow && (rXZ < rPith + 0.0035 || dCanal < 0.0022)) {
            culmMat = MAT_PITH;
            cutMask = 2.0;
        } else if (inCutWindow && (abs(dWedgeAng) < 0.004 || dBeforeCut < dCulm - 0.0004)) {
            culmMat = MAT_PITH;
            cutMask = 1.0;
        }
    }

    // Whorled Jointed Lateral Branchlets (evaluated across nearest 2 node levels
    // and nearest 3 angular sectors so adjacent curved branches never clip!)
    float dBranches = 1e5;
    float brS = 0.0;
    float brNode = 0.0;
    float brRib = 0.0;

    if (q.y > NODE_BASE_Y + 0.14 && q.y < maxH - 0.05 && rXZ > baseR * 0.55) {
        float brSector = TAU / nBranches;
        // Evaluate nearest 2 whorl node levels (floor and floor+1)
        float fW = (yCulm - NODE_BASE_Y) / NODE_SPACING;
        int n0 = int(clamp(floor(fW), 1.0, float(numNodes - 1)));

        for (int ni = 0; ni < 2; ni++) {
            int nIdx = n0 + ni;
            if (nIdx < 1 || nIdx >= numNodes) continue;
            // Companion shoot only whorls up to numNodes-1
            float yN = NODE_BASE_Y + float(nIdx) * NODE_SPACING;
            // Account for telescoping lift if this node is above the split
            float yWorldNode = yN + ((allowCutaway && yN > SPLIT_Y) ? lift : 0.0);
            if (abs(q.y - yWorldNode) > 0.38 * brScale + 0.06) continue;

            // Tiered pagoda profile: longest on lower-mid nodes, shorter toward apex
            float tierFrac = float(nIdx - 1) / max(float(numNodes - 2), 1.0);
            float tierLen = mix(0.45, 0.23, tierFrac) * brScale;
            float tierLift = mix(0.24, 0.18, tierFrac) * brScale;

            // Alternating whorl rotation per node
            float whorlOff = float(nIdx) * 0.5 * brSector + (isPrimary ? 0.15 : 0.65);
            float thRel = theta - whorlOff;
            float baseSec = floor(thRel / brSector + 0.5);

            // Nearest 3 angular sectors: k = -1, 0, +1
            for (int k = -1; k <= 1; k++) {
                float secRaw = baseSec + float(k);
                // Canonical positive index in [0, nBranches - 1] for periodic hash consistency
                float secIdx = mod(secRaw + nBranches * 4.0, nBranches);
                float seed = secIdx * 13.7 + float(nIdx) * 41.3 + (isPrimary ? 0.0 : 97.0);
                float h1 = hash11(seed);
                float h2 = hash11(seed + 5.1);
                float h3 = hash11(seed + 9.7);

                float brAngle = whorlOff + secRaw * brSector + (h1 - 0.5) * 0.06;

                // Clear front cutaway sector at open state so anatomical cross-section is unobstructed
                if (allowCutaway && uOpen > 0.15 && nIdx >= 1 && nIdx <= 3) {
                    float dCutAng = abs(atan(sin(brAngle - 1.32), cos(brAngle - 1.32)));
                    if (dCutAng < 0.92 * smoothstep(0.15, 0.70, uOpen)) continue;
                }

                float ca = cos(brAngle), sa = sin(brAngle);
                float u =  ca * q.x + sa * q.z;
                float w = -sa * q.x + ca * q.z;
                float v = q.y - yWorldNode + 0.006;

                // Per-branchlet elastic wind sway with phase lag along azimuth & height
                float sw = 0.055 * sin(windAng - 1.8 * yWorldNode - 1.2 * sin(brAngle) + h2 * 0.8);
                float droop = -0.05 + 0.09 * h2 + sw * 0.7;
                float liftB = tierLift + 0.05 * (h3 - 0.5) + sw;
                float lenB  = tierLen * (0.86 + 0.24 * h1);
                float wCurv = 0.018 * (h3 - 0.5) + 0.012 * cos(windAng + brAngle);

                BranchHit bh = evalSingleBranchlet(
                    u, v, w, rCulm * 0.86, lenB, droop, liftB, wCurv, 0.0082 * mix(1.0, 0.82, tierFrac)
                );

                if (bh.d < dBranches) {
                    dBranches = bh.d;
                    brS = bh.s;
                    brNode = bh.nodeMix;
                    brRib = bh.ribVal;
                }
            }
        }
    }

    // Smoothly fillet branchlet emergence collar into stem under the sheath
    float dCombined = smin(dCulm, dBranches, 0.0022);
    info.d = dCombined;
    info.silicaBand = transSilica;
    info.sNode = fract(fNode);

    if (dBranches < dCulm - 0.0005) {
        info.matId = (brNode > 0.35) ? MAT_BR_NODE : MAT_BRANCH;
        info.ribVal = brRib;
        info.branchS = brS;
    } else {
        info.matId = culmMat;
        info.ribVal = ribShape;
        info.toothEdge = sheathToothEdge;
        info.cutWallMask = cutMask;
    }

    return info;
}

// -----------------------------------------------------------------------------
// Scene SDF Dispatch
// -----------------------------------------------------------------------------
float mapScene(vec3 p, float windAng, out float dg, out float dp, out PlantInfo pInfo) {
    float gMat;
    vec3 pebInfo;
    dg = sdGroundAndPebbles(p, gMat, pebInfo);

    // Primary Equisetum culm (5 nodal tiers, 11 branchlets per whorl)
    vec2 sp1 = mainSpineXZ(p.y, windAng);
    PlantInfo pi1 = evalCulm(p, sp1, windAng, 0.054, 0.036, 1.56, 5, 11.0, 1.0, true, true);

    // Shorter companion Equisetum shoot for botanical depth & scale
    vec2 sp2 = compSpineXZ(p.y, windAng);
    PlantInfo pi2 = evalCulm(p, sp2, windAng, 0.040, 0.026, 0.96, 3, 9.0, 0.70, false, false);

    if (pi1.d <= pi2.d) {
        dp = pi1.d;
        pInfo = pi1;
    } else {
        dp = pi2.d;
        pInfo = pi2;
    }

    return min(dg, dp);
}

float mapDist(vec3 p, float windAng) {
    float dg, dp;
    PlantInfo pInfo;
    return mapScene(p, windAng, dg, dp, pInfo);
}

// Unit-sign tetrahedral SDF normal (Inigo Quilez)
vec3 calcNormal(vec3 p, float windAng, float eps) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapDist(p + k.xyy * eps, windAng) +
        k.yyx * mapDist(p + k.yyx * eps, windAng) +
        k.yxy * mapDist(p + k.yxy * eps, windAng) +
        k.xxx * mapDist(p + k.xxx * eps, windAng)
    );
}

// -----------------------------------------------------------------------------
// Soft Shadows & Ambient Occlusion (Inigo Quilez clearance-to-travel)
// -----------------------------------------------------------------------------
float softShadow(vec3 p, vec3 N, vec3 rd, float windAng, float k) {
    vec3 ro = p + N * 0.014;
    float res = 1.0;
    float t = 0.025;
    for (int i = 0; i < 42; i++) {
        float h = mapDist(ro + rd * t, windAng);
        if (h < 0.0008) return 0.0;
        res = min(res, k * h / t);
        t += max(h * 0.72, 0.015);
        if (t > 4.2) break;
    }
    return clamp(res, 0.0, 1.0);
}

float calcAO(vec3 p, vec3 N, float windAng) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 0; i < 5; i++) {
        float h = 0.016 + 0.055 * float(i);
        float d = mapDist(p + N * h, windAng);
        occ += (h - d) * sca;
        sca *= 0.68;
    }
    return clamp(1.0 - 2.3 * occ, 0.18, 1.0);
}

// -----------------------------------------------------------------------------
// Streamside Misty Environment & Lighting Setup
// -----------------------------------------------------------------------------
vec3 sampleEnv(vec3 dir, int lightMode) {
    float y = clamp(dir.y, -0.35, 1.0);
    if (lightMode == 1) {
        // Neutral studio gradient for clay/grayscale mode
        float t = smoothstep(-0.15, 0.75, y);
        return mix(vec3(0.28), vec3(0.56), t);
    }
    if (lightMode == 2) {
        // Crisp cool-slate misty dawn with warm grazing horizon band
        vec3 low  = vec3(0.24, 0.29, 0.30);
        vec3 hor  = vec3(0.46, 0.52, 0.50);
        vec3 high = vec3(0.20, 0.27, 0.33);
        vec3 col  = mix(low, hor, smoothstep(-0.20, 0.08, y));
        return mix(col, high, smoothstep(0.08, 0.80, y));
    }
    if (lightMode == 3) {
        // Warm amber-mist backlit morning atmosphere
        vec3 low  = vec3(0.26, 0.31, 0.28);
        vec3 hor  = vec3(0.68, 0.62, 0.46);
        vec3 high = vec3(0.28, 0.38, 0.42);
        vec3 col  = mix(low, hor, smoothstep(-0.20, 0.06, y));
        col = mix(col, high, smoothstep(0.06, 0.78, y));
        float sunGlow = pow(max(dot(normalize(dir), normalize(vec3(0.22, 0.24, -0.94))), 0.0), 6.0);
        return col + vec3(0.55, 0.40, 0.18) * sunGlow;
    }
    // Hero (lightMode == 0): Cool pale-celadon & slate streamside morning mist
    vec3 low  = vec3(0.32, 0.38, 0.37);
    vec3 hor  = vec3(0.62, 0.69, 0.67);
    vec3 high = vec3(0.42, 0.52, 0.56);
    vec3 col  = mix(low, hor, smoothstep(-0.22, 0.08, y));
    return mix(col, high, smoothstep(0.08, 0.85, y));
}

void getLighting(int lightMode,
                 out vec3 keyDir, out vec3 keyCol,
                 out vec3 fillDir, out vec3 fillCol,
                 out vec3 backDir, out vec3 backCol) {
    if (lightMode == 1) {
        keyDir  = normalize(vec3(-0.62, 0.72, 0.48));
        keyCol  = vec3(2.25);
        fillDir = normalize(vec3(0.75, 0.45, 0.35));
        fillCol = vec3(0.85);
        backDir = normalize(vec3(0.25, 0.38, -0.89));
        backCol = vec3(0.75);
    } else if (lightMode == 2) {
        // Dramatic low-angle raking key light highlighting silica ridges & teeth
        keyDir  = normalize(vec3(-0.94, 0.14, 0.31));
        keyCol  = vec3(3.45, 2.95, 2.25);
        fillDir = normalize(vec3(0.76, 0.48, 0.42));
        fillCol = vec3(0.32, 0.42, 0.52);
        backDir = normalize(vec3(0.32, 0.32, -0.89));
        backCol = vec3(0.75, 0.85, 0.78);
    } else if (lightMode == 3) {
        // Strong warm backlight driving botanical SSS through internode walls & teeth
        keyDir  = normalize(vec3(-0.55, 0.62, 0.55));
        keyCol  = vec3(1.15, 1.22, 1.24);
        fillDir = normalize(vec3(0.72, 0.42, 0.54));
        fillCol = vec3(0.58, 0.68, 0.74);
        backDir = normalize(vec3(0.22, 0.24, -0.94));
        backCol = vec3(3.85, 3.05, 1.92);
    } else {
        // Hero: Crisp cool misty streamside morning light
        keyDir  = normalize(vec3(-0.62, 0.72, 0.48));
        keyCol  = vec3(2.55, 2.48, 2.34);
        fillDir = normalize(vec3(0.75, 0.45, 0.38));
        fillCol = vec3(0.74, 0.86, 0.94);
        backDir = normalize(vec3(0.26, 0.38, -0.89));
        backCol = vec3(1.05, 1.15, 1.02);
    }
}

// -----------------------------------------------------------------------------
// GGX Microfacet PBR + Mineral Silica Specular + Botanical SSS
// -----------------------------------------------------------------------------
vec3 shadeSurface(vec3 p, vec3 V, float windAng, float dg, float dp, PlantInfo pInfo) {
    bool isGroundOrPebble = (dg <= dp + 0.0005);

    vec3 keyDir, keyCol, fillDir, fillCol, backDir, backCol;
    getLighting(uLightMode, keyDir, keyCol, fillDir, fillCol, backDir, backCol);

    vec3 N = calcNormal(p, windAng, isGroundOrPebble ? 0.0014 : 0.00055);
    vec3 Nf = faceforward(N, -V, N);

    vec3 albedo = vec3(0.52);
    float roughness = 0.50;
    float F0 = 0.04;
    vec3 sssTint = vec3(0.0);
    float sssGain = 0.0;
    float thickHint = 0.85;
    bool isGroundOnly = false;

    if (isGroundOrPebble) {
        float gMat;
        vec3 pebInfo;
        sdGroundAndPebbles(p, gMat, pebInfo);

        if (gMat > 0.5) {
            // Smooth damp dark river pebble
            float speck = noise3(p * 42.0 + pebInfo.x * 7.3);
            float vein  = smoothstep(0.62, 0.78, noise3(p * 14.0 + pebInfo.x * 3.7));
            vec3 stoneDark = vec3(0.065, 0.072, 0.078);
            vec3 stoneMid  = vec3(0.145, 0.150, 0.142);
            albedo = mix(stoneDark, stoneMid, speck * 0.72 + vein * 0.28);
            // Damp waterline sheen near silt contact
            float damp = smoothstep(0.045, 0.0, p.y - groundHeight(p.xz));
            roughness = mix(0.42, 0.24, damp);
            F0 = mix(0.042, 0.058, damp);
        } else {
            isGroundOnly = true;
            // Damp streamside silt with subtle moss/mineral flecks
            float siltFbm = fbm2(p.xz * 7.5);
            float grit    = noise2(p.xz * 48.0);
            float moss    = smoothstep(0.56, 0.76, fbm2(p.xz * 3.8 + vec2(4.2, -1.9)))
                          * smoothstep(0.95, 0.10, length(p.xz));
            vec3 siltDark = vec3(0.068, 0.066, 0.062);
            vec3 siltMid  = vec3(0.148, 0.138, 0.122);
            vec3 mossCol  = vec3(0.095, 0.165, 0.065);
            albedo = mix(siltDark, siltMid, siltFbm * 0.65 + grit * 0.35);
            albedo = mix(albedo, mossCol, moss * 0.55);
            roughness = mix(0.58, 0.34, 1.0 - siltFbm * 0.6);
            F0 = 0.038;
        }
    } else {
        float micro = noise3(p * 55.0);
        float ribMask = smoothstep(-0.25, 0.65, pInfo.ribVal);

        if (pInfo.matId == MAT_INTERNODE) {
            // Vibrant jade-viridian grooves & chartreuse-olive silica-beaded ridges
            vec3 grooveCol = vec3(0.068, 0.225, 0.055);
            vec3 ridgeCol  = vec3(0.185, 0.405, 0.095);
            vec3 silicaCol = vec3(0.320, 0.495, 0.185);
            albedo = mix(grooveCol, ridgeCol, ribMask);
            albedo = mix(albedo, silicaCol, pInfo.silicaBand * ribMask * 0.36);
            albedo *= (0.92 + 0.16 * micro);

            // Distinct crisp mineral-silica specular highlights on the fluted ridges
            roughness = mix(0.50, 0.22, ribMask);
            F0 = mix(0.030, 0.056, ribMask);
            sssTint = vec3(0.45, 0.82, 0.16);
            sssGain = mix(0.62, 0.38, ribMask);
            thickHint = 0.42;
        } else if (pInfo.matId == MAT_SHEATH) {
            // Charcoal-sepia nodal sheath collar band
            vec3 sheathOlive = vec3(0.115, 0.155, 0.065);
            vec3 sheathSepia = vec3(0.044, 0.036, 0.030);
            albedo = mix(sheathSepia, sheathOlive, smoothstep(0.65, 0.95, pInfo.sNode) * 0.35);
            albedo *= (0.90 + 0.18 * micro);
            roughness = 0.44;
            F0 = 0.038;
            sssTint = vec3(0.42, 0.30, 0.12);
            sssGain = 0.14;
            thickHint = 0.72;
        } else if (pInfo.matId == MAT_TOOTH) {
            // Crisp black triangular scale teeth with ivory papery scarious margins
            vec3 toothBlack = vec3(0.032, 0.028, 0.025);
            vec3 toothIvory = vec3(0.640, 0.605, 0.490);
            albedo = mix(toothBlack, toothIvory, pInfo.toothEdge);
            roughness = mix(0.46, 0.56, pInfo.toothEdge);
            F0 = 0.035;
            sssTint = mix(vec3(0.38, 0.24, 0.10), vec3(0.88, 0.78, 0.52), pInfo.toothEdge);
            sssGain = mix(0.15, 0.72, pInfo.toothEdge);
            thickHint = mix(0.65, 0.18, pInfo.toothEdge);
        } else if (pInfo.matId == MAT_BRANCH) {
            // Slender 4-ribbed chartreuse-jade lateral branchlets
            vec3 brBase = vec3(0.095, 0.275, 0.058);
            vec3 brTip  = vec3(0.220, 0.445, 0.105);
            albedo = mix(brBase, brTip, pInfo.branchS);
            albedo = mix(albedo, albedo * 1.24, ribMask * 0.5);
            roughness = mix(0.42, 0.25, ribMask);
            F0 = mix(0.034, 0.052, ribMask);
            sssTint = vec3(0.52, 0.88, 0.18);
            sssGain = mix(0.30, 0.64, pInfo.branchS);
            thickHint = mix(0.48, 0.20, pInfo.branchS);
        } else if (pInfo.matId == MAT_BR_NODE) {
            // Miniature dark olive-sepia nodal sheath rings on branchlets
            albedo = vec3(0.115, 0.095, 0.048) * (0.92 + 0.16 * micro);
            roughness = 0.46;
            F0 = 0.036;
            sssTint = vec3(0.48, 0.34, 0.14);
            sssGain = 0.18;
            thickHint = 0.62;
        } else if (pInfo.matId == MAT_MERISTEM) {
            // Smooth pale lime-ivory intercalary meristem inside telescoped joint
            albedo = vec3(0.52, 0.62, 0.34) * (0.94 + 0.12 * micro);
            roughness = 0.30;
            F0 = 0.042;
            sssTint = vec3(0.70, 0.88, 0.35);
            sssGain = 0.55;
            thickHint = 0.38;
        } else {
            // MAT_PITH: Distinct cutaway cortex wall (1.0), pith/canal cavity (2.0), & diaphragm (3.0)
            if (pInfo.cutWallMask > 2.5) {
                albedo = vec3(0.72, 0.68, 0.52); // bright ivory nodal diaphragm septum
                roughness = 0.48;
            } else if (pInfo.cutWallMask > 1.5) {
                albedo = vec3(0.24, 0.23, 0.16); // recessed hollow pith/canal wall
                roughness = 0.58;
            } else {
                albedo = vec3(0.34, 0.52, 0.19); // fresh chartreuse-sage cut cortex wall
                roughness = 0.44;
            }
            albedo *= (0.92 + 0.16 * micro);
            F0 = 0.032;
            sssTint = vec3(0.68, 0.72, 0.36);
            sssGain = 0.36;
            thickHint = 0.42;
        }
    }

    // LightMode 1: Neutral matte clay albedo (~0.52), mute SSS/sheen
    if (uLightMode == 1) {
        float lumA = dot(albedo, vec3(0.299, 0.587, 0.114));
        albedo = vec3(clamp(0.40 + lumA * 0.30, 0.32, 0.64));
        if (!isGroundOrPebble && pInfo.matId == MAT_SHEATH) albedo = vec3(0.34);
        if (!isGroundOrPebble && pInfo.matId == MAT_TOOTH)  albedo = mix(vec3(0.30), vec3(0.58), pInfo.toothEdge);
        if (isGroundOnly) albedo = vec3(0.44);
        roughness = 0.56;
        F0 = 0.032;
        sssGain = 0.0;
    }

    float ao = calcAO(p, Nf, windAng);
    float dStemBase = length(p.xz);
    float contactAO = 1.0 - 0.32 * exp(-dStemBase * dStemBase * 24.0) * smoothstep(0.18, 0.0, p.y);
    float totalAO = ao * (isGroundOrPebble ? contactAO : 1.0);

    float wrap = isGroundOrPebble ? 0.08 : 0.20;
    float ndlKey  = max(0.0, (dot(Nf, keyDir)  + wrap) / (1.0 + wrap));
    float ndlFill = max(0.0, (dot(Nf, fillDir) + wrap) / (1.0 + wrap));
    float ndlBack = max(0.0, (dot(Nf, backDir) + wrap) / (1.0 + wrap));

    float sh = (ndlKey > 0.001 || sssGain > 0.001)
             ? softShadow(p, Nf, keyDir, windAng, 9.0)
             : 1.0;

    vec3 diff = (albedo / PI) * (
        keyCol * ndlKey * sh +
        fillCol * ndlFill * (0.42 + 0.58 * totalAO) +
        backCol * ndlBack * 0.28 * totalAO
    );

    // GGX Microfacet Specular (crisp silica highlights along carinae)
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

    // Backlight specular glint on silica ridges & teeth
    vec3 Hb = normalize(backDir + V);
    float ndhb = max(dot(Nf, Hb), 0.0);
    float vdhb = max(dot(V, Hb), 0.0);
    float denB = ndhb * ndhb * (a2 - 1.0) + 1.0;
    float Db = a2 / (PI * denB * denB + 1e-5);
    float Fb = F0 + (1.0 - F0) * pow(max(1.0 - vdhb, 0.0), 5.0);
    float ndlB = max(dot(Nf, backDir), 0.0);
    spec += vec3(Db * Fb * 0.42) * ndlB * backCol * totalAO;

    // Beer-Lambert Botanical Subsurface Scattering
    float backScatter = max(dot(-Nf, backDir), 0.0) * 0.72
                      + 0.36 * pow(max(dot(V, -backDir), 0.0), 3.0);
    float keyScatter  = max(dot(-Nf, keyDir), 0.0) * 0.38
                      + 0.24 * pow(max(dot(V, -keyDir), 0.0), 3.0);
    float sssMult = (uLightMode == 3) ? 1.75 : 0.85;
    vec3 sss = albedo * sssTint * sssGain * sssMult * exp(-thickHint * 0.95) * (
        backCol * backScatter + keyCol * keyScatter * (0.38 + 0.62 * sh)
    ) * (0.40 + 0.60 * totalAO);

    // Ambient sky + cool damp ground bounce
    vec3 R = reflect(-V, Nf);
    float fresEnv = F0 + (1.0 - F0) * pow(max(1.0 - ndv, 0.0), 5.0);
    vec3 envSky = sampleEnv(Nf, uLightMode);
    vec3 dampBounce = (uLightMode == 1)
        ? vec3(0.24)
        : vec3(0.11, 0.145, 0.125) * (0.5 + 0.5 * clamp(-Nf.y, 0.0, 1.0));
    vec3 amb = albedo * (envSky * 0.66 + dampBounce * 0.42) * totalAO;
    vec3 envSpec = sampleEnv(R, uLightMode) * fresEnv * (1.0 - roughness * 0.72) * totalAO;

    vec3 col = amb + diff + spec + sss + envSpec;

    // Soft horizon mist fade on distant silt
    if (isGroundOnly) {
        float distFade = smoothstep(2.4, 7.8, length(p.xz));
        vec3 hor = sampleEnv(normalize(vec3(p.x, 0.05, p.z)), uLightMode);
        col = mix(col, hor, distFade);
    }

    return col;
}

// -----------------------------------------------------------------------------
// Camera Setup & Main Raymarcher
// -----------------------------------------------------------------------------
void getCamera(int camMode, float windAng, out vec3 ro, out vec3 ta, out float fov) {
    if (camMode == 1) {
        // ~2.5x Macro close-up centered on Node 3 (y = 0.80)
        vec2 sp = mainSpineXZ(0.84, windAng);
        ta  = vec3(sp.x, 0.84 + 0.5 * OPEN_LIFT * uOpen, sp.y);
        ro  = ta + vec3(0.18, 0.09, 0.74);
        fov = 1.62;
    } else {
        // Hero 3/4 framing covering silt, pebbles, companion shoot, and full primary culm
        ta  = vec3(-0.08, 0.81, -0.04);
        ro  = vec3(0.32, 0.94, 2.44);
        fov = 1.35;
    }
}

void main() {
    vec2 res = (uResolution.x > 1.0 && uResolution.y > 1.0) ? uResolution : vec2(1200.0, 900.0);
    vec2 uv = (gl_FragCoord.xy - 0.5 * res) / res.y;

    float windAng = getLoopAngle();

    vec3 ro, ta;
    float fov;
    getCamera(uCamMode, windAng, ro, ta, fov);

    vec3 ww = normalize(ta - ro);
    vec3 uu = normalize(cross(ww, vec3(0.0, 1.0, 0.0)));
    vec3 vv = cross(uu, ww);
    vec3 rd = normalize(uv.x * uu + uv.y * vv + fov * ww);

    float t = 0.02;
    float prevT = t;
    float tMax = 16.0;
    bool hit = false;
    float dg = 1e5, dp = 1e5;
    PlantInfo pInfo;

    const float HIT_EPS  = 0.0007;
    const float MIN_STEP = 0.00030; // < 0.5 * HIT_EPS

    // Tight sky-ray skip when ray rises clear above both shoots
    vec3 oc = ro - vec3(-0.06, 0.82, -0.04);
    float bSky = dot(oc, rd);
    bool skyMiss = (rd.y > 0.01) && (dot(oc, oc) - bSky * bSky > 1.15);

    for (int i = 0; i < 210; i++) {
        if (skyMiss) break;
        vec3 p = ro + rd * t;
        if (p.y > 1.78 && rd.y > 0.0) break;

        float d = mapScene(p, windAng, dg, dp, pInfo);
        if (d < HIT_EPS) {
            hit = true;
            break;
        }
        prevT = t;
        // Conservative step factor (0.45) near slender fluted stems & branchlets
        float stepScale = (dp < 0.045 && dp <= dg) ? 0.45 : 0.88;
        t += max(d * stepScale, MIN_STEP);
        if (t > tMax) break;
    }

    // Ground fallback if ray missed shoots and heads downward
    if (!hit && rd.y < -0.002) {
        vec3 pCur = ro + rd * t;
        if (length(pCur.xz) > 0.85 && dot(pCur.xz, rd.xz) >= 0.0) {
            t = max(t, (0.04 - ro.y) / rd.y);
        }
        for (int i = 0; i < 40; i++) {
            vec3 pg = ro + rd * t;
            float gMat;
            vec3 pebInfo;
            float d = sdGroundAndPebbles(pg, gMat, pebInfo);
            if (d < HIT_EPS) {
                hit = true;
                dg = d;
                dp = 1e5;
                break;
            }
            prevT = t;
            t += max(d * 0.90, MIN_STEP);
            if (t > 22.0) break;
        }
    }

    vec3 col;
    if (hit) {
        float dHit = min(dg, dp);
        // 5-step binary bisection on overshoot
        if (dHit < 0.0) {
            float lo = prevT;
            float hi = t;
            for (int j = 0; j < 5; j++) {
                float mid = 0.5 * (lo + hi);
                if (mapDist(ro + rd * mid, windAng) < 0.0) hi = mid; else lo = mid;
            }
            t = 0.5 * (lo + hi);
            mapScene(ro + rd * t, windAng, dg, dp, pInfo);
        }
        vec3 p = ro + rd * t;
        col = shadeSurface(p, -rd, windAng, dg, dp, pInfo);
    } else {
        col = sampleEnv(rd, uLightMode);
    }

    col *= 1.08;
    col = acesToneMap(col);

    // Subtle studio vignette keeping edges well above lumMin threshold
    vec2 q = gl_FragCoord.xy / res;
    float vig = 0.91 + 0.09 * pow(max(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 1e-6), 0.18);
    col *= vig;

    // sRGB gamma encoding
    col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / 2.2));

    // Strict R == G == B for neutral clay mode
    if (uLightMode == 1) {
        col = vec3(dot(col, vec3(0.299, 0.587, 0.114)));
    }

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
