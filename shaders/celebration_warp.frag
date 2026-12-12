#version 460 core
#include <flutter/runtime_effect.glsl>

// Whole-image screen-warp celebration shader sampling the captured game screen.
// Uniforms:
// 0, 1: uSize (width, height in logical pixels)
// 2:    uTime (normalized 0.0 -> 1.0)
// 3:    uSeed (per-trigger variation seed)
// 4:    uMode:
//         0.0 = Shockwave Blast (refractive blast ring + RGB chromatic split + impact flash)
//         1.0 = Vortex Spin (whole-screen 360° elastic swirl + prismatic dispersion + speed streaks)
//         2.0 = Liquid Melt (organic dripping columns with molten rainbow rim revealing live game behind)
//         3.0 = Prism Ripple (faceted liquid-crystal rainbow waves + caustic diamond sparkles)
uniform vec2 uSize;
uniform float uTime;
uniform float uSeed;
uniform float uMode;
uniform sampler2D uTexture;

out vec4 fragColor;

const float PI = 3.14159265359;
const float TAU = 6.28318530718;

float hash11(float p) {
  p = fract(p * 0.1031);
  p *= p + 33.33;
  p *= p + p;
  return fract(p);
}

vec3 hsv2rgb(vec3 c) {
  vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
  return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 sampleRGBSplit(vec2 uv, vec2 offset) {
  vec2 uvR = clamp(uv + offset, vec2(0.001), vec2(0.999));
  vec2 uvG = clamp(uv, vec2(0.001), vec2(0.999));
  vec2 uvB = clamp(uv - offset, vec2(0.001), vec2(0.999));
  float r = texture(uTexture, uvR).r;
  float g = texture(uTexture, uvG).g;
  float b = texture(uTexture, uvB).b;
  return vec3(r, g, b);
}

// ============================================================================
// MODE 0: SHOCKWAVE BLAST (pairs with live whole-screen camera shake)
// Only masks around the expanding refractive shockwave wavefronts so the live
// game remains responsive inside and outside the waves!
// ============================================================================
vec4 renderShockwave(vec2 uv, float aspect, float t, float seed) {
  vec2 center = vec2(0.5 + (hash11(seed * 3.7) - 0.5) * 0.16, 0.46 + (hash11(seed * 7.1) - 0.5) * 0.14);
  vec2 delta = (uv - center) * vec2(aspect, 1.0);
  float dist = length(delta);
  vec2 dir = dist > 0.0001 ? (delta / dist) : vec2(1.0, 0.0);

  // Two concentric shockwaves (primary + snappy aftershock)
  float maxR = length(vec2(aspect * 0.65, 0.65));
  float r1 = t * maxR * 1.45;
  float r2 = max(t - 0.14, 0.0) * maxR * 1.35;

  float w1 = exp(-pow((dist - r1) / 0.085, 2.0)) * (1.0 - smoothstep(0.65, 0.96, t));
  float w2 = exp(-pow((dist - r2) / 0.065, 2.0)) * smoothstep(0.14, 0.22, t) * (1.0 - smoothstep(0.75, 1.0, t));
  float wave = clamp(w1 + w2 * 0.72, 0.0, 1.0);

  // Refractive displacement along radial direction
  float dispAmt = (w1 * sin((dist - r1) * 42.0) * 0.048 + w2 * sin((dist - r2) * 52.0) * 0.032);
  vec2 warpedUv = uv - (dir / vec2(aspect, 1.0)) * dispAmt;

  // Vivid RGB chromatic aberration split across the shockwave crest
  vec2 chromaOffset = (dir / vec2(aspect, 1.0)) * (wave * 0.022);
  vec3 warpedCol = sampleRGBSplit(warpedUv, chromaOffset);

  // Prismatic plasma rim highlight along the shockwave edge
  float hue = fract(atan(dir.y, dir.x) / TAU + t * 0.9 + seed * 0.23);
  vec3 rimCol = hsv2rgb(vec3(hue, 0.85, 1.0));
  float rimSharp = exp(-abs(dist - r1) * 48.0) * (1.0 - smoothstep(0.55, 0.95, t))
                 + exp(-abs(dist - r2) * 58.0) * smoothstep(0.14, 0.22, t) * (1.0 - smoothstep(0.7, 1.0, t)) * 0.7;

  // Initial golden impact flash at epicenter
  float flash = exp(-t * 11.0) * exp(-dist * 3.8);
  vec3 finalRgb = warpedCol + rimCol * rimSharp * 0.85 + vec3(1.0, 0.95, 0.75) * flash * 0.9;

  // Reveal live game smoothly everywhere outside the active shockwave band
  float maskAlpha = clamp(wave * 1.35 + rimSharp * 0.9 + flash * 0.8, 0.0, 1.0);
  return vec4(finalRgb * maskAlpha, maskAlpha);
}

// ============================================================================
// MODE 1: VORTEX SPIN
// Full-screen elastic 360-degree whirlpool spin + zoom bounce + rainbow streaks
// ============================================================================
vec4 renderVortexSpin(vec2 uv, float aspect, float t, float seed) {
  // Smooth bell envelope with snappy twist and elastic settle back to 0
  float env = sin(t * PI);
  float spinEnv = pow(max(env, 0.0), 1.15);
  float dir = mod(floor(seed), 2.0) < 0.5 ? 1.0 : -1.0;

  vec2 centered = (uv - 0.5) * vec2(aspect, 1.0);
  float dist = length(centered);

  // Full 360-degree smooth rotation PLUS organic radial whirlpool twist!
  float smoothT = t * t * (3.0 - 2.0 * t);
  float wholeSpin = smoothT * TAU * dir;
  float swirlTwist = spinEnv * 3.4 * exp(-dist * 1.45) * dir;
  float angle = wholeSpin + swirlTwist;

  // Elastic zoom-in punch during peak spin so corners stay lushly filled
  float zoom = 1.0 - 0.24 * spinEnv + 0.06 * sin(t * PI * 3.0) * env;
  float ca = cos(angle);
  float sa = sin(angle);
  vec2 rotated = mat2(ca, -sa, sa, ca) * (centered * zoom);
  vec2 warpedUv = rotated / vec2(aspect, 1.0) + 0.5;

  // Mirror-fold cleanly if corners peek outside [0,1] during 45° rotation
  vec2 foldedUv = abs(mod(warpedUv + 1.0, 2.0) - 1.0);

  // Radial prismatic chromatic dispersion during peak spin
  vec2 radDir = dist > 0.0001 ? (centered / dist) : vec2(1.0, 0.0);
  vec2 chroma = (radDir / vec2(aspect, 1.0)) * (spinEnv * 0.018 * (0.35 + dist));
  vec3 col = sampleRGBSplit(foldedUv, chroma);

  // Glowing speed-lines / stardust spiral rings around the vortex
  float theta = atan(centered.y, centered.x) - t * 6.0 * dir + dist * 6.0 * dir;
  float rays = pow(max(0.5 + 0.5 * sin(theta * 14.0), 0.0001), 7.0);
  float ringMask = smoothstep(0.18, 0.65, dist) * spinEnv;
  vec3 streakCol = hsv2rgb(vec3(fract(theta / TAU + t * 0.8), 0.82, 1.0));
  col += streakCol * rays * ringMask * 0.52;

  // Subtle bright sparkle core at vortex center
  float coreGlow = exp(-dist * 7.5) * spinEnv * 0.45;
  col += vec3(1.0, 0.96, 0.82) * coreGlow;

  // Clean fade-in / fade-out at extreme endpoints so there is zero frame pop
  float edgeAlpha = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.94, 1.0, t));
  return vec4(col * edgeAlpha, edgeAlpha);
}

// ============================================================================
// MODE 2: LIQUID MELT
// Classic whole-screen vertical column melt upgraded with glossy undulating
// liquid distortion and a glowing molten rainbow drip edge, revealing the
// live game underneath from top to bottom as the sheet melts off!
// ============================================================================
vec4 renderLiquidMelt(vec2 uv, float aspect, float t, float seed) {
  float x = uv.x;

  // Multi-frequency organic drip profile across columns (smooth + chunky drips)
  float colBucket = floor(x * 34.0) / 34.0;
  float colRand = hash11(colBucket * 43.1 + seed * 11.7);
  float wave1 = sin(x * 19.0 + seed * 3.1) * 0.11;
  float wave2 = sin(x * 41.0 - seed * 5.7) * 0.055;
  float wave3 = sin(x * 89.0 + seed * 9.3) * 0.025;

  // Each column starts melting at a slightly staggered delay for liquid-curtain feel
  float delay = clamp(colRand * 0.20 + (wave1 + wave2 + wave3) * 0.65 + 0.14, 0.0, 0.34);
  float localT = clamp((t - delay) / max(1.0 - delay, 0.001), 0.0, 1.0);

  // Viscous ease-in acceleration (slow gooey stretch at first, then glides off!)
  float drop = pow(localT, 2.05) * 1.32;

  // Top edge of the melting sheet moves downward by `drop`
  float srcY = uv.y - drop;

  // Above the top edge of the melting sheet: transparent -> live game shines right through!
  if (srcY < 0.0) {
    // Soft cast shadow just above/below the tear line for tactile 3D liquid depth
    float shadowBand = exp(srcY * 32.0) * 0.24 * (1.0 - smoothstep(0.82, 1.0, t));
    return vec4(vec3(0.06, 0.03, 0.14) * shadowBand, shadowBand);
  }

  // Gooey horizontal wobble + slight vertical stretch near the melting top lip
  float nearLip = exp(-srcY * 14.0);
  float wobbleX = sin(uv.y * 26.0 - t * 14.0 + x * 18.0) * 0.011 * smoothstep(0.0, 0.22, localT);
  float stretchY = srcY - nearLip * 0.03 * smoothstep(0.0, 0.3, localT);

  vec2 sampleUv = clamp(vec2(uv.x + wobbleX, stretchY), vec2(0.001), vec2(0.999));
  vec3 col = sampleRGBSplit(sampleUv, vec2(nearLip * 0.008, 0.004 * nearLip));

  // Glossy molten rainbow specular highlight right along the dripping edge!
  float lipGlow = exp(-srcY * 42.0);
  float lipSpec = exp(-abs(srcY - 0.012) * 140.0);
  vec3 moltenRainbow = hsv2rgb(vec3(fract(x * 1.4 + t * 0.9 + seed * 0.17), 0.85, 1.0));
  col = mix(col, moltenRainbow, lipGlow * 0.55);
  col += vec3(1.0, 0.98, 0.92) * lipSpec * 0.72;

  // Fade out smoothly near the very end so no residual sliver pops
  float fadeOut = 1.0 - smoothstep(0.88, 1.0, t);
  // Crisp antialiased top lip edge
  float edgeAA = smoothstep(0.0, 0.008, srcY);
  float alpha = edgeAA * fadeOut;

  return vec4(col * alpha, alpha);
}

// ============================================================================
// MODE 3: PRISM RIPPLE / SUPERNOVA
// Faceted liquid-crystal waves + prismatic rainbow dispersion + diamond shimmer
// ============================================================================
vec4 renderPrismRipple(vec2 uv, float aspect, float t, float seed) {
  float env = sin(t * PI);
  vec2 centered = (uv - 0.5) * vec2(aspect, 1.0);
  float dist = length(centered);
  float ang = atan(centered.y, centered.x);

  // Expanding diamond-faceted concentric crystal ripples
  float facets = 6.0 + floor(mod(seed, 3.0)) * 2.0;
  float facetWave = cos(ang * facets + t * 3.0) * 0.035;
  float ripplePhase = (dist + facetWave) * 26.0 - t * 18.0;
  float ripple = sin(ripplePhase) * env * exp(-dist * 1.15);

  vec2 radialDir = dist > 0.0001 ? (centered / dist) : vec2(1.0, 0.0);
  vec2 tangDir = vec2(-radialDir.y, radialDir.x);

  vec2 disp = (radialDir * ripple * 0.032 + tangDir * cos(ripplePhase) * env * 0.014) / vec2(aspect, 1.0);
  vec2 sampleUv = clamp(uv + disp, vec2(0.001), vec2(0.999));

  // Vivid prismatic RGB separation following the faceted waves
  vec2 chroma = (radialDir / vec2(aspect, 1.0)) * (0.014 * env * (0.4 + abs(ripple)));
  vec3 col = sampleRGBSplit(sampleUv, chroma);

  // Iridescent rainbow caustic bands shimmering over the glass ripples
  float caustic = pow(max(0.5 + 0.5 * sin(ripplePhase * 1.5 + ang * 2.0), 0.0001), 6.0) * env;
  vec3 prismCol = hsv2rgb(vec3(fract(dist * 1.8 - t * 1.1 + ang / TAU), 0.78, 1.0));
  col += prismCol * caustic * 0.55;

  // Golden supernova rays radiating from the center
  float rays = pow(max(abs(cos(ang * facets * 0.5 - t * 2.4)), 0.0001), 16.0);
  float rayMask = exp(-dist * 2.4) * env;
  col += vec3(1.0, 0.92, 0.62) * rays * rayMask * 0.65;

  float alpha = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.92, 1.0, t));
  return vec4(col * alpha, alpha);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  float aspect = uSize.x / max(uSize.y, 1.0);
  float t = clamp(uTime, 0.0, 1.0);

  if (uMode < 0.5) {
    fragColor = renderShockwave(uv, aspect, t, uSeed);
  } else if (uMode < 1.5) {
    fragColor = renderVortexSpin(uv, aspect, t, uSeed);
  } else if (uMode < 2.5) {
    fragColor = renderLiquidMelt(uv, aspect, t, uSeed);
  } else {
    fragColor = renderPrismRipple(uv, aspect, t, uSeed);
  }
}
