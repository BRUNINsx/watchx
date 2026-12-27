shader_type spatial;
render_mode specular_disabled;
uniform sampler2D mapa : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grao : filter_linear_mipmap, repeat_enable;
uniform vec4 tinta : source_color = vec4(1.0);
uniform float escala = 1.0;
uniform float nuvens = 0.0;
varying vec2 mundo;
void vertex() { mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() { ALBEDO = texture(mapa, UV * escala).rgb * tinta.rgb * (0.82 + 0.36 * texture(grao, mundo * 0.09).r) * (1.0 - nuvens * smoothstep(0.50, 0.66, texture(grao, mundo * 0.0042 + TIME * vec2(0.0035, 0.0012)).r)); }
void light() { DIFFUSE_LIGHT += smoothstep(-0.02, 0.35, dot(NORMAL, LIGHT)) * min(ATTENUATION, 1.0) * LIGHT_COLOR / PI; }
