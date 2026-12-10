class_name WorldView
extends TileMapLayer
## Desenha um WorldData usando chunks. Não guarda regras do jogo.
##
## Este nó NÃO desenha células por conta própria. Ele serve de duas formas:
##   1. Referência de coordenadas: o TileSet e as funções local_to_map /
##      map_to_local continuam sendo usados pelos outros scripts.
##   2. Gerenciador de chunks: TileMapLayers filhos de CHUNK_SIZE x CHUNK_SIZE
##      células, que existem só ao redor da câmera e são reaproveitados (pool).
##
## Wrap visual: os chunks são indexados por coordenada SEM wrap, em volta da
## câmera. Cada um mostra os dados do chunk "enrolado" correspondente. Num mundo
## grande, cada chunk aparece uma vez; num mundo pequeno, o mapa se repete.
##
## Limitações desta etapa:
##   - o tamanho do mundo precisa ser múltiplo de CHUNK_SIZE;
##   - câmera sem rotação;
##   - tiles retangulares (top-down).

## Células por lado de cada chunk.
const CHUNK_SIZE := 16
## Chunks extras carregados além da borda da tela, para não aparecer vazio
## ao mover a câmera.
const MARGIN := 1

## Fonte (atlas) do TileSet de overlay de dano.
const OVERLAY_SOURCE := 0

var _damage_tileset: TileSet

## Id da fonte (atlas) no TileSet. O primeiro atlas adicionado costuma ser 0.
@export var source_id: int = 0

var _world: WorldData
var _camera: Camera2D
## Tamanho do mundo em chunks. Preenchido no bind().
var _chunks_count := Vector2i.ONE

## Chunks carregados agora: coordenada de chunk (sem wrap) -> TileMapLayer.
var _active: Dictionary[Vector2i, TileMapLayer] = {}
## Chunks livres, prontos para reaproveitar.
var _pool: Array[TileMapLayer] = []
## Intervalo de chunks carregado na última atualização. Evita refazer
## trabalho quando a câmera não mudou de chunk.
var _loaded_range := Rect2i()

## Emitido quando o intervalo de chunks carregado muda. Entidades paradas
## escutam este sinal para reposicionar a cópia visual mais próxima da câmera.
signal images_changed

func _ready() -> void:
	# Precisa atualizar os chunks mesmo com o jogo pausado (a câmera anda).
	process_mode = Node.PROCESS_MODE_ALWAYS


## Liga a view a um WorldData. Os chunks aparecem quando a câmera for definida.
func bind(world: WorldData) -> void:
	if world.size.x % CHUNK_SIZE != 0 or world.size.y % CHUNK_SIZE != 0:
		push_error("WorldView: o tamanho do mundo precisa ser múltiplo de %d." % CHUNK_SIZE)
		return
	_world = world
	_chunks_count = world.size / CHUNK_SIZE
	if not EventBus.block_broken.is_connected(_on_block_broken):
		EventBus.block_broken.connect(_on_block_broken)
	if not EventBus.block_damaged.is_connected(_on_block_damaged):
		EventBus.block_damaged.connect(_on_block_damaged)
	redraw_all()


## Define a câmera que decide quais chunks ficam carregados.
func set_camera(camera: Camera2D) -> void:
	_camera = camera
	_refresh_chunks()

## Tamanho do mundo em pixels, no espaço local deste nó.
func world_pixel_size() -> Vector2:
	return Vector2(_world.size * tile_set.tile_size)


## Leva uma posição local para dentro do mundo (wrap em pixels).
## É a "posição real" das entidades: sempre dentro de [0, tamanho do mundo).
func wrap_local(local_pos: Vector2) -> Vector2:
	var world_px := world_pixel_size()
	return Vector2(fposmod(local_pos.x, world_px.x), fposmod(local_pos.y, world_px.y))


## Deslocamentos (em pixels, espaço local do WorldView) de TODAS as cópias de
## uma posição real que caem dentro da área de chunks carregada.
## Uma entidade deve ser desenhada em `real + deslocamento` para cada item da
## lista: assim ela aparece em toda cópia do mapa que a câmera estiver vendo,
## e nunca discorda do que o mapa desenha (usa o mesmo intervalo de chunks).
## Num mundo grande são 1 ou 2 cópias; num mundo pequeno, várias.
func image_offsets(real_local: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if _world == null or not _loaded_range.has_area():
		return result
	var chunk_px := Vector2(tile_set.tile_size * CHUNK_SIZE)
	var world_px := world_pixel_size()
	# Chunk real onde a entidade está (0 .. _chunks_count - 1).
	var chunk := Vector2i((real_local / chunk_px).floor())
	# A cópia k fica no chunk (chunk + k * _chunks_count). Queremos os k
	# para os quais isso cai dentro do intervalo carregado.
	var first_x := ceili(float(_loaded_range.position.x - chunk.x) / _chunks_count.x)
	var last_x := floori(float(_loaded_range.end.x - 1 - chunk.x) / _chunks_count.x)
	var first_y := ceili(float(_loaded_range.position.y - chunk.y) / _chunks_count.y)
	var last_y := floori(float(_loaded_range.end.y - 1 - chunk.y) / _chunks_count.y)
	for ky in range(first_y, last_y + 1):
		for kx in range(first_x, last_x + 1):
			result.append(Vector2(kx, ky) * world_px)
	return result
	
## Descarta e recarrega todos os chunks visíveis.
func redraw_all() -> void:
	for chunk in _active.values():
		_release_chunk(chunk)
	_active.clear()
	_loaded_range = Rect2i()
	_refresh_chunks()

## Célula sob o mouse, SEM wrap. Use para desenhar na tela: acompanha o mouse
## mesmo em outra cópia do mapa.
func mouse_cell_raw() -> Vector2i:
	return local_to_map(get_local_mouse_position())


## Célula sob o mouse, JÁ ENROLADA para dentro do mundo. Use para consultar
## dados (blocos, itens, estruturas): clicar em qualquer cópia do mapa cai
## na mesma célula real.
func mouse_cell() -> Vector2i:
	return _world.wrap_cell(mouse_cell_raw())

func _process(_delta: float) -> void:
	_refresh_chunks()


## Carrega os chunks que entraram na tela e devolve ao pool os que saíram.
func _refresh_chunks() -> void:
	if _world == null or _camera == null:
		return
	var wanted := _visible_chunk_range()
	if wanted == _loaded_range:
		return
	_loaded_range = wanted

	# Devolve ao pool os chunks fora do intervalo.
	for key in _active.keys():
		if not wanted.has_point(key):
			_release_chunk(_active[key])
			_active.erase(key)

	# Carrega os que faltam.
	for y in range(wanted.position.y, wanted.end.y):
		for x in range(wanted.position.x, wanted.end.x):
			var key := Vector2i(x, y)
			if not _active.has(key):
				_active[key] = _acquire_chunk(key)
	
	# Avisa as entidades paradas para reposicionarem a cópia visual.
	images_changed.emit()


## Intervalo de chunks (sem wrap) que cobre a tela, mais a margem.
func _visible_chunk_range() -> Rect2i:
	var chunk_px := Vector2(tile_set.tile_size * CHUNK_SIZE)
	var center := to_local(_camera.get_screen_center_position())
	# Metade da tela em pixels do mundo; divide pela escala do nó para
	# funcionar mesmo que o WorldView não esteja em escala 1.
	var half := get_viewport_rect().size / _camera.zoom / 2.0 / global_scale.abs()
	var first := Vector2i(((center - half) / chunk_px).floor()) - Vector2i.ONE * MARGIN
	var last := Vector2i(((center + half) / chunk_px).floor()) + Vector2i.ONE * MARGIN
	return Rect2i(first, last - first + Vector2i.ONE)


## Pega um chunk do pool (ou cria), posiciona e preenche com os dados do mundo.
func _acquire_chunk(key: Vector2i) -> TileMapLayer:
	var chunk: TileMapLayer
	if _pool.is_empty():
		chunk = TileMapLayer.new()
		chunk.tile_set = tile_set
		add_child(chunk)
		# Overlay de dano: filho do chunk, desenhado por cima dos blocos.
		var overlay := TileMapLayer.new()
		overlay.tile_set = _get_damage_tileset()
		chunk.add_child(overlay)
	else:
		chunk = _pool.pop_back()
	chunk.visible = true
	# Posição em pixels, no espaço local deste nó.
	chunk.position = Vector2(key * CHUNK_SIZE * tile_set.tile_size)
	_fill_chunk(chunk, _wrap_chunk(key))
	return chunk


## Limpa o chunk e o guarda no pool.
func _release_chunk(chunk: TileMapLayer) -> void:
	chunk.clear()
	_overlay_of(chunk).clear()
	chunk.visible = false
	_pool.append(chunk)


## Desenha no chunk os blocos do chunk enrolado `world_chunk`.
func _fill_chunk(chunk: TileMapLayer, world_chunk: Vector2i) -> void:
	chunk.clear()
	var origin := world_chunk * CHUNK_SIZE
	for y in CHUNK_SIZE:
		for x in CHUNK_SIZE:
			var block_type := _world.get_block(origin + Vector2i(x, y))
			if block_type != null:
				chunk.set_cell(Vector2i(x, y), source_id, block_type.atlas_coords)
	# Overlay: só as células danificadas que pertencem a este chunk.
	var overlay := _overlay_of(chunk)
	overlay.clear()
	for damaged in _world.damaged_cells():
		var cell: Vector2i = damaged
		if cell / CHUNK_SIZE == world_chunk:
			var stage := _world.get_damage_stage(cell)
			overlay.set_cell(cell - origin, OVERLAY_SOURCE, Vector2i(stage - 1, 0))

## Leva uma coordenada de chunk para dentro do mundo (wrap).
func _wrap_chunk(key: Vector2i) -> Vector2i:
	return Vector2i(posmod(key.x, _chunks_count.x), posmod(key.y, _chunks_count.y))

## Menor vetor (em pixels, espaço local) de `from_pos` até `to_pos`,
## considerando que o mundo dá a volta. Serve para mirar na cópia mais próxima:
## se o mouse está sobre outra cópia do mapa, o vetor aponta para ela.
func wrapped_vector(from_pos: Vector2, to_pos: Vector2) -> Vector2:
	var world_px := world_pixel_size()
	var d := to_pos - from_pos
	return d - (d / world_px).round() * world_px


## Apaga a célula em todos os chunks carregados que mostram aquele pedaço do
## mundo (num mundo pequeno pode haver várias cópias). Quebras são raras,
## então percorrer os chunks ativos é barato.
func _on_block_broken(cell: Vector2i, _block_type: BlockType, _drops_item: bool) -> void:
	cell = _world.wrap_cell(cell)
	var world_chunk := cell / CHUNK_SIZE
	var local_cell := cell - world_chunk * CHUNK_SIZE
	for key in _active:
		if _wrap_chunk(key) == world_chunk:
			_active[key].erase_cell(local_cell)
	_set_overlay(cell, 0)
			
## Overlay de dano do chunk (sempre o primeiro filho, criado em _acquire_chunk).
func _overlay_of(chunk: TileMapLayer) -> TileMapLayer:
	return chunk.get_child(0) as TileMapLayer


## TileSet do overlay, gerado por código (um quadrado vermelho por estágio).
## Quando houver arte de rachaduras, basta trocar a textura deste atlas.
func _get_damage_tileset() -> TileSet:
	if _damage_tileset != null:
		return _damage_tileset
	var tile_size := tile_set.tile_size
	var stages := WorldData.DAMAGE_STAGES
	var image := Image.create(tile_size.x * stages, tile_size.y, false, Image.FORMAT_RGBA8)
	for stage in stages:
		var alpha := 0.2 + 0.2 * stage  # 0.2 / 0.4 / 0.6
		image.fill_rect(
			Rect2i(stage * tile_size.x, 0, tile_size.x, tile_size.y),
			Color(1, 0, 0, alpha))
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = tile_size
	for stage in stages:
		atlas.create_tile(Vector2i(stage, 0))
	var result := TileSet.new()
	result.tile_size = tile_size
	result.add_source(atlas, OVERLAY_SOURCE)
	_damage_tileset = result
	return result


## Atualiza o overlay da célula em todos os chunks carregados que a mostram.
## stage 0 apaga o overlay.
func _set_overlay(cell: Vector2i, stage: int) -> void:
	cell = _world.wrap_cell(cell)
	var world_chunk := cell / CHUNK_SIZE
	var local_cell := cell - world_chunk * CHUNK_SIZE
	for key in _active:
		if _wrap_chunk(key) != world_chunk:
			continue
		var overlay := _overlay_of(_active[key])
		if stage <= 0:
			overlay.erase_cell(local_cell)
		else:
			overlay.set_cell(local_cell, OVERLAY_SOURCE, Vector2i(stage - 1, 0))


func _on_block_damaged(cell: Vector2i, stage: int) -> void:
	_set_overlay(cell, stage)
