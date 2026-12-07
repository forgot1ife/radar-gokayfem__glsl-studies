#version 300 es
// Barnacle operculum and cirri (Thoracica — Balanomorph feeding mechanism)
// Standalone procedural GLSL ES 3.00 study of a monumental 6-plate calcareous
// giant acorn barnacle spotlighting its 4-plate hinged operculum (paired ridged
// scuta & beaked terga lined with velvety burgundy tergoscutal mantle lips)
// parting cleanly at the crater rim to extend a sweeping, jointed fan of
// feathery biramous cirri in a seamless 3.0s plankton-capture beat.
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
const float MAT_BENCH     = 0.0;
const float MAT_ROCK      = 1.0; // Dark wet intertidal slate-granite ledge
const float MAT_WALL      = 2.0; // 6-plate calcareous mural wall (paries + smooth radii)
const float MAT_OPERCULUM = 3.0; // 4-plate hinged opercular valves (scuta & terga)
const float MAT_MANTLE    = 4.0; // Velvety tergoscutal mantle tissue flaps
const float MAT_CIRRUS    = 5.0; // Jointed chestnut-amber chitinous cirri shafts
const float MAT_SETAE     = 6.0; // Delicate translucent golden feathery setae

// -----------------------------------------------------------------------------
// Hash & Procedural Noise (David Hoskins)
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
        p = m * p * 2.03 + vec3(11.3, 19.7, 7.1);
        a *= 0.5;
    }
    return v;
}

// -----------------------------------------------------------------------------
// SDF Helpers (Quilez)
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
// Rhythmic Cirral Feeding Kinematics (3.0s seamless loop)
// t = 1.2 (phase = 0.40): opercular scuta/terga parted wide + full graceful cirral fan!
// t = 2.2 (phase = 0.73): operculum closes inward + cirri curl down into capture tuck!
// -----------------------------------------------------------------------------
float feedPhase() {
    return fract(uTime / 3.0);
}

float cirralCast() {
    float ph = feedPhase();
    float openBias = clamp(uOpen, 0.0, 1.0);
    float beat = 0.5 + 0.5 * cos(TAU * (ph - 0.38));
    beat = pow(clamp(beat, 0.0, 1.0), 0.78);
    return clamp(mix(0.18, 1.04, beat) + 0.14 * openBias, 0.16, 1.12);
}

float operculumOpen() {
    float castAmt = cirralCast();
    return clamp(0.32 + 0.68 * castAmt + 0.12 * clamp(uOpen, 0.0, 1.0), 0.30, 1.08);
}

// -----------------------------------------------------------------------------
// 1. Dark Intertidal Slate-Granite Ledge Base
// -----------------------------------------------------------------------------
float sdLedgeRock(vec3 p) {
    vec3 q = p - vec3(0.0, 0.06, 0.02);
    float d = sdEllipsoid(q, vec3(1.18, 0.26, 0.96));
    if (d > 0.35) return d;
    float f1 = dot(q, normalize(vec3( 0.84, 0.42,  0.34))) - 0.90;
    float f2 = dot(q, normalize(vec3(-0.86, 0.38,  0.34))) - 0.90;
    float f3 = dot(q, normalize(vec3( 0.12, 0.44, -0.89))) - 0.76;
    d = smax(d, f1, 0.08);
    d = smax(d, f2, 0.08);
    d = smax(d, f3, 0.08);

    float strata = (fbm3(p * 3.8 + vec3(2.4, 7.1, 1.9)) - 0.5) * 0.018
                 + (noise3(p * 18.0) - 0.5) * 0.003;
    d += strata;
    d = smax(d, p.y - (0.20 + strata * 0.35), 0.06);
    d = smax(d, -p.y + 0.002, 0.028);
    return d * 0.85;
}

// -----------------------------------------------------------------------------
// 2. Monumental 6-Plate Calcareous Parietal Wall (Megabalanus / Balanus)
// -----------------------------------------------------------------------------
const vec3  BARN_BASE = vec3(0.0, 0.18, 0.0);
const float BARN_R    = 0.60;
const float BARN_H    = 0.56;

vec3 sdBarnacleWall(vec3 p) {
    vec3 q = p - BARN_BASE;
    float b = length(q - vec3(0.0, BARN_H * 0.48, 0.0)) - 0.86;
    if (b > 0.45) return vec3(b * 0.80, MAT_WALL, 0.0);

    vec3 qs = vec3(q.x * 1.06, q.y, q.z * 0.94);
    float r = length(qs.xz);
    float ang = atan(qs.z, qs.x);
    float yNorm = clamp(q.y / BARN_H, -0.2, 1.2);

    // 6 overlapping parietal wall plates with triangular recessed radii/alae wedges
    float plateAng = ang + 0.06 * sin(ang * 2.0 + 0.8);
    float platePhase = fract(plateAng / (TAU / 6.0) + 0.5);
    float distToSeam = min(platePhase, 1.0 - platePhase);
    float radiusW = mix(0.042, 0.155, smoothstep(0.06, 0.94, yNorm));
    float inRadius = smoothstep(radiusW, radiusW * 0.45, distToSeam);
    float sutureLine = smoothstep(0.028, 0.0, distToSeam);

    // Bold calcareous fluting ribs on paries; smooth finely striated radii wedges
    float ribWave = 0.5 + 0.5 * cos(plateAng * 24.0 + sin(plateAng * 6.0) * 0.8);
    float coarseRib = 0.5 + 0.5 * cos(plateAng * 12.0 + 0.4);
    float pariesFlute = (ribWave * 0.65 + coarseRib * 0.35 - 0.5) * (1.0 - 0.80 * inRadius);

    float growthStep = 0.5 + 0.5 * sin(yNorm * 32.0 + sin(ang * 6.0) * 1.2);
    float radiusStria = sin(yNorm * 72.0) * 0.0022 * inRadius;

    float baseFlare = exp(-max(yNorm, 0.0) * 4.5) * 0.10;
    float rOuter = mix(BARN_R, BARN_R * 0.58, smoothstep(-0.05, 1.0, yNorm))
                 + sin(clamp(yNorm, 0.0, 1.0) * PI) * 0.028
                 + baseFlare
                 + pariesFlute * 0.032 * mix(1.0, 0.55, clamp(yNorm, 0.0, 1.0))
                 - inRadius * 0.015
                 - sutureLine * 0.018
                 + (growthStep - 0.5) * 0.0065 + radiusStria;

    // Generous diamond-oval crater orifice so the 4-plate operculum sits boldly in view!
    float diamondMod = 0.085 * cos(2.0 * ang) - 0.030 * cos(4.0 * ang);
    float rInner = mix(BARN_R * 0.34, BARN_R * 0.48, smoothstep(0.20, 1.0, yNorm)) * (1.0 + diamondMod);

    // Slightly sloped crater rim (taller at rear carina -z, lower at front rostrum +z so camera sees inside!)
    float rimH = BARN_H * (1.0 - 0.075 * sin(ang) + 0.035 * cos(2.0 * ang) - 0.038 * sutureLine);

    float dOuter = r - rOuter;
    float dTop   = q.y - rimH;
    float dBot   = -q.y - 0.08;
    float dWall  = smax(dOuter, dTop, 0.022);
    dWall = max(dWall, dBot);

    float dCavity = smax(rInner - r, BARN_H * 0.25 - q.y, 0.024);
    float dShell = smax(dWall, dCavity, 0.016);
    dShell += (noise3(q * 34.0) - 0.5) * 0.004;

    float aux = clamp(inRadius * 0.58 + sutureLine * 0.34 + growthStep * 0.14, 0.0, 1.0);
    return vec3(dShell * 0.80, MAT_WALL, aux);
}

// -----------------------------------------------------------------------------
// 3. Prominent 4-Plate Hinged Operculum (Paired Scuta & Beaked Terga)
//    Seated right at the upper crater rim and hinging UPWARD & OUTWARD like
//    double cathedral doors so all 4 ridged valves + dark burgundy mantle lips
//    are unmistakably visible framing the emerging cirral fan!
// -----------------------------------------------------------------------------
vec3 sdOperculumAndMantle(vec3 p) {
    vec3 q = p - BARN_BASE;
    float bound = length(q - vec3(0.0, 0.56, 0.0)) - 0.42;
    if (bound > 0.08) {
        return vec3(bound, MAT_OPERCULUM, 0.0);
    }

    float op = operculumOpen();
    // Lateral hinge seated near upper orifice wall; swings scuta & terga cleanly upward
    // at ~40-58 deg so all 4 ridged opercular beaks rise proudly into the crater mouth!
    float openAngle = 0.22 + 0.46 * op;

    vec3 qo = vec3(abs(q.x), q.y, q.z);
    vec3 hinge = vec3(0.245, BARN_H * 0.84, 0.0);
    vec3 qh = qo - hinge;
    qh.xy = rot2(openAngle) * qh.xy;
    vec3 qv = qh + hinge;

    // Diamond-triangular planform: larger anterior SCUTUM (z > -0.02) + beaked posterior TERGUM (z < -0.02)
    float slitGap = 0.014;
    float valveLenZ = 0.275;
    float zNorm = abs(qv.z) / valveLenZ;
    float maxW = 0.242 * max(1.0 - 0.84 * zNorm, 0.08);

    // Arched calcareous plate profile with pronounced sculpted beak on posterior tergum (-z)
    float archY = hinge.y + 0.056 * (1.0 - clamp(qv.x / 0.242, 0.0, 1.0)) * (1.0 - 0.38 * zNorm * zNorm);
    float tergalBeak = 0.048 * smoothstep(-0.02, -0.24, qv.z) * (1.0 - clamp(qv.x / 0.18, 0.0, 1.0));

    // Crisp transverse tergoscutal articulation suture separating SCUTUM from TERGUM!
    float sutureZ = qv.z + 0.036 + 0.042 * (qv.x / 0.242);
    float transSuture = exp(-(sutureZ * sutureZ) / (0.015 * 0.015));

    // Prominent terraced calcareous growth ridges across both scuta & terga
    float growthPhase = qv.x * 70.0 + abs(qv.z) * 30.0 + 1.1 * step(0.0, -sutureZ);
    float growthRidges = sin(growthPhase) * 0.0062;

    float dx = max(slitGap - qv.x, qv.x - maxW);
    float dz = abs(qv.z) - valveLenZ;
    float dy = abs(qv.y - (archY + tergalBeak - 0.018 * transSuture + growthRidges)) - 0.028;

    float dValve = smax(max(dx, dz), dy, 0.012);
    float rOrifice = length(vec2(q.x * 1.06, q.z * 0.94));
    dValve = max(dValve, rOrifice - 0.345);

    float dBest = dValve;
    float matBest = MAT_OPERCULUM;
    float auxBest = clamp(transSuture * 0.72 + (0.5 + 0.5 * sin(growthPhase)) * 0.32, 0.0, 1.0);

    // Rich velvety burgundy-plum tergoscutal mantle tissue lips hugging the parted inner occludent rim!
    vec3 qm = qv - vec3(slitGap + 0.012, archY + 0.022, 0.0);
    float lipLen = valveLenZ * 0.86;
    float dLip = sdEllipsoid(qm, vec3(0.028, 0.026, lipLen));
    dLip += 0.0032 * sin(qv.z * 44.0);
    dLip = max(dLip, rOrifice - 0.33);

    if (dLip < dBest) {
        dBest = dLip;
        matBest = MAT_MANTLE;
        auxBest = clamp(abs(qv.z) / lipLen, 0.0, 1.0);
    }

    return vec3(dBest * 0.82, matBest, auxBest);
}

// -----------------------------------------------------------------------------
// 4. Gracefully Sweeping Circular-Arc Biramous Cirri Plumes!
//    Smooth trigonometric C-arc rising vertically from the parted opercular slit
//    and sweeping forward in a continuous logarithmic-like curl (ZERO elbow kink!),
//    fringed along its concave capture side by delicate forward-angled golden setae!
// -----------------------------------------------------------------------------
vec3 cirrusCurve(float u, float spread, float tierLen, float tierX0, float tierZ0, float curl, float fanWave) {
    vec2 dirXZ = vec2(sin(spread), cos(spread));
    // True continuous circular-spiral sweep angle from 0 (vertical emergence) to ~125-175 deg!
    float totalAng = mix(1.68, 2.55, clamp(curl, 0.0, 1.2));
    float th = u * totalAng;
    float Rarc = 0.295 * tierLen;
    // Smooth spiral shrinkage toward tip (r shrinks gently as u -> 1 for natural whiplash curl!)
    float spiral = 1.0 - 0.24 * u * u;
    float rOut = Rarc * (1.0 - cos(th)) * (1.0 + 0.32 * u) * spiral;
    float yArc = Rarc * 1.18 * sin(th) + 0.11 * tierLen * u * (1.0 - 0.45 * curl * u);
    float wave = fanWave * u * u;
    return vec3(
        tierX0 + dirXZ.x * rOut,
        BARN_H * 0.66 + yArc,
        tierZ0 + dirXZ.y * rOut + wave
    );
}

vec3 sdCirralFan(vec3 p) {
    vec3 q = p - BARN_BASE;
    float fanBound = length(q - vec3(0.0, BARN_H + 0.22, 0.14)) - 0.68;
    if (fanBound > 0.08) {
        return vec3(fanBound, MAT_CIRRUS, 0.0);
    }

    float castAmt = cirralCast();
    float ph = feedPhase();
    float fanWave = sin(TAU * (ph - 0.25)) * 0.045;

    // Bilateral symmetry across x = 0: 5 paired biramous cirri (10 graceful curved plumes!)
    vec3 qa = vec3(abs(q.x), q.y, q.z);
    float sideSign = (q.x >= 0.0) ? 1.0 : -1.0;

    float dBest = 1e5;
    float matBest = MAT_CIRRUS;
    float auxBest = 0.0;

    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        // Fan azimuths spreading forward (+z) and outward (+x) into a curved plankton basket
        float spread = mix(0.14, 0.88, fi / 4.0) * (0.74 + 0.26 * castAmt);
        float tierLen = mix(1.08, 0.68, fi / 4.0) * (0.42 + 0.60 * castAmt);
        float tierZ0  = mix(-0.085, 0.045, fi / 4.0);
        float tierX0  = mix(0.022, 0.056, fi / 4.0);
        float curl    = mix(1.05, 0.22, clamp(castAmt, 0.0, 1.0)) + 0.05 * sin(TAU * ph + fi * 0.45 * sideSign);

        // 7 smooth sample points (6 segments) along the trigonometric arc -> silky zero-kink curve!
        vec3 c0 = cirrusCurve(0.000, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c1 = cirrusCurve(0.167, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c2 = cirrusCurve(0.333, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c3 = cirrusCurve(0.500, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c4 = cirrusCurve(0.667, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c5 = cirrusCurve(0.833, spread, tierLen, tierX0, tierZ0, curl, fanWave);
        vec3 c6 = cirrusCurve(1.000, spread, tierLen, tierX0, tierZ0, curl, fanWave);

        vec3 cMid = 0.5 * (c1 + c5);
        if (length(qa - cMid) > 0.36 * tierLen + 0.12) continue;

        vec2 s0 = sdCapsuleT(qa, c0, c1, 0.0155, 0.0132);
        vec2 s1 = sdCapsuleT(qa, c1, c2, 0.0132, 0.0110);
        vec2 s2 = sdCapsuleT(qa, c2, c3, 0.0110, 0.0088);
        vec2 s3 = sdCapsuleT(qa, c3, c4, 0.0088, 0.0068);
        vec2 s4 = sdCapsuleT(qa, c4, c5, 0.0068, 0.0046);
        vec2 s5 = sdCapsuleT(qa, c5, c6, 0.0046, 0.0022);

        float kJ = 0.0045;
        float dShaft = smin(smin(smin(s0.x, s1.x, kJ), smin(s2.x, s3.x, kJ), kJ), smin(s4.x, s5.x, kJ), kJ);

        float tHit = s0.y * 0.167;
        vec3 spinePt = mix(c0, c1, s0.y);
        vec3 spineTan = normalize(c1 - c0);
        float dRaw = s0.x;
        if (s1.x < dRaw) { dRaw = s1.x; tHit = 0.167 + s1.y * 0.167; spinePt = mix(c1, c2, s1.y); spineTan = normalize(c2 - c1); }
        if (s2.x < dRaw) { dRaw = s2.x; tHit = 0.333 + s2.y * 0.167; spinePt = mix(c2, c3, s2.y); spineTan = normalize(c3 - c2); }
        if (s3.x < dRaw) { dRaw = s3.x; tHit = 0.500 + s3.y * 0.167; spinePt = mix(c3, c4, s3.y); spineTan = normalize(c4 - c3); }
        if (s4.x < dRaw) { dRaw = s4.x; tHit = 0.667 + s4.y * 0.167; spinePt = mix(c4, c5, s4.y); spineTan = normalize(c5 - c4); }
        if (s5.x < dRaw) { dRaw = s5.x; tHit = 0.833 + s5.y * 0.167; spinePt = mix(c5, c6, s5.y); spineTan = normalize(c6 - c5); }

        // Articulated chitinous podomere joint rings (16 delicate segments per cirrus)
        float segRing = pow(0.5 + 0.5 * cos(tHit * 16.0 * TAU), 4.0);
        dShaft -= 0.0016 * segRing * (1.0 - 0.55 * tHit);

        if (dShaft < dBest) {
            dBest = dShaft;
            matBest = MAT_CIRRUS;
            auxBest = clamp(tHit * 0.68 + segRing * 0.32, 0.0, 1.0);
        }

        // ---------------------------------------------------------------------
        // Delicate Forward-Swept Feathery Setae Fringe Along Concave Inner Edge!
        // Fine slender golden filaments angling gracefully forward along the curve!
        // ---------------------------------------------------------------------
        if (tHit > 0.16 && tHit < 0.96 && dRaw < 0.068) {
            vec2 dirXZ = vec2(sin(spread), cos(spread));
            vec3 sideVec = normalize(vec3(dirXZ.y, 0.0, -dirXZ.x));
            // Concave inward normal pointing strictly toward the center of curvature of the arc!
            vec3 concaveDir = normalize(cross(spineTan, sideVec));
            if (dot(concaveDir, vec3(dirXZ.x * 0.4, -0.7, dirXZ.y * 0.6)) < 0.0) {
                concaveDir = -concaveDir;
            }

            vec3 rel = qa - spinePt;
            float inProj  = dot(rel, concaveDir);
            float latProj = abs(dot(rel, sideVec));
            float setaLen = 0.052 * tierLen * sin(clamp((tHit - 0.14) / 0.84, 0.0, 1.0) * PI);

            if (inProj > -0.002 && inProj < setaLen + 0.010 && latProj < setaLen * 0.72) {
                float uSeta = clamp(inProj / max(setaLen, 0.01), 0.0, 1.0);
                // Delicate V-plume fanning gently on both sides of the concave capture face
                float vDist = abs(latProj - inProj * 0.36);
                // Forward-swept phase shift (-inProj * 9.5) angles every fine bristle sleekly forward!
                float combWave = abs(sin((tHit * 26.0 - inProj * 9.5) * PI));
                float combGap = combWave * (0.0068 * tierLen);
                float setaR = mix(0.0024, 0.0011, uSeta);

                float dSeta = length(vec2(vDist, combGap)) - setaR;
                dSeta = smax(dSeta, max(-inProj, inProj - setaLen), 0.003);

                if (dSeta < dBest) {
                    dBest = dSeta;
                    matBest = MAT_SETAE;
                    auxBest = uSeta;
                }
            }
        }
    }

    return vec3(dBest * 0.62, matBest, auxBest);
}

// -----------------------------------------------------------------------------
// Complete Hero Specimen SDF
// -----------------------------------------------------------------------------
vec3 mapHeroFull(vec3 p) {
    float dRock = sdLedgeRock(p);
    vec3 wall = sdBarnacleWall(p);
    float dRockWall = smin(dRock, wall.x, 0.016);
    vec3 best = (wall.x < dRock + 0.002)
        ? vec3(dRockWall, wall.y, wall.z)
        : vec3(dRockWall, MAT_ROCK, clamp(1.0 - abs(dRock - wall.x) * 14.0, 0.0, 1.0));

    vec3 op = sdOperculumAndMantle(p);
    if (op.x < best.x) best = op;

    vec3 cir = sdCirralFan(p);
    if (cir.x < best.x) best = cir;

    return best;
}

float mapHero(vec3 p) {
    return mapHeroFull(p).x;
}

float mapFloor(vec3 p) {
    return p.y;
}

float mapScene(vec3 p) {
    return min(mapFloor(p), mapHero(p));
}

// -----------------------------------------------------------------------------
// Unit-Weight Tetrahedral SDF Normals (Quilez)
// -----------------------------------------------------------------------------
vec3 calcNormalHero(vec3 p) {
    const float h = 0.00050;
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapHero(p + k.xyy * h) +
        k.yyx * mapHero(p + k.yyx * h) +
        k.yxy * mapHero(p + k.yxy * h) +
        k.xxx * mapHero(p + k.xxx * h)
    );
}

float calcSoftShadow(vec3 ro, vec3 rd, float tMax, float k) {
    float res = 1.0;
    float t = 0.024;
    for (int i = 0; i < 64; i++) {
        float h = mapHero(ro + rd * t);
        res = min(res, k * h / t);
        t += clamp(h, 0.015, 0.10);
        if (res < 0.01 || t > tMax) break;
    }
    return clamp(res, 0.0, 1.0);
}

float calcAO(vec3 p, vec3 n) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 5; i++) {
        float h = 0.008 + 0.032 * float(i * i) / 25.0;
        float d = mapScene(p + n * h);
        occ += (h - d) * sca;
        sca *= 0.72;
    }
    return clamp(1.0 - 2.6 * occ, 0.14, 1.0);
}

// -----------------------------------------------------------------------------
// Oceanic Tidepool Studio Lighting & PBR Shading
// -----------------------------------------------------------------------------
vec3 evalEnv(vec3 rd, int lightMode) {
    float y = clamp(rd.y, -1.0, 1.0);
    vec3 lowCol  = vec3(0.028, 0.048, 0.068);
    vec3 midCol  = vec3(0.064, 0.106, 0.142);
    vec3 highCol = vec3(0.128, 0.192, 0.242);

    if (lightMode == 1) {
        lowCol  = vec3(0.058);
        midCol  = vec3(0.128);
        highCol = vec3(0.220);
    } else if (lightMode == 2) {
        lowCol  = vec3(0.024, 0.040, 0.058);
        midCol  = vec3(0.056, 0.088, 0.118);
        highCol = vec3(0.112, 0.158, 0.198);
    } else if (lightMode == 3) {
        lowCol  = vec3(0.032, 0.056, 0.078);
        midCol  = vec3(0.080, 0.132, 0.170);
        highCol = vec3(0.165, 0.232, 0.280);
    }

    vec3 env = mix(lowCol, midCol, smoothstep(-0.25, 0.22, y));
    env = mix(env, highCol, smoothstep(0.20, 0.85, y));

    vec3 keyDir = (lightMode == 2) ? normalize(vec3(-0.92, 0.20,  0.34))
                : (lightMode == 3) ? normalize(vec3( 0.08, 0.34, -0.94))
                :                    normalize(vec3(-0.56, 0.68,  0.47));
    vec3 fillDir = normalize(vec3(0.76, 0.48, 0.44));
    vec3 rimDir  = normalize(vec3(0.16, 0.42, -0.89));

    vec3 keyTint  = (lightMode == 1) ? vec3(1.0) : vec3(1.05, 0.99, 0.90);
    vec3 fillTint = (lightMode == 1) ? vec3(0.84) : vec3(0.68, 0.90, 1.08);
    vec3 rimTint  = (lightMode == 1) ? vec3(0.95) : vec3(0.96, 1.02, 1.08);

    env += smoothstep(0.84, 0.97, dot(rd, keyDir))  * 0.92 * keyTint;
    env += smoothstep(0.76, 0.95, dot(rd, fillDir)) * 0.38 * fillTint;
    env += smoothstep(0.84, 0.97, dot(rd, rimDir))  * ((lightMode == 3) ? 1.35 : 0.68) * rimTint;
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
        float wrap = clamp((dot(N, L) + 0.56) / 1.56, 0.0, 1.0);
        float back = clamp(dot(V, -L) * 0.5 + 0.5, 0.0, 1.0);
        back = back * back * sqrt(back);
        outCol += sssTint * sssAmt * (wrap * 0.44 + back * 0.94) * lightCol;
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
        // ~2.5x Macro elevated view looking directly into the parted 4-plate operculum
        // (ridged scuta & terga + dark velvet mantle lips) and the curving amber cirral net!
        ro = vec3(-0.36, 1.44, 0.92);
        ta = vec3( 0.00, 0.72, 0.04);
        focal = 2.15;
    } else {
        // Hero elevated 3/4 view showing full striped volcano wall, parted 4-plate operculum,
        // velvety mantle lips, and graceful sweeping fan of jointed feathery cirri!
        ro = vec3(-0.46, 1.76, 2.08);
        ta = vec3( 0.00, 0.56, 0.06);
        focal = 1.85;
    }

    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(cw, vec3(0.0, 1.0, 0.0)));
    vec3 cv = cross(cu, cw);
    vec3 rd = normalize(cu * uv.x + cv * uv.y + cw * focal);

    float t = 0.0;
    float tPrev = 0.0;
    float tMax = 12.0;
    bool hit = false;

    for (int i = 0; i < 175; i++) {
        vec3 p = ro + rd * t;
        float d = mapScene(p);
        float hitEps = 0.00038 * (1.0 + t * 0.22);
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
        t += clamp(d * 0.56, 0.00018, 0.22);
        if (t > tMax) break;
    }

    vec3 col = evalEnv(rd, uLightMode) * 0.80;

    if (hit) {
        vec3 p = ro + rd * t;
        vec3 hInfo = mapHeroFull(p);
        float dHero = hInfo.x;
        float dFloor = mapFloor(p);
        bool isFloor = (dFloor <= dHero + 0.0012);

        vec3 N = isFloor ? vec3(0.0, 1.0, 0.0) : calcNormalHero(p);
        vec3 V = -rd;
        float matId = isFloor ? MAT_BENCH : hInfo.y;
        float aux   = isFloor ? 0.0 : hInfo.z;

        vec3 albedo = vec3(0.45);
        float rough = 0.55;
        vec3 F0 = vec3(0.04);
        float clearcoat = 0.0;
        float ccRough = 0.18;
        float sssAmt = 0.0;
        vec3 sssTint = vec3(0.0);

        if (matId == MAT_BENCH) {
            float grain = fbm3(p * 8.0);
            float rad = smoothstep(4.2, 0.4, length(p.xz));
            albedo = mix(vec3(0.042, 0.058, 0.072), vec3(0.088, 0.114, 0.136), rad) * (0.94 + 0.12 * grain);
            rough = 0.78 + 0.08 * grain;
            F0 = vec3(0.028);
        } else if (matId == MAT_ROCK) {
            float f1 = fbm3(p * 4.5 + vec3(3.7, 1.4, 5.2));
            float f2 = noise3(p * 32.0);
            vec3 rockDark = vec3(0.032, 0.040, 0.048);
            vec3 rockMid  = vec3(0.072, 0.084, 0.094);
            vec3 oliveBio = vec3(0.058, 0.084, 0.052);
            albedo = mix(rockDark, rockMid, f1);
            albedo = mix(albedo, oliveBio, aux * 0.45);
            albedo *= (0.88 + 0.22 * f2);
            rough = mix(0.66, 0.86, f1);
            F0 = vec3(0.032);
        } else if (matId == MAT_WALL) {
            // Megabalanus tintinnabulum-inspired matte-chalky rose-violet & warm ivory mural plates!
            vec3 q = p - BARN_BASE;
            float ang = atan(q.z, q.x);
            float yNorm = clamp(q.y / BARN_H, 0.0, 1.0);
            float gran = fbm3(p * 26.0);
            float stripe = 0.5 + 0.5 * cos(ang * 24.0 + sin(ang * 6.0) * 1.3);
            vec3 chalkIvory  = vec3(0.64, 0.58, 0.54);
            vec3 dustyRose   = vec3(0.42, 0.20, 0.24);
            vec3 plumViolet  = vec3(0.28, 0.15, 0.22);
            vec3 pariesCol   = mix(chalkIvory, mix(dustyRose, plumViolet, 0.35 + 0.35 * yNorm), stripe * 0.68);
            // Smooth recessed triangular radii wedges are contrasting warm bone-lavender
            vec3 radiusCol   = vec3(0.54, 0.48, 0.50);
            albedo = mix(pariesCol, radiusCol, clamp(aux * 0.72, 0.0, 0.85));
            // Subtle weathered intertidal moss-umber near basal cement
            albedo = mix(vec3(0.24, 0.23, 0.18), albedo, smoothstep(0.0, 0.25, yNorm));
            albedo *= (0.86 + 0.24 * gran);
            rough = mix(0.70, 0.50, aux);
            F0 = vec3(0.038);
            clearcoat = 0.08;
            ccRough = 0.26;
            sssAmt = 0.08;
            sssTint = vec3(0.72, 0.52, 0.50);
        } else if (matId == MAT_OPERCULUM) {
            // Sculpted ridged scuta & terga: warm weathered ivory-ochre with dark growth grooves!
            float gran = noise3(p * 48.0);
            vec3 valveLight  = vec3(0.68, 0.60, 0.46);
            vec3 valveGroove = vec3(0.26, 0.19, 0.14);
            albedo = mix(valveLight, valveGroove, aux * 0.78) * (0.90 + 0.18 * gran);
            rough = 0.54;
            F0 = vec3(0.042);
            clearcoat = 0.14;
            ccRough = 0.22;
            sssAmt = 0.12;
            sssTint = vec3(0.76, 0.60, 0.42);
        } else if (matId == MAT_MANTLE) {
            // Velvety dark burgundy-plum tergoscutal mantle lips with warm amber margin!
            vec3 deepPlum = vec3(0.20, 0.042, 0.078);
            vec3 ochreRim = vec3(0.54, 0.24, 0.12);
            albedo = mix(deepPlum, ochreRim, smoothstep(0.32, 0.95, aux));
            rough = 0.36;
            F0 = vec3(0.044);
            clearcoat = 0.32;
            ccRough = 0.16;
            sssAmt = 0.34;
            sssTint = vec3(0.72, 0.18, 0.22);
        } else if (matId == MAT_CIRRUS) {
            // Jointed biramous chitinous cirri: rich chestnut-amber shafts with dark mahogany joints!
            float band = smoothstep(0.56, 0.90, aux);
            vec3 amberShaft = vec3(0.58, 0.30, 0.09);
            vec3 darkJoint  = vec3(0.18, 0.07, 0.035);
            vec3 tipGold    = vec3(0.84, 0.56, 0.20);
            albedo = mix(amberShaft, tipGold, clamp(aux * 0.85, 0.0, 1.0));
            albedo = mix(albedo, darkJoint, band * 0.58);
            rough = 0.26;
            F0 = vec3(0.052);
            clearcoat = 0.38;
            ccRough = 0.12;
            sssAmt = 0.62;
            sssTint = vec3(0.96, 0.60, 0.18);
        } else {
            // MAT_SETAE: Delicate glowing golden-amber translucent plankton-capture bristles!
            albedo = mix(vec3(0.72, 0.46, 0.16), vec3(0.92, 0.74, 0.38), aux);
            rough = 0.28;
            F0 = vec3(0.050);
            clearcoat = 0.30;
            ccRough = 0.14;
            sssAmt = 0.82;
            sssTint = vec3(1.00, 0.76, 0.32);
        }

        if (uLightMode == 1) {
            float gLum = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
            albedo = vec3(gLum);
            sssTint = vec3(gLum * 0.85);
            sssAmt *= 0.26;
        }

        vec3 keyDir, fillDir, rimDir;
        vec3 keyCol, fillCol, rimCol;
        if (uLightMode == 1) {
            keyDir  = normalize(vec3(-0.56, 0.68,  0.47));
            fillDir = normalize(vec3( 0.76, 0.48,  0.44));
            rimDir  = normalize(vec3( 0.16, 0.42, -0.89));
            keyCol  = vec3(2.80);
            fillCol = vec3(0.74);
            rimCol  = vec3(1.12);
        } else if (uLightMode == 2) {
            keyDir  = normalize(vec3(-0.92, 0.20,  0.34));
            fillDir = normalize(vec3( 0.78, 0.34,  0.52));
            rimDir  = normalize(vec3( 0.16, 0.30, -0.94));
            keyCol  = vec3(3.35, 2.98, 2.48);
            fillCol = vec3(0.45, 0.60, 0.76);
            rimCol  = vec3(1.08, 1.15, 1.25);
        } else if (uLightMode == 3) {
            keyDir  = normalize(vec3( 0.08, 0.34, -0.94));
            fillDir = normalize(vec3(-0.52, 0.56,  0.64));
            rimDir  = normalize(vec3(-0.38, 0.36, -0.85));
            keyCol  = vec3(3.85, 3.55, 2.98);
            fillCol = vec3(0.54, 0.74, 0.94);
            rimCol  = vec3(1.90, 1.64, 1.22);
        } else {
            keyDir  = normalize(vec3(-0.56, 0.68,  0.47));
            fillDir = normalize(vec3( 0.76, 0.48,  0.44));
            rimDir  = normalize(vec3( 0.16, 0.42, -0.89));
            keyCol  = vec3(3.05, 2.88, 2.58);
            fillCol = vec3(0.58, 0.82, 1.02);
            rimCol  = vec3(1.35, 1.30, 1.20);
        }

        float sh = calcSoftShadow(p + N * 0.010, keyDir, 3.0, 12.0);
        float ao = calcAO(p, N);

        vec3 lit = vec3(0.0);
        lit += shadeLight(N, V, keyDir,  keyCol * mix(0.14, 1.0, sh), albedo, rough, F0, sssAmt, sssTint, clearcoat, ccRough);
        lit += shadeLight(N, V, fillDir, fillCol * ao, albedo, rough, F0, sssAmt * 0.45, sssTint, clearcoat * 0.5, ccRough);
        lit += shadeLight(N, V, rimDir,  rimCol * (0.45 + 0.55 * ao), albedo, rough, F0, sssAmt * 1.10, sssTint, clearcoat, ccRough);

        vec3 R = reflect(-V, N);
        vec3 envDiff = evalEnv(N, uLightMode);
        vec3 envSpec = evalEnv(R, uLightMode);
        vec3 Fv = F_Schlick(max(dot(N, V), 0.0), F0);
        lit += (1.0 - Fv) * albedo * envDiff * 0.40 * ao;
        lit += Fv * envSpec * (1.0 - rough * 0.78) * 0.45 * ao;

        float fog = 1.0 - exp(-0.022 * t * t);
        col = mix(lit, evalEnv(rd, uLightMode) * 0.80, clamp(fog, 0.0, 0.86));
    }
    return col;
}

void main() {
    float minRes = min(uResolution.x, uResolution.y);
    vec2 baseUv = (gl_FragCoord.xy - 0.5 * uResolution) / minRes;
    float px = 1.0 / minRes;

    vec3 col = 0.5 * (
        renderSample(baseUv + vec2(-0.28, -0.18) * px) +
        renderSample(baseUv + vec2( 0.28,  0.18) * px)
    );

    col *= 1.04;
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
