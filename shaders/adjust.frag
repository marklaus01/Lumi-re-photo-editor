#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uExp, uCon, uHi, uSh, uTmp, uTint, uVib, uSat, uFade, uBw, uVig;
uniform float uWh, uBl, uCla, uSha, uDh;
// HSL controls: hue, saturation and luminance for red, orange, yellow, green, aqua and blue.
uniform float uH0, uS0, uL0, uH1, uS1, uL1, uH2, uS2, uL2;
uniform float uH3, uS3, uL3, uH4, uS4, uL4, uH5, uS5, uL5;
// RGB curve offsets at fixed input anchors 0, .25, .5, .75 and 1.
uniform float uCm0, uCm1, uCm2, uCm3, uCm4;
uniform float uCr0, uCr1, uCr2, uCr3, uCr4;
uniform float uCg0, uCg1, uCg2, uCg3, uCg4;
uniform float uCb0, uCb1, uCb2, uCb3, uCb4;
uniform sampler2D uImage;

out vec4 fragColor;
const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);
vec3 sampleColor(vec2 uv) { return texture(uImage, clamp(uv, vec2(0.0), vec2(1.0))).rgb; }

vec3 rgbToHsv(vec3 c) {
  vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
  vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
  vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
  float d = q.x - min(q.w, q.y);
  float e = 1.0e-10;
  return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsvToRgb(vec3 c) {
  vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0/3.0, 1.0/3.0)) * 6.0 - 3.0);
  return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
float hueWeight(float h, float center, float width) {
  float d = abs(fract(h - center + 0.5) - 0.5);
  return 1.0 - smoothstep(width * 0.55, width, d);
}
float curve5(float x, float a, float b, float c, float d, float e) {
  float y0 = 0.0 + a * 0.25;
  float y1 = 0.25 + b * 0.25;
  float y2 = 0.50 + c * 0.25;
  float y3 = 0.75 + d * 0.25;
  float y4 = 1.0 + e * 0.25;
  if (x < 0.25) return mix(y0, y1, x * 4.0);
  if (x < 0.50) return mix(y1, y2, (x - 0.25) * 4.0);
  if (x < 0.75) return mix(y2, y3, (x - 0.50) * 4.0);
  return mix(y3, y4, (x - 0.75) * 4.0);
}

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec2 px = 1.0 / uSize;
  vec3 original = sampleColor(uv);
  vec3 c = original * pow(2.0, uExp / 50.0);
  // Contrast around a neutral midtone pivot. The slider spans -100..100.
  float contrastFactor = 1.0 + (uCon / 100.0) * 0.8;
  c = (c - vec3(0.5)) * contrastFactor + vec3(0.5);
  c.r += uTmp / 100.0 * 0.15;
  c.b -= uTmp / 100.0 * 0.15;
  c.g -= uTint / 100.0 * 0.10;
  float lum = dot(c, LUM);
  c += uHi / 100.0 * 0.30 * lum * lum;
  c += uSh / 100.0 * 0.30 * (1.0 - lum) * (1.0 - lum);
  c += uWh / 100.0 * 0.22 * smoothstep(0.45, 1.0, lum);
  c += uBl / 100.0 * 0.18 * (1.0 - smoothstep(0.0, 0.55, lum));
  vec3 n = sampleColor(uv + vec2(0.0, -px.y));
  vec3 so = sampleColor(uv + vec2(0.0, px.y));
  vec3 e = sampleColor(uv + vec2(px.x, 0.0));
  vec3 w = sampleColor(uv + vec2(-px.x, 0.0));
  vec3 blur4 = (n + so + e + w) * 0.25;
  float localLum = dot(original - blur4, LUM);
  c += uCla / 100.0 * localLum * 1.8;
  c += uSha / 100.0 * (original - blur4) * 1.5;
  float haze = uDh / 100.0;
  c = (c - 0.5) * (1.0 + haze * 0.45) + 0.5;
  float l2 = dot(c, LUM);
  float chroma = clamp(max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)), 0.0, 1.0);
  float sat = 1.0 + uSat / 100.0 + uVib / 100.0 * (1.0 - chroma);
  c = l2 + (c - l2) * sat;

  // Six-band HSL mixer with overlapping smooth hue ranges.
  vec3 hsv = rgbToHsv(clamp(c, 0.0, 1.0));
  float wr = hueWeight(hsv.x, 0.00, 0.105);
  float wo = hueWeight(hsv.x, 0.083, 0.105);
  float wy = hueWeight(hsv.x, 0.167, 0.105);
  float wg = hueWeight(hsv.x, 0.333, 0.16);
  float wa = hueWeight(hsv.x, 0.50, 0.16);
  float wb = hueWeight(hsv.x, 0.667, 0.16);
  float hueShift = (wr*uH0 + wo*uH1 + wy*uH2 + wg*uH3 + wa*uH4 + wb*uH5) / 100.0 * 0.5;
  float satShift = (wr*uS0 + wo*uS1 + wy*uS2 + wg*uS3 + wa*uS4 + wb*uS5) / 100.0;
  float lumShift = (wr*uL0 + wo*uL1 + wy*uL2 + wg*uL3 + wa*uL4 + wb*uL5) / 100.0 * 0.22;
  hsv.x = fract(hsv.x + hueShift);
  hsv.y = clamp(hsv.y * (1.0 + satShift), 0.0, 1.0);
  hsv.z = clamp(hsv.z + lumShift, 0.0, 1.0);
  c = hsvToRgb(hsv);

  // Master RGB curve, then independent red, green and blue curves.
  c = vec3(curve5(c.r,uCm0,uCm1,uCm2,uCm3,uCm4), curve5(c.g,uCm0,uCm1,uCm2,uCm3,uCm4), curve5(c.b,uCm0,uCm1,uCm2,uCm3,uCm4));
  c = vec3(curve5(c.r,uCr0,uCr1,uCr2,uCr3,uCr4), curve5(c.g,uCg0,uCg1,uCg2,uCg3,uCg4), curve5(c.b,uCb0,uCb1,uCb2,uCb3,uCb4));
  c = mix(c, vec3(dot(c, LUM)), uBw / 100.0);
  c = c * (1.0 - 0.2 * uFade / 100.0) + 0.1 * uFade / 100.0;
  vec2 d = uv - 0.5;
  c *= 1.0 - uVig / 100.0 * dot(d, d) * 2.0 * 0.9;
  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
