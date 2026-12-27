shader_type sky;
// Céu pintado por hora e clima. As cores vêm de SkyKeys; o mapa só dá a forma das
// nuvens e das estrelas. Sem TIME: o céu só é recalculado quando o clima muda.
uniform sampler2D clouds : repeat_enable, filter_linear;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color;
uniform vec3 cloud_lit : source_color;
uniform vec3 cloud_dark : source_color;
uniform vec3 sun_dir;
uniform vec3 moon_dir;
uniform float glow_amount;
uniform float sun_disc;
uniform float moon_disc;
uniform float cover;
uniform float overcast;
uniform float haze;
uniform float stars;
uniform float flash;

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec2 at = vec2(atan(d.x, -d.z) / TAU + 0.5, 1.0 - asin(clamp(up, 0.0, 1.0)) / (PI * 0.5));
	vec4 map = textureLod(clouds, at, 0.0);
	vec3 c = mix(zenith, horizon, exp(-up * 4.2));
	float toward = max(dot(d, sun_dir), 0.0);
	float side = max(dot(normalize(vec3(d.x, 0.001, d.z)), normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + vec3(0.0, 0.0001, 0.0))), 0.0);
	float clear_sky = 1.0 - overcast;
	c = mix(c, glow, glow_amount * clear_sky * clamp(pow(side, 4.0) * exp(-up * 3.4) * 0.85 + 0.45 * pow(toward, 24.0), 0.0, 1.0));
	if (!AT_CUBEMAP_PASS) {
		c += (1.0 - map.a) * stars * clear_sky * smoothstep(0.02, 0.3, up) * vec3(0.95, 1.0, 1.1);
		c += glow * sun_disc * (smoothstep(0.99985, 0.99995, toward) * 5.0 + pow(toward, 900.0) * 0.8);
		float moon = dot(d, moon_dir);
		c += vec3(0.85, 0.9, 1.0) * moon_disc * (smoothstep(0.99988, 0.99994, moon) * 0.9 + pow(max(moon, 0.0), 700.0) * 0.10);
	}
	// Borda da nuvem contra o sol fica acesa.
	vec3 puff = mix(cloud_dark, cloud_lit, smoothstep(0.25, 0.95, map.g)) * (1.0 + 0.5 * pow(toward, 8.0) * glow_amount);
	c = mix(c, puff, map.r * cover * clear_sky);
	vec3 lid = mix(horizon, zenith, 0.35) * mix(0.62, 1.25, map.b);
	c = mix(c, lid, overcast);
	c += flash * vec3(0.55, 0.62, 0.8) * (0.35 + map.b);
	// O véu tem a cor da névoa do mundo: a rua some no céu sem linha.
	c = mix(c, horizon, clamp(haze, 0.0, 1.0) * exp(-up * mix(9.0, 1.2, haze)));
	COLOR = d.y < 0.0 ? mix(horizon, horizon * 0.55, smoothstep(0.0, 0.35, -d.y)) : c;
}
