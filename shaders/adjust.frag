#version 460 core
#include <flutter/runtime_effect.glsl>
uniform vec2 uSize;
uniform float uExp, uCon, uHi, uSh, uTmp, uTint, uVib, uSat, uFade, uBw, uVig;
uniform sampler2D uImage;
out vec4 fragColor;
const vec3 LUM = vec3(0.2126, 0.7152, 0.0722);
void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
  vec3 c = texture(uImage, uv).rgb * pow(2.0, uExp / 50.0);
  c.r += uTmp / 100.0 * 0.15;  c.b -= uTmp / 100.0 * 0.15;  c.g -= uTint / 100.0 * 0.1;
  float lc = clamp(dot(c, LUM), 0.0, 1.0);
  c += uHi / 100.0 * 0.3 * lc * lc + uSh / 100.0 * 0.3 * (1.0 - lc) * (1.0 - lc);
  c = (c - 0.5) * (1.0 + uCon / 100.0) + 0.5;
  float l2 = dot(c, LUM);
  float chroma = clamp(max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)), 0.0, 1.0);
  float s = 1.0 + uSat / 100.0 + uVib / 100.0 * (1.0 - chroma);
  c = l2 + (c - l2) * s;
  c = mix(c, vec3(dot(c, LUM)), uBw / 100.0);
  c = c * (1.0 - 0.2 * uFade / 100.0) + 0.1 * uFade / 100.0;
  vec2 d = uv - 0.5;
  c *= 1.0 - uVig / 100.0 * dot(d, d) * 2.0 * 0.9;
  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
