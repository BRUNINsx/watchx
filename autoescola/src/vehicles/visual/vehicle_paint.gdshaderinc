// Corpo dos veículos num material só. `atlas` traz a cor; `surface`, lida no vértice,
// traz o acabamento da região: R aspereza, G metal, B tipo de luz, A cor da garagem.
// COLOR.r = oclusão assada. Cor, luzes e pose são por instância.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D surface : filter_nearest, repeat_disable;

instance uniform vec3 paint : source_color = vec3(0.85, 0.86, 0.85);
instance uniform vec3 second : source_color = vec3(0.05, 0.05, 0.055);
instance uniform vec3 rim : source_color = vec3(0.62, 0.63, 0.65);
instance uniform int lamps = 0;                 // bits de VehicleLamps

bool lit(int bit) {
	return (lamps & bit) != 0;
}

// Brilho de cada tipo de luz, na ordem de LAMPS (art/vehicles/atlas.py).
float lamp_power(int kind) {
	float key = lit(128) ? 1.0 : 0.0;
	float park = lit(1) ? 1.0 : 0.0;
	float brake = lit(8) ? 1.0 : 0.0;
	if (kind == 1) { return lit(2) ? 5.0 : 0.0; }
	if (kind == 2) { return lit(4) ? 6.0 : 0.0; }
	if (kind == 3) { return max(key, park) * 2.0; }
	if (kind == 4) { return park * 1.6 + brake * 3.0; }
	if (kind == 5) { return park * 0.8 + brake * 7.0; }
	if (kind == 6) { return lit(16) ? 2.5 : 0.0; }
	if (kind == 7) { return lit(32) ? 4.5 : 0.0; }
	if (kind == 8) { return lit(64) ? 4.5 : 0.0; }
	if (kind == 9) { return 0.1 + key * 0.25 + park * 0.4; }
	if (kind == 10) { return key * 0.9; }
	if (kind == 17) { return 0.2 + key * 1.3; }
	// Luzes-espia do painel: seta E, seta D, alto, cinto, freio, motor | bateria, óleo, reserva, baixo.
	bool on = false;
	if (kind == 11) { on = lit(32); }
	else if (kind == 12) { on = lit(64); }
	else if (kind == 13) { on = lit(4); }
	else if (kind <= 16) { on = kind > 0 && lit(256 << (kind - 14)); }
	else if (kind <= 20) { on = lit(2048 << (kind - 18)); }
	else { on = lit(2); }
	return on ? 1.8 : 0.0;
}

bool is_tell(int kind) {
	return kind >= 11 && kind != 17;
}

// Devolve por `out`: um varying só pode ser escrito dentro de vertex()/fragment().
void read_surface(vec2 uv, out vec3 tone, out vec3 finish, out float coat) {
	vec4 s = textureLod(surface, uv, 0.0);
	int kind = int(s.b * 255.0 + 0.5) / 8;
	int tint = int(s.a * 255.0 + 0.5) / 60 - 1;
	// Luz-espia apagada quase some no fundo do painel.
	float dim = is_tell(kind) ? 0.12 : 1.0;
	tone = tint == 1 ? paint : (tint == 2 ? second : (tint == 3 ? rim : vec3(dim)));
	coat = tint == 1 || tint == 2 ? 1.0 : 0.0;
	finish = vec3(s.r, s.g, lamp_power(kind) / dim);
}
