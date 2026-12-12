#version 460 core
#include <flutter/runtime_effect.glsl>

// Uniforms:
// 0, 1: uSize (width, height in logical pixels)
// 2:    uTime (normalized 0.0 -> 1.0 over celebration duration)
// 3:    uSeed (per-trigger variation seed)
// 4:    uMode (0.0 = Fireworks Grand Finale, 1.0 = Sparkles & Lens Flares)
uniform vec2 uSize;
uniform float uTime;
uniform float uSeed;
uniform float uMode;

out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;

float hash11(float p) {
  p = fract(p * 0.1031);
  p *= p + 33.33;
  p *= p + p;
  return fract(p);
}

vec2 hash21(float p) {
  vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973));
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 hsv2rgb(vec3 c) {
  vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
  return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// ============================================================================
// MODE 0: FIREWORKS GRAND FINALE
// Multi-shell rockets with launch trails, radial chrysanthemum/ring bursts,
// twinkling crackle sparks, warm sky flash, and twilight contrast backdrop.
// ============================================================================
vec4 renderFireworks(vec2 uv, float aspect, float t, float seed) {
  vec2 p = (uv - 0.5) * vec2(aspect, 1.0);

  // Subtle twilight sky backdrop so fireworks blaze vividly on BOTH light and dark games
  float skyEnv = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.76, 1.0, t));
  float radial = length(p);
  float backdropAlpha = skyEnv * mix(0.32, 0.52, clamp(radial * 0.9, 0.0, 1.0));
  vec3 backdropCol = vec3(0.04, 0.05, 0.13);

  vec3 accum = vec3(0.0);
  float glowAlpha = 0.0;

  // 5 staggered firework shells
  for (int s = 0; s < 5; s++) {
    float fs = float(s);
    float shellSeed = seed * 17.3 + fs * 13.7 + 1.1;
    vec2 rnd = hash21(shellSeed);

    float launchStart = fs * 0.11;
    float burstTime = launchStart + 0.16;
    float localT = t - burstTime;

    // Shell target position in aspect-corrected coordinates
    float targetX = (mix(-0.34, 0.34, rnd.x) + (fs - 2.0) * 0.055) * aspect;
    float targetY = mix(-0.28, 0.08, rnd.y);
    vec2 center = vec2(targetX, targetY);
    vec2 launchPos = vec2(targetX * 0.85, 0.55);

    // Vibrant shell palette (gold, coral-pink, electric cyan, emerald, violet-gold)
    float hueBase = fract(0.07 + fs * 0.19 + hash11(seed * 3.1) * 0.4);
    vec3 primaryCol = hsv2rgb(vec3(hueBase, 0.88, 1.0));
    vec3 secondaryCol = hsv2rgb(vec3(fract(hueBase + 0.14), 0.72, 1.0));

    // Phase 1: Rising rocket streak before detonation
    if (t >= launchStart && t < burstTime) {
      float u = clamp((t - launchStart) / max(burstTime - launchStart, 0.001), 0.0, 1.0);
      float easeU = 1.0 - (1.0 - u) * (1.0 - u);
      vec2 rocketPos = mix(launchPos, center, easeU);
      vec2 prevPos = mix(launchPos, center, max(easeU - 0.18, 0.0));

      vec2 pa = p - prevPos;
      vec2 ba = rocketPos - prevPos;
      float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
      float dLine = length(pa - ba * h);
      float streak = exp(-dLine * 165.0) * h;
      float head = exp(-length(p - rocketPos) * 58.0);
      vec3 rCol = mix(vec3(1.0, 0.72, 0.25), vec3(1.0, 0.98, 0.9), head);
      accum += rCol * (streak * 1.1 + head * 1.6);
      glowAlpha = max(glowAlpha, clamp(streak * 0.8 + head, 0.0, 1.0));
    }

    // Phase 2: Detonation & cascading sparks
    if (localT >= 0.0 && localT < 0.74) {
      float bt = localT / 0.74;
      float burstFade = pow(max(1.0 - bt, 0.0), 1.45);
      float expand = 1.0 - pow(max(1.0 - bt, 0.0), 3.2);
      float gravity = 0.22 * bt * bt;

      // Initial bright detonation flash + expanding halo
      float flashEnv = exp(-bt * 12.0);
      float dCenter = length(p - center);
      float flash = flashEnv * exp(-dCenter * 9.0) * 1.4;
      accum += mix(primaryCol, vec3(1.0), 0.6) * flash;
      glowAlpha = max(glowAlpha, clamp(flash * 0.7, 0.0, 1.0));

      // Subtle glowing shock ring on detonation
      float ringR = expand * 0.26;
      float ring = exp(-abs(dCenter - ringR) * 65.0) * exp(-bt * 4.5) * 0.75;
      accum += primaryCol * ring;

      // 20 glowing radial sparks per shell (two concentric layers for lush depth)
      for (int k = 0; k < 20; k++) {
        float fk = float(k);
        float layer = mod(fk, 2.0);
        float angle = (fk / 20.0) * TAU + hash11(shellSeed + fk * 7.1) * 0.24;
        float speed = mix(0.20, 0.34, hash11(shellSeed + fk * 3.7)) * mix(1.0, 0.62, layer);

        vec2 vel = vec2(cos(angle), sin(angle)) * speed;
        vec2 sparkPos = center + vel * expand + vec2(0.0, gravity);

        // Glowing trailing tail behind each spark
        float prevExpand = 1.0 - pow(max(1.0 - max(bt - 0.075, 0.0), 0.0), 3.2);
        float prevGrav = 0.22 * max(bt - 0.075, 0.0) * max(bt - 0.075, 0.0);
        vec2 tailPos = center + vel * prevExpand + vec2(0.0, prevGrav);

        vec2 pa = p - tailPos;
        vec2 ba = sparkPos - tailPos;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
        float dSeg = length(pa - ba * h);
        float dHead = length(p - sparkPos);

        // Twinkling crackle near end of life
        float twinkle = 0.68 + 0.32 * sin(bt * 42.0 + fk * 5.7 + fs * 9.0);
        float crackle = bt > 0.45 ? (0.55 + 0.45 * sin(bt * 85.0 + fk * 13.0)) : 1.0;

        float trail = exp(-dSeg * 145.0) * h * 0.95;
        float dotCore = exp(-dHead * 115.0) * 1.45;
        float dotHalo = exp(-dHead * 32.0) * 0.28;

        vec3 sCol = mix(primaryCol, secondaryCol, layer);
        vec3 hotCol = mix(sCol, vec3(1.0, 0.98, 0.92), clamp(dotCore * 0.65, 0.0, 1.0));

        float intensity = (trail + dotCore + dotHalo) * burstFade * twinkle * crackle;
        accum += hotCol * intensity;
        glowAlpha = max(glowAlpha, clamp(intensity * 0.85, 0.0, 1.0));
      }
    }
  }

  // Tone-map bright peaks cleanly so colors stay vivid instead of clipping flat
  vec3 finalFire = accum / (1.0 + accum * 0.38);
  vec3 premulBackdrop = backdropCol * backdropAlpha;
  // Blend bright fireworks over the subtle twilight veil (emissive boost preserved)
  float outA = clamp(max(backdropAlpha, glowAlpha), 0.0, 1.0);
  vec3 outRgb = premulBackdrop * (1.0 - clamp(glowAlpha * 0.7, 0.0, 1.0)) + finalFire;
  return vec4(outRgb, outA);
}

// ============================================================================
// MODE 1: SPARKLES & ANAMORPHIC LENS FLARES
// Sweeping golden/prismatic anamorphic streaks, hexagonal optical bokeh ghosts,
// rotating 8-point diffraction starbursts, and diamond twinkling sparkles.
// ============================================================================
float hexDist(vec2 p) {
  p = abs(p);
  return max(dot(p, normalize(vec2(1.0, 1.73205))), p.x);
}

vec4 renderLensFlares(vec2 uv, float aspect, float t, float seed) {
  vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
  float env = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.74, 1.0, t));
  float sweep = smoothstep(0.0, 1.0, t);

  // Subtle warm jewel-toned vignette so flares shimmer clearly even on white screens
  float vig = smoothstep(0.15, 0.95, length(p)) * env * 0.24;
  vec3 vigCol = vec3(0.08, 0.05, 0.18);

  // Primary sweeping light source orbiting gracefully across the frame
  float dir = mod(floor(seed), 2.0) < 0.5 ? 1.0 : -1.0;
  vec2 sun = vec2(
    mix(-0.48, 0.48, sweep) * aspect * dir,
    sin(sweep * PI) * -0.16 + (hash11(seed * 5.3) - 0.5) * 0.14
  );
  vec2 dSun = p - sun;
  float rSun = length(dSun);

  vec3 col = vec3(0.0);
  float alphaMask = vig;

  // 1. Central radiant solar core + rainbow chromatic halo ring
  float core = exp(-rSun * 14.0) * 1.35 + exp(-rSun * 4.5) * 0.45;
  col += mix(vec3(1.0, 0.84, 0.35), vec3(1.0, 0.99, 0.95), exp(-rSun * 22.0)) * core;
  alphaMask = max(alphaMask, clamp(core * 0.65, 0.0, 0.85));

  // Prismatic diffraction halo ring around the light source
  float haloR = 0.19 + 0.06 * sin(t * PI);
  float hR = exp(-abs(rSun - (haloR + 0.012)) * 55.0);
  float hG = exp(-abs(rSun - haloR) * 55.0);
  float hB = exp(-abs(rSun - (haloR - 0.012)) * 55.0);
  vec3 haloRgb = vec3(hR * 1.0, hG * 0.85, hB * 1.0) * 0.65;
  col += haloRgb;
  alphaMask = max(alphaMask, clamp(max(hR, max(hG, hB)) * 0.45, 0.0, 0.7));

  // 2. Sweeping horizontal anamorphic lens flare streak (gold + cyan/magenta prism)
  float anamorphicY = exp(-abs(dSun.y) * 55.0) * exp(-abs(dSun.x) * 1.6);
  float anamorphicWide = exp(-abs(dSun.y) * 18.0) * exp(-abs(dSun.x) * 2.2) * 0.45;
  vec3 anamorphicCol = mix(vec3(0.25, 0.88, 1.0), vec3(1.0, 0.75, 0.25), exp(-abs(dSun.x) * 3.5));
  col += anamorphicCol * (anamorphicY * 1.15 + anamorphicWide);
  alphaMask = max(alphaMask, clamp((anamorphicY + anamorphicWide) * 0.65, 0.0, 0.85));

  // 3. Rotating 8-point diffraction starburst rays
  float ang = atan(dSun.y, dSun.x) + t * 1.8 * dir;
  float rays4 = pow(max(abs(cos(ang * 2.0)), 0.0001), 24.0);
  float rays8 = pow(max(abs(cos(ang * 4.0 + 0.4)), 0.0001), 32.0);
  float starburst = (rays4 * 1.1 + rays8 * 0.75) * exp(-rSun * 4.2);
  col += vec3(1.0, 0.92, 0.55) * starburst;
  alphaMask = max(alphaMask, clamp(starburst * 0.75, 0.0, 0.85));

  // 4. Optical hexagonal lens-flare ghosts aligned opposite the sun across screen center
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
    float axisT = mix(-1.25, 0.55, fi / 5.0);
    vec2 ghostPos = sun * axisT;
    float ghostSize = mix(0.032, 0.085, hash11(seed + fi * 11.3));
    float hd = hexDist(p - ghostPos);
    float hexFill = smoothstep(ghostSize, ghostSize * 0.55, hd) * 0.34;
    float hexRim = exp(-abs(hd - ghostSize * 0.88) * 120.0) * 0.55;
    vec3 gCol = hsv2rgb(vec3(fract(0.52 + fi * 0.14 + t * 0.25), 0.78, 1.0));
    float gAmt = (hexFill + hexRim);
    col += gCol * gAmt;
    alphaMask = max(alphaMask, clamp(gAmt * 0.55, 0.0, 0.65));
  }

  // 5. Field of 22 twinkling diamond star sparkles across the whole screen
  for (int i = 0; i < 22; i++) {
    float fi = float(i);
    vec2 rnd = hash21(seed * 31.7 + fi * 19.3 + 2.7);
    vec2 sp = (rnd - 0.5) * vec2(aspect * 0.92, 0.88);
    // Gentle magical float upward
    sp.y -= t * mix(0.03, 0.09, hash11(fi * 4.1));

    float phase = hash11(seed * 7.1 + fi * 5.9);
    float life = sin(clamp((t - phase * 0.38) / 0.58, 0.0, 1.0) * PI);
    float pulse = pow(max(life, 0.0), 1.3) * (0.6 + 0.4 * sin(t * 28.0 + fi * 6.0));

    if (pulse > 0.01) {
      vec2 dp = p - sp;
      float rot = fi * 0.7 + t * 2.2;
      float cr = cos(rot);
      float sr = sin(rot);
      vec2 rp = vec2(cr * dp.x - sr * dp.y, sr * dp.x + cr * dp.y);

      float sz = mix(0.022, 0.048, hash11(fi * 8.3 + seed));
      // Crisp 4-point diamond glint
      float spikeX = exp(-abs(rp.x) / (sz * 0.09)) * exp(-abs(rp.y) / (sz * 1.15));
      float spikeY = exp(-abs(rp.y) / (sz * 0.09)) * exp(-abs(rp.x) / (sz * 1.15));
      float dotC = exp(-length(dp) / (sz * 0.24));
      float star = (spikeX + spikeY) * 0.95 + dotC * 1.2;

      vec3 sCol = hsv2rgb(vec3(fract(0.08 + fi * 0.13 + seed * 0.2), 0.65, 1.0));
      vec3 brightCol = mix(sCol, vec3(1.0, 0.99, 0.94), clamp(dotC * 0.75, 0.0, 1.0));

      float val = star * pulse;
      col += brightCol * val;
      alphaMask = max(alphaMask, clamp(val * 0.72, 0.0, 0.9));
    }
  }

  col *= env;
  vec3 toneMapped = col / (1.0 + col * 0.32);
  float outA = clamp(alphaMask * env, 0.0, 1.0);
  vec3 outRgb = vigCol * vig * (1.0 - clamp(outA * 0.6, 0.0, 1.0)) + toneMapped;
  return vec4(outRgb, outA);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  float aspect = uSize.x / max(uSize.y, 1.0);
  float t = clamp(uTime, 0.0, 1.0);

  if (uMode < 0.5) {
    fragColor = renderFireworks(uv, aspect, t, uSeed);
  } else {
    fragColor = renderLensFlares(uv, aspect, t, uSeed);
  }
}
