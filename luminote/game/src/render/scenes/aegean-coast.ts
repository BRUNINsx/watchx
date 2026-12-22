export const AEGEAN_COAST = /* glsl */ `
vec3 scene(vec2 p, vec2 uv) { return mix(vec3(0.3,0.2,0.4), vec3(0.05,0.05,0.15), uv.y) + uAccent * 0.1; }
`;
