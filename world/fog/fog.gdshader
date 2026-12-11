shader_type canvas_item;
// Fog of war puramente visual, desenhada por cima do mundo.
//
// Os círculos são contínuos (não alinhados às células), com borda suavizada
// de 1 pixel, como o pocket dos beacons: se o círculo passa no meio de um
// bloco, só metade dele aparece.
//
// Três estados:
//   - visível: dentro do círculo de visão da Prober ou de um pocket visível;
//     o jogo aparece.
//   - vista: dentro de um círculo revelado (reveals); cinza com outline
//     branco nos blocos que existiam quando foi revelado (máscara, R = 1).
//   - desconhecida: cinza liso.
//
// O wrap do mundo vem de graça: a distância usa a menor volta possível e
// a célula é enrolada antes de ler a máscara.

const int MAX_CIRCLES = 64;

// R = a célula era bloco quando foi revelada.
uniform sampler2D mask : filter_nearest;
uniform vec2 world_cells = vec2(1024.0);
uniform vec2 tile_size = vec2(32.0);
uniform vec4 fog_color : source_color = vec4(0.25, 0.25, 0.28, 1.0);
uniform vec4 outline_color : source_color = vec4(1.0);
// Espessura do outline em pixels de tela (não muda com o zoom).
uniform float outline_width = 1.5;
// Círculos visíveis (visão da Prober e pockets extras que aparecem na tela):
// xy = centro, z = raio, w sem uso; tudo em pixels locais do WorldView.
uniform vec4 visibles[MAX_CIRCLES];
uniform int visible_count = 0;
// Círculos revelados (os que aparecem na tela), mesmo formato.
uniform vec4 reveals[MAX_CIRCLES];
uniform int reveal_count = 0;

// Posição no espaço local do WorldView, em pixels.
varying vec2 v_local;

void vertex() {
	v_local = VERTEX;
}

// 1 dentro do círculo, 0 fora, com borda suave de `aa` pixels.
float circle_cover(vec2 p, vec2 c, float r, vec2 world_px, float aa) {
	vec2 d = p - c;
	d -= world_px * floor(d / world_px + 0.5);
	return 1.0 - smoothstep(r - aa, r + aa, length(d));
}

void fragment() {
	vec2 world_px = world_cells * tile_size;
	float aa = max(fwidth(v_local.x), 0.0001);

	float visible = 0.0;
	for (int i = 0; i < MAX_CIRCLES; i++) {
		if (i >= visible_count) {
			break;
		}
		visible = max(visible, circle_cover(v_local, visibles[i].xy, visibles[i].z, world_px, aa));
	}
	if (visible >= 1.0) {
		discard;
	}

	float seen = 0.0;
	for (int i = 0; i < MAX_CIRCLES; i++) {
		if (i >= reveal_count) {
			break;
		}
		seen = max(seen, circle_cover(v_local, reveals[i].xy, reveals[i].z, world_px, aa));
	}

	// Outline na borda da célula, só em bloco conhecido dentro de um círculo.
	float outline = 0.0;
	if (seen > 0.0) {
		vec2 cell_f = v_local / tile_size;
		vec2 cell = floor(cell_f);
		vec2 uv = (mod(cell, world_cells) + 0.5) / world_cells;
		if (texture(mask, uv).r > 0.5) {
			vec2 in_cell = (cell_f - cell) * tile_size;
			vec2 edge = min(in_cell, tile_size - in_cell);
			float w = min(outline_width * aa, 0.25 * min(tile_size.x, tile_size.y));
			if (min(edge.x, edge.y) < w) {
				outline = seen;
			}
		}
	}

	COLOR = vec4(mix(fog_color.rgb, outline_color.rgb, outline), 1.0 - visible);
}