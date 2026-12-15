#version 460 core
#include <flutter/runtime_effect.glsl>

// Required by Flutter ImageFilter.shader: first uniform vec2 is set by Impeller
// to the exact physical pixel size of the ClipRRect backdrop texture.
uniform vec2 u_size;
// Corner radius in physical pixels (clamped to pill radius automatically)
uniform float u_radius;
// Optical refraction intensity (Figcraft refraction: 0.8)
uniform float u_refraction;
// RGB chromatic dispersion strength (Figcraft dispersion: 0.5)
uniform float u_dispersion;
// Subtle dark glass tint mix alpha
uniform float u_tint_alpha;
// Frosted blur radius in physical pixels (single-pass blur avoids Impeller compose offset!)
uniform float u_blur_px;

uniform sampler2D u_texture_input;

out vec4 frag_color;

float sdRoundedBox(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec2 toTexUV(vec2 fragPos) {
  vec2 uv = fragPos / max(u_size, vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return clamp(uv, vec2(0.015), vec2(0.985));
}

vec3 sampleSafe(vec2 fragPos, vec3 fallbackRgb) {
  vec4 s = texture(u_texture_input, toTexUV(fragPos));
  if (s.a <= 0.05) {
    return fallbackRgb;
  }
  vec3 unpremul = clamp(s.rgb / s.a, 0.0, 1.0);
  float trust = smoothstep(0.60, 0.98, s.a);
  return mix(fallbackRgb, unpremul, trust);
}

// Smooth 9-tap Gaussian-weighted frosted blur in one GPU pass (zero compose seam)
vec3 sampleFrosted(vec2 pos, float blurPx, vec3 fallbackRgb) {
  float b = clamp(blurPx, 0.0, 14.0);
  if (b < 0.5) {
    return sampleSafe(pos, fallbackRgb);
  }
  float d = b * 0.7071;
  vec3 acc = sampleSafe(pos, fallbackRgb) * 0.24;
  acc += sampleSafe(pos + vec2( b,  0.0), fallbackRgb) * 0.11;
  acc += sampleSafe(pos + vec2(-b,  0.0), fallbackRgb) * 0.11;
  acc += sampleSafe(pos + vec2(0.0,  b ), fallbackRgb) * 0.11;
  acc += sampleSafe(pos + vec2(0.0, -b ), fallbackRgb) * 0.11;
  acc += sampleSafe(pos + vec2( d,  d ), fallbackRgb) * 0.08;
  acc += sampleSafe(pos + vec2(-d,  d ), fallbackRgb) * 0.08;
  acc += sampleSafe(pos + vec2( d, -d ), fallbackRgb) * 0.08;
  acc += sampleSafe(pos + vec2(-d, -d ), fallbackRgb) * 0.08;
  return acc;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 halfSize = max(u_size * 0.5, vec2(1.0));
  vec2 local = frag - halfSize;
  float r = min(u_radius, min(halfSize.x, halfSize.y));

  float dist = sdRoundedBox(local, halfSize, r);
  float edgeDepth = max(-dist, 0.0);

  // Curved thick iOS 26 liquid glass bezel width
  float minSide = min(halfSize.x, halfSize.y);
  float bezelWidth = max(12.0, minSide * 0.50);

  // Smooth cubic bevel profile: 1.0 right at glass rim, 0.0 in optical flat center
  float bezel = 1.0 - clamp(edgeDepth / bezelWidth, 0.0, 1.0);
  float lensCurve = bezel * bezel * (3.0 - 2.0 * bezel);

  // Analytical SDF gradient = outward 2D edge normal
  vec2 eps = vec2(1.2, 0.0);
  float dx = sdRoundedBox(local + eps.xy, halfSize, r) - sdRoundedBox(local - eps.xy, halfSize, r);
  float dy = sdRoundedBox(local + eps.yx, halfSize, r) - sdRoundedBox(local - eps.yx, halfSize, r);
  vec2 normal2D = normalize(vec2(dx, dy) + vec2(1e-5));

  // Scale refraction & chromatic dispersion proportionally to element size
  float maxBezelShift = min(minSide * 0.22, 16.0);
  float maxChroma = min(minSide * 0.045, 2.8);
  vec2 domeShift = -(local / halfSize) * (min(minSide * 0.055, 3.0) * u_refraction);
  vec2 bezelShift = -normal2D * (maxBezelShift * u_refraction * lensCurve);
  vec2 totalShift = bezelShift + domeShift;

  // Guaranteed-valid backdrop color from element center for alpha-safe fallback
  vec3 tintColor = vec3(0.071, 0.082, 0.129);
  vec4 midTex = texture(u_texture_input, vec2(0.5, 0.5));
  vec3 midRgb = midTex.a > 0.05
      ? clamp(midTex.rgb / midTex.a, 0.0, 1.0)
      : tintColor;

  // Single-pass frosted refraction + subtle prismatic RGB dispersion along bezel
  float chromaSpread = maxChroma * u_dispersion * lensCurve;
  vec2 basePos = frag + totalShift;
  vec3 refracted;
  refracted.r = sampleFrosted(basePos + normal2D * chromaSpread, u_blur_px, midRgb).r;
  refracted.g = sampleFrosted(basePos, u_blur_px, midRgb).g;
  refracted.b = sampleFrosted(basePos - normal2D * chromaSpread, u_blur_px, midRgb).b;

  // Keep refracted poster art vivid instead of muddy gray
  float luma = dot(refracted, vec3(0.299, 0.587, 0.114));
  refracted = mix(vec3(luma), refracted, 1.22);

  // Translucent dark obsidian-slate glass tint (#12141F)
  vec3 glassCol = mix(refracted, tintColor, u_tint_alpha);

  // Directional specular lighting (-45 deg top-left matching Figcraft lightAngle: -45)
  vec2 lightDir = normalize(vec2(-0.707, -0.707));
  float rimSpec = pow(max(dot(normal2D, lightDir), 0.0), 2.0) * lensCurve;
  float bottomBounce = pow(max(dot(normal2D, -lightDir), 0.0), 2.2) * lensCurve;

  // Crisp glossy Fresnel catchlights + subtle caustic edge lift
  glassCol += vec3(1.0, 1.0, 1.0) * (rimSpec * 0.34);
  glassCol += vec3(0.72, 0.88, 1.0) * (bottomBounce * 0.24);
  glassCol += vec3(0.86, 0.93, 1.0) * (lensCurve * 0.07);

  frag_color = vec4(clamp(glassCol, 0.0, 1.0), 1.0);
}
