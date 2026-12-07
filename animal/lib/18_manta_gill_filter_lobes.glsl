#version 300 es
// Manta gill filter lobes (Mobulid ricochet cross-flow filtration apparatus)
// Standalone procedural GLSL ES 3.00 study of paired curved cartilaginous branchial
// gill arches carrying dense Venetian-blind arrays of dark melanistic wing-profiled
// filter lobes (each with a thickened leading keel, concave vortex scoop channel,
// stepped transverse vane ribs, and fringed terminal papillae), recessed deep-crimson
// respiratory lamellae beneath, and golden micro-plankton motes ricocheting across
// the angled filtration slots in a seamless 3.0s loop.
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
const float MAT_CHAMBER  = 0.0; // Deep recessed oceanic buccal chamber
const float MAT_ARCH     = 1.0; // Cartilaginous branchial gill arch bar
const float MAT_LOBE     = 2.0; // Translucent smoked-pearl & charcoal filter lobe vane
const float MAT_RIB      = 3.0; // Dark melanistic leading-edge keel & rim
const float MAT_FILAMENT = 4.0; // Recessed deep burgundy-crimson respiratory filaments
const float MAT_PLANKTON = 5.0; // Golden-amber ricocheting micro-plankton motes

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
    for (int i = 0; i < 3; i++) {
        v += a * noise3(p);
        p = p * 2.04 + vec3(7.3, 15.1, 11.9);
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
// Branchial Arch Geometry & Respiratory Pumping Kinematics (3.0s seamless loop)
// Dense Venetian-blind pitch (0.102) creates authentic narrow hydrodynamic vortex slots!
// -----------------------------------------------------------------------------
const float LOBE_PITCH = 0.102;

float gillPhase() {
    return fract(uTime / 3.0);
}

float archCurveZ(float x, float archSide) {
    float ph = gillPhase();
    float openAmt = clamp(uOpen, 0.0, 1.0);
    float breath = 0.022 * sin(TAU * ph);
    float halfGap = 0.36 + 0.095 * openAmt + breath;
    return archSide * halfGap + 0.10 * cos(x * 1.15);
}

float archCurveY(float x) {
    float ph = gillPhase();
    return 0.22 + 0.050 * cos(x * 1.08) + 0.015 * sin(TAU * ph - x * 1.5);
}

// -----------------------------------------------------------------------------
// Single Wing-Profiled Mobulid Filter Lobe SDF
// Dense, overlapping curved leaf-shaped hydrofoil vanes angled obliquely into the
// incoming buccal current so vortex shedding bounces plankton above the narrow slots!
// -----------------------------------------------------------------------------
vec3 sdFilterLobe(vec3 p, float idx, float archSide) {
    float ph = gillPhase();
    float x0 = idx * LOBE_PITCH;
    float z0 = archCurveZ(x0, archSide);
    float y0 = archCurveY(x0);
    vec3 root = vec3(x0, y0, z0);

    vec3 bCenter = root + vec3(0.03, 0.13, -archSide * 0.15);
    float bDist = length(p - bCenter) - 0.28;
    if (bDist > 0.08) {
        return vec3(bDist, MAT_LOBE, 0.0);
    }

    vec3 q = p - root;
    // Mirror inward from each arch so paired filter-pad arrays sweep gracefully toward z = 0
    q.z *= -archSide;

    // Oblique Venetian-blind hydrofoil pitch (~38 deg) + traveling hydraulic flutter wave!
    float flutter = 0.085 * sin(TAU * ph - idx * 0.45 + archSide * 0.5);
    float pitchAng = 0.64 + flutter;
    q.xy = rot2(-pitchAng) * q.xy;
    // Upward hydrodynamic cant into the buccal water stream
    q.yz = rot2(0.36) * q.yz;

    float spanLen = 0.32;
    float u = clamp(q.z / spanLen, 0.0, 1.0);

    // Classic asymmetric mobulid leaf/wing contour: slender base stem flaring into a
    // wide curved airfoil paddle with a subtly hooked terminal lobe!
    float chordEnv = sin(pow(clamp(u, 0.001, 0.999), 0.66) * PI);
    float chordW = 0.014 + 0.056 * chordEnv;
    float sweepX = -0.026 * u * u + 0.016 * sin(u * PI);
    float cx = q.x - sweepX;
    float cNorm = clamp(cx / max(chordW, 0.01), -1.3, 1.3);

    // Pronounced concave hydrodynamic vortex scoop channel along the face of each lobe!
    float camberY = 0.026 * (1.0 - cNorm * cNorm) - 0.014 * cNorm + 0.022 * sin(u * PI * 0.85);
    float thick = mix(0.0095, 0.0038, smoothstep(0.0, 0.95, u)) * (0.60 + 0.55 * max(0.0, 1.0 - cNorm * cNorm));

    // Stepped parallel transverse hydrodynamic micro-ridges across each lobe vane
    float vaneRibs = 0.0018 * sin(u * 46.0 - cNorm * 7.0) * smoothstep(0.08, 0.90, u);

    // Delicate scalloped terminal filtering papillae / denticles fringing the curved lobe margin!
    float dentAng = atan(cx, max(q.z - 0.04, 0.01));
    float papillae = 0.0072 * pow(0.5 + 0.5 * cos(dentAng * 28.0 + u * 20.0), 3.0)
                   * smoothstep(0.38, 0.96, u);

    float dChord = abs(cx) - (chordW + papillae);
    float dSpan  = max(-q.z, q.z - (spanLen + papillae * 0.8));
    vec2 leafUV  = vec2(cx / max(chordW + papillae, 0.01), (q.z - spanLen * 0.50) / (spanLen * 0.52 + papillae * 0.5));
    float dLeafPlan = (length(leafUV) - 1.0) * 0.068;
    float dPlan = smax(dLeafPlan, max(dChord * 0.75, dSpan), 0.010);

    float dVane = smax(dPlan, abs(q.y - (camberY + vaneRibs)) - thick, 0.005);

    // Thickened dark melanistic leading-edge structural keel rib framing the front curve!
    vec3 r0 = vec3(-0.008,  0.005, 0.000);
    vec3 r1 = vec3(-0.036,  0.020, spanLen * 0.42);
    vec3 r2 = vec3(-0.038,  0.026, spanLen * 0.80);
    vec3 r3 = vec3(-0.012,  0.016, spanLen * 0.98);
    vec2 k0 = sdCapsuleT(q, r0, r1, 0.0105, 0.0088);
    vec2 k1 = sdCapsuleT(q, r1, r2, 0.0088, 0.0068);
    vec2 k2 = sdCapsuleT(q, r2, r3, 0.0068, 0.0038);
    float dRib = smin(smin(k0.x, k1.x, 0.005), k2.x, 0.005);

    float dLobe = smin(dVane, dRib, 0.006);
    float matId = (dRib < dVane + 0.003) ? MAT_RIB : MAT_LOBE;
    // Aux: 0 at melanistic dark core/base -> 1 along thin translucent fringed trailing vane!
    float rimDark = smoothstep(0.75, 1.0, length(leafUV));
    float edgeTrans = clamp(u * 0.55 + smoothstep(-0.65, 0.85, cNorm) * 0.50 - rimDark * 0.25, 0.0, 1.0);
    float aux = (matId == MAT_RIB) ? u : edgeTrans;

    return vec3(dLobe * 0.84, matId, aux);
}

// -----------------------------------------------------------------------------
// Cartilaginous Branchial Gill Arches & Recessed Deep-Crimson Gill Filaments
// -----------------------------------------------------------------------------
vec3 sdArchesAndFilaments(vec3 p) {
    float dBest = 1e5;
    float matBest = MAT_ARCH;
    float auxBest = 0.0;

    for (int ai = 0; ai < 2; ai++) {
        float archSide = (ai == 0) ? -1.0 : 1.0;
        float az = archCurveZ(p.x, archSide);
        float ay = archCurveY(p.x);

        vec3 q = vec3(p.x, p.y - ay, p.z - az);
        // Sleek sculpted cartilaginous branchial arch strut
        vec2 eArch = vec2(q.z / 0.050, (q.y + 0.014) / 0.040);
        float dArch = (length(eArch) - 1.0) * 0.040;
        float segRidge = 0.0032 * cos(p.x * (TAU / LOBE_PITCH)) * smoothstep(-0.02, 0.03, q.y);
        dArch -= segRidge;
        dArch = smax(dArch, abs(p.x) - 1.65, 0.05);

        if (dArch < dBest) {
            dBest = dArch;
            matBest = MAT_ARCH;
            auxBest = clamp((q.y + 0.05) / 0.10, 0.0, 1.0);
        }

        // Recessed delicate downstream respiratory gill filaments tucked cleanly UNDER
        // the cartilaginous arch on the outer/posterior side (subtle deep crimson lamellae!)
        vec3 qf = vec3(p.x, p.y - (ay - 0.056), (p.z - az) * archSide - 0.048);
        if (abs(qf.y) < 0.065 && abs(qf.z) < 0.095) {
            float dFilBase = sdEllipsoid(vec3(0.0, qf.y, qf.z), vec3(1.0, 0.028, 0.062));
            // Fine dense vascular lamellar comb
            float lamella = 0.0042 * sin(p.x * 165.0 + qf.z * 24.0);
            float dFil = max(dFilBase + lamella, abs(p.x) - 1.60);
            if (dFil < dBest) {
                dBest = dFil;
                matBest = MAT_FILAMENT;
                auxBest = 0.5 + 0.5 * sin(p.x * 165.0 + qf.z * 24.0);
            }
        }
    }

    return vec3(dBest * 0.88, matBest, auxBest);
}

// -----------------------------------------------------------------------------
// Ricocheting Golden Micro-Plankton Stream (Cross-Flow Non-Clogging Mechanism!)
// 12 delicate translucent amber copepod motes skimming & hopping ABOVE the tilted
// filter lobe slots without clogging — seamless 3.0s loop, zero cell clipping!
// -----------------------------------------------------------------------------
vec3 sdRicochetPlankton(vec3 p) {
    if (p.y < 0.28 || p.y > 0.64 || abs(p.z) > 0.36 || abs(p.x) > 1.45) {
        return vec3(1e5, MAT_PLANKTON, 0.0);
    }

    float ph = gillPhase();
    float dBest = 1e5;
    float auxBest = 0.0;

    for (int i = 0; i < 12; i++) {
        float fi = float(i);
        float uFlow = fract(ph + fi / 12.0 + 0.025 * sin(fi * 4.1));
        float px = mix(-1.26, 1.26, uFlow);

        float pz = 0.18 * sin(fi * 2.45 + 0.5) + 0.03 * cos(px * 2.4 + fi);
        // Cycloidal ricochet hops aligned directly with LOBE_PITCH vortex shedding!
        float hopPhase = fract(px / LOBE_PITCH + 0.30);
        float ricochetHop = 0.024 * abs(sin(hopPhase * PI));
        float py = archCurveY(px) + 0.155 + 0.032 * sin(fi * 2.1) + ricochetHop;

        vec3 dp = p - vec3(px, py, pz);
        if (dot(dp, dp) > 0.008) continue;

        float endFade = smoothstep(0.0, 0.08, uFlow) * smoothstep(1.0, 0.92, uFlow);
        if (endFade < 0.05) continue;

        float rScale = mix(0.010, 0.0135, fract(fi * 0.618));
        float dP = sdEllipsoid(dp, vec3(rScale * 1.45, rScale * 0.72, rScale * 0.85) * endFade);
        if (dP < dBest) {
            dBest = dP;
            auxBest = clamp(ricochetHop / 0.026, 0.0, 1.0);
        }
    }

    return vec3(dBest, MAT_PLANKTON, auxBest);
}

// -----------------------------------------------------------------------------
// Complete Manta Gill Filter Apparatus Hero SDF
// -----------------------------------------------------------------------------
vec3 mapHeroFull(vec3 p) {
    if (abs(p.x) > 1.80 || abs(p.z) > 0.80 || p.y > 0.70 || p.y < 0.02) {
        vec3 q = max(abs(p - vec3(0.0, 0.30, 0.0)) - vec3(1.68, 0.32, 0.66), 0.0);
        return vec3(length(q) + 0.04, MAT_ARCH, 0.0);
    }

    vec3 best = sdArchesAndFilaments(p);

    // Evaluate nearest 5 overlapping filter lobes per arch (center-first, zero clipping)
    float fEst = floor(p.x / LOBE_PITCH + 0.5);
    for (int ai = 0; ai < 2; ai++) {
        float archSide = (ai == 0) ? -1.0 : 1.0;
        float zArch = archCurveZ(p.x, archSide);
        if (archSide < 0.0 && p.z > zArch + 0.42) continue;
        if (archSide > 0.0 && p.z < zArch - 0.42) continue;

        for (int k = 0; k < 5; k++) {
            float off = (k == 0) ? 0.0 : ((k == 1) ? -1.0 : ((k == 2) ? 1.0 : ((k == 3) ? -2.0 : 2.0)));
            float idx = fEst + off;
            if (idx < -15.0 || idx > 15.0) continue;
            vec3 sl = sdFilterLobe(p, idx, archSide);
            if (sl.x < best.x) best = sl;
        }
    }

    vec3 plk = sdRicochetPlankton(p);
    if (plk.x < best.x) best = plk;

    return best;
}

float mapHero(vec3 p) {
    return mapHeroFull(p).x;
}

float mapFloor(vec3 p) {
    float h = -0.02 + 0.016 * cos(p.z * 2.4) + 0.007 * sin(p.x * 3.0 + p.z * 2.0);
    return (p.y - h) * 0.90;
}

float mapScene(vec3 p) {
    return min(mapFloor(p), mapHero(p));
}

// -----------------------------------------------------------------------------
// Unit-Weight Tetrahedral SDF Normals (Quilez)
// -----------------------------------------------------------------------------
vec3 calcNormalHero(vec3 p) {
    const float h = 0.00042;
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
    float t = 0.016;
    for (int i = 0; i < 46; i++) {
        float h = mapHero(ro + rd * t);
        res = min(res, k * h / t);
        t += max(h, 0.009);
        if (res < 0.01 || t > tMax) break;
    }
    return clamp(res, 0.0, 1.0);
}

float calcAO(vec3 p, vec3 n) {
    float occ = 0.0;
    float sca = 1.0;
    for (int i = 1; i <= 5; i++) {
        float h = 0.006 + 0.024 * float(i * i) / 25.0;
        float d = mapScene(p + n * h);
        occ += (h - d) * sca;
        sca *= 0.72;
    }
    return clamp(1.0 - 2.6 * occ, 0.14, 1.0);
}

// -----------------------------------------------------------------------------
// Deep Pelagic Marine-Anatomy Studio Lighting & PBR Shading
// -----------------------------------------------------------------------------
vec3 evalEnv(vec3 rd, int lightMode) {
    float y = clamp(rd.y, -1.0, 1.0);
    vec3 lowCol  = vec3(0.018, 0.036, 0.056);
    vec3 midCol  = vec3(0.042, 0.082, 0.118);
    vec3 highCol = vec3(0.095, 0.162, 0.215);

    if (lightMode == 1) {
        lowCol  = vec3(0.052);
        midCol  = vec3(0.115);
        highCol = vec3(0.205);
    } else if (lightMode == 2) {
        lowCol  = vec3(0.016, 0.030, 0.048);
        midCol  = vec3(0.036, 0.068, 0.098);
        highCol = vec3(0.080, 0.132, 0.175);
    } else if (lightMode == 3) {
        lowCol  = vec3(0.024, 0.050, 0.074);
        midCol  = vec3(0.064, 0.118, 0.158);
        highCol = vec3(0.138, 0.212, 0.262);
    }

    vec3 env = mix(lowCol, midCol, smoothstep(-0.25, 0.22, y));
    env = mix(env, highCol, smoothstep(0.20, 0.85, y));

    vec3 keyDir = (lightMode == 2) ? normalize(vec3(-0.92, 0.20,  0.34))
                : (lightMode == 3) ? normalize(vec3( 0.06, 0.34,  0.94))
                :                    normalize(vec3(-0.48, 0.72, -0.50));
    vec3 fillDir = normalize(vec3(0.75, 0.45, 0.48));
    vec3 rimDir  = normalize(vec3(0.18, 0.38, 0.91));

    vec3 keyTint  = (lightMode == 1) ? vec3(1.0) : vec3(0.96, 1.02, 1.06);
    vec3 fillTint = (lightMode == 1) ? vec3(0.84) : vec3(0.66, 0.88, 1.08);
    vec3 rimTint  = (lightMode == 1) ? vec3(0.96) : vec3(0.90, 1.02, 1.08);

    env += smoothstep(0.84, 0.97, dot(rd, keyDir))  * 0.88 * keyTint;
    env += smoothstep(0.76, 0.95, dot(rd, fillDir)) * 0.36 * fillTint;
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
        outCol += sssTint * sssAmt * (wrap * 0.42 + back * 0.90) * lightCol;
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
        // ~2.5x Macro looking obliquely down the dense Venetian-blind hydrofoil channel
        // of dark melanistic filter lobes, concave vortex scoops & fringed papillae!
        ro = vec3(-0.62, 0.72, -0.44);
        ta = vec3( 0.06, 0.34,  0.04);
        focal = 2.25;
    } else {
        // Hero oblique 3/4 view framing both branchial arches, dense overlapping wing-profiled
        // filter lobes, recessed crimson lamellae & ricocheting golden plankton motes!
        ro = vec3(-0.48, 1.24, -1.52);
        ta = vec3( 0.02, 0.28,  0.02);
        focal = 1.92;
    }

    vec3 cw = normalize(ta - ro);
    vec3 cu = normalize(cross(cw, vec3(0.0, 1.0, 0.0)));
    vec3 cv = cross(cu, cw);
    vec3 rd = normalize(cu * uv.x + cv * uv.y + cw * focal);

    float t = 0.0;
    float tPrev = 0.0;
    float tMax = 12.0;
    bool hit = false;

    for (int i = 0; i < 170; i++) {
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
        t += clamp(d * 0.54, 0.00018, 0.14);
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
        float matId = isFloor ? MAT_CHAMBER : hInfo.y;
        float aux   = isFloor ? 0.0 : hInfo.z;

        vec3 albedo = vec3(0.35);
        float rough = 0.45;
        vec3 F0 = vec3(0.042);
        float clearcoat = 0.0;
        float ccRough = 0.16;
        float sssAmt = 0.0;
        vec3 sssTint = vec3(0.0);

        if (matId == MAT_CHAMBER) {
            // Deep abyssal cerulean buccal floor with subtle marine caustic ripples
            float ph = gillPhase();
            float grain = fbm3(p * 6.5);
            float caustic = 0.5 + 0.5 * sin(p.x * 7.5 + sin(p.z * 5.2 + TAU * ph) * 1.4)
                          * cos(p.z * 6.8 - TAU * ph);
            float rad = smoothstep(3.6, 0.3, length(p.xz));
            vec3 baseCh = mix(vec3(0.020, 0.040, 0.058), vec3(0.050, 0.092, 0.122), rad);
            albedo = baseCh * (0.90 + 0.18 * grain) + vec3(0.015, 0.034, 0.044) * pow(caustic, 3.0) * rad;
            rough = 0.72;
            F0 = vec3(0.030);
        } else if (matId == MAT_ARCH) {
            // Translucent smoked-bone & cool slate cartilaginous branchial arch bar
            float gran = fbm3(p * 20.0);
            vec3 cartLow  = vec3(0.14, 0.15, 0.19);
            vec3 cartHigh = vec3(0.34, 0.33, 0.34);
            albedo = mix(cartLow, cartHigh, aux) * (0.90 + 0.18 * gran);
            rough = 0.42;
            F0 = vec3(0.040);
            clearcoat = 0.22;
            ccRough = 0.18;
            sssAmt = 0.16;
            sssTint = vec3(0.54, 0.50, 0.54);
        } else if (matId == MAT_LOBE) {
            // Authentic Mobula birostris filter lobe: smoked charcoal-slate & deep slate-plum
            // graduating into warm translucent bone-pearl along the thin fringed vane edge!
            float stria = noise3(p * 54.0);
            vec3 baseDark   = vec3(0.055, 0.060, 0.082);
            vec3 midSmoked  = vec3(0.19, 0.19, 0.23);
            vec3 edgePearl  = vec3(0.48, 0.45, 0.43);
            albedo = mix(baseDark, midSmoked, smoothstep(0.06, 0.55, aux));
            albedo = mix(albedo, edgePearl, smoothstep(0.52, 0.96, aux));
            albedo *= (0.88 + 0.20 * stria);
            rough = 0.36;
            F0 = vec3(0.044);
            clearcoat = 0.30;
            ccRough = 0.16;
            sssAmt = mix(0.10, 0.42, aux);
            sssTint = vec3(0.68, 0.64, 0.62);
        } else if (matId == MAT_RIB) {
            // Deep obsidian-charcoal melanistic leading-edge structural keel rib!
            float gran = noise3(p * 44.0);
            vec3 melanDark = vec3(0.035, 0.040, 0.056);
            vec3 melanTip  = vec3(0.15, 0.15, 0.19);
            albedo = mix(melanDark, melanTip, smoothstep(0.30, 0.95, aux)) * (0.90 + 0.18 * gran);
            rough = 0.28;
            F0 = vec3(0.050);
            clearcoat = 0.44;
            ccRough = 0.12;
            sssAmt = 0.08;
            sssTint = vec3(0.32, 0.28, 0.36);
        } else if (matId == MAT_FILAMENT) {
            // Deep recessed burgundy-wine vascular respiratory gill filaments (never bubblegum pink!)
            vec3 crimDark = vec3(0.12, 0.022, 0.036);
            vec3 crimTip  = vec3(0.32, 0.058, 0.078);
            albedo = mix(crimDark, crimTip, aux);
            rough = 0.42;
            F0 = vec3(0.040);
            clearcoat = 0.24;
            ccRough = 0.18;
            sssAmt = 0.28;
            sssTint = vec3(0.62, 0.12, 0.14);
        } else {
            // MAT_PLANKTON: Delicate glowing golden-amber copepod / micro-plankton motes!
            albedo = mix(vec3(0.74, 0.46, 0.14), vec3(0.96, 0.76, 0.34), aux);
            rough = 0.22;
            F0 = vec3(0.052);
            clearcoat = 0.42;
            ccRough = 0.10;
            sssAmt = 0.85;
            sssTint = vec3(1.00, 0.78, 0.32);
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
            keyDir  = normalize(vec3(-0.48, 0.72, -0.50));
            fillDir = normalize(vec3( 0.75, 0.45,  0.48));
            rimDir  = normalize(vec3( 0.18, 0.38,  0.91));
            keyCol  = vec3(2.80);
            fillCol = vec3(0.72);
            rimCol  = vec3(1.12);
        } else if (uLightMode == 2) {
            keyDir  = normalize(vec3(-0.92, 0.20,  0.34));
            fillDir = normalize(vec3( 0.76, 0.32, -0.56));
            rimDir  = normalize(vec3( 0.16, 0.30,  0.94));
            keyCol  = vec3(3.30, 3.12, 2.82);
            fillCol = vec3(0.42, 0.60, 0.78);
            rimCol  = vec3(1.06, 1.20, 1.30);
        } else if (uLightMode == 3) {
            // Backlit glowing translucent vane edges & narrow vortex slots!
            keyDir  = normalize(vec3( 0.06, 0.34,  0.94));
            fillDir = normalize(vec3(-0.54, 0.56, -0.62));
            rimDir  = normalize(vec3( 0.32, 0.40,  0.86));
            keyCol  = vec3(3.70, 3.80, 3.76);
            fillCol = vec3(0.50, 0.72, 0.92);
            rimCol  = vec3(1.80, 1.88, 1.84);
        } else {
            keyDir  = normalize(vec3(-0.48, 0.72, -0.50));
            fillDir = normalize(vec3( 0.75, 0.45,  0.48));
            rimDir  = normalize(vec3( 0.18, 0.38,  0.91));
            keyCol  = vec3(2.90, 3.00, 2.96);
            fillCol = vec3(0.56, 0.80, 1.02);
            rimCol  = vec3(1.36, 1.46, 1.54);
        }

        float sh = calcSoftShadow(p + N * 0.008, keyDir, 2.8, 13.0);
        float ao = calcAO(p, N);

        vec3 lit = vec3(0.0);
        lit += shadeLight(N, V, keyDir,  keyCol * mix(0.16, 1.0, sh), albedo, rough, F0, sssAmt, sssTint, clearcoat, ccRough);
        lit += shadeLight(N, V, fillDir, fillCol * ao, albedo, rough, F0, sssAmt * 0.45, sssTint, clearcoat * 0.5, ccRough);
        lit += shadeLight(N, V, rimDir,  rimCol * (0.45 + 0.55 * ao), albedo, rough, F0, sssAmt * 1.15, sssTint, clearcoat, ccRough);

        vec3 R = reflect(-V, N);
        vec3 envDiff = evalEnv(N, uLightMode);
        vec3 envSpec = evalEnv(R, uLightMode);
        vec3 Fv = F_Schlick(max(dot(N, V), 0.0), F0);
        lit += (1.0 - Fv) * albedo * envDiff * 0.40 * ao;
        lit += Fv * envSpec * (1.0 - rough * 0.72) * 0.48 * ao;

        float fog = 1.0 - exp(-0.025 * t * t);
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
