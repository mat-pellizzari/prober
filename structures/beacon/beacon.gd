class_name Beacon
extends Structure
## Beacon: estrutura de coleta. Tem uma bandwidth (quantos itens pode marcar
## por tick) e um pocket circular de células. Só guarda as marcações; quem
## coleta é o CollectionSystem. Os dados vêm do BeaconType.
##
## Dois modos:
##   - embutido (Prober): setup sem `structures`/`view`; o corpo (footprint,
##     energia, desenho) é da Prober.
##   - lançado: setup com `structures` e `view`; a base Structure ocupa o
##     footprint, registra a energia e redesenha nas cópias visíveis.

var type: BeaconType
var bandwidth: int
var radius: int
## Centro do pocket. Num beacon lançado de footprint 1x1, é a própria célula.
var center_cell := Vector2i.ZERO

var _world: WorldData
var _marked: Dictionary[Vector2i, GroundItem] = {}


## Retorna false só no modo lançado, se a estrutura não coube (o nó já se
## liberou e não deve ser registrado em lugar nenhum).
func setup(world: WorldData, p_center_cell: Vector2i, p_type: BeaconType,
		structures: StructureMap = null, view: WorldView = null) -> bool:
	_world = world
	center_cell = p_center_cell
	type = p_type
	bandwidth = type.bandwidth
	radius = type.radius
	if structures == null or view == null:
		return true  # embutido
	if not install(type, center_cell, structures, view):
		queue_free()
		return false
	return true


func free_bandwidth() -> int:
	return bandwidth - _marked.size()


## A célula está dentro do pocket? (distância considera o wrap do mundo)
func in_range(cell: Vector2i) -> bool:
	var d := (_world.wrap_cell(cell) - center_cell).abs()
	d.x = mini(d.x, _world.size.x - d.x)
	d.y = mini(d.y, _world.size.y - d.y)
	return d.length_squared() <= radius * radius


## Marca o item para coleta. Falha se já está marcado, se a bandwidth está
## cheia ou se o item está fora do pocket.
func mark(item: GroundItem) -> bool:
	if _marked.has(item.cell) or free_bandwidth() <= 0 or not in_range(item.cell):
		return false
	_marked[item.cell] = item
	item.set_marked(true)
	return true


func unmark(cell: Vector2i) -> void:
	var item: GroundItem = _marked.get(cell)
	if item != null and is_instance_valid(item):
		item.set_marked(false)
	_marked.erase(cell)


func is_marked(cell: Vector2i) -> bool:
	return _marked.has(cell)


func marked_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(_marked.keys())
	return cells


func clear_marks() -> void:
	for item in _marked.values():
		if is_instance_valid(item):
			item.set_marked(false)
	_marked.clear()


## Desenha o círculo do pocket em `canvas`, centrado em `center` (coordenadas
## locais do canvas). `tile_size` é o lado da célula em pixels. Quem tem o
## corpo (beacon lançado ou Prober) chama isto em cada cópia visível.
func draw_area(canvas: CanvasItem, center: Vector2, tile_size: float) -> void:
	var r := radius * tile_size
	canvas.draw_circle(center, r, Color(type.color, 0.08))
	canvas.draw_arc(center, r, 0.0, TAU, 96, Color(type.color, 0.6), 1.5, true)


# Visual provisório, até existir arte. Só no modo lançado.
func _draw() -> void:
	if _view == null:
		return
	var tile_size := float(_view.tile_set.tile_size.x)
	var body_size := body_pixel_size()
	# Primeiro todos os círculos, depois os corpos, para o círculo de uma
	# cópia não cobrir o corpo de outra.
	for offset in _offsets:
		draw_area(self, offset, tile_size)
	for offset in _offsets:
		var body := Rect2(offset - body_size / 2.0, body_size).grow(-2.0)
		draw_rect(body, type.color)
		draw_rect(body, Color.WHITE, false, 1.5)
