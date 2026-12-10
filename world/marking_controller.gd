class_name MarkingController
extends Node2D
## Seleção por clique e arraste (botão direito) para marcar itens para coleta.
## Com Ctrl pressionado ao soltar, desmarca em vez de marcar.
## Funciona com o jogo pausado (process_mode ALWAYS), como a UI.

const MARK_COLOR := Color(1.0, 0.2, 0.7)
const UNMARK_COLOR := Color(0.8, 0.8, 0.8)

var _view: WorldView
var _world: WorldData
var _items: ItemManager
var _collection: CollectionSystem

var _dragging := false
var _anchor := Vector2i.ZERO
var _current := Vector2i.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(view: WorldView, world: WorldData, items: ItemManager,
		collection: CollectionSystem) -> void:
	_view = view
	_world = world
	_items = items
	_collection = collection


func _process(_delta: float) -> void:
	if _dragging:
		queue_redraw()  # a cor da prévia muda com o Ctrl


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mark_items"):
		_dragging = true
		_anchor = _mouse_cell()
		_current = _anchor
	elif _dragging and event is InputEventMouseMotion:
		_current = _mouse_cell()
	elif _dragging and event.is_action_released("mark_items"):
		_current = _mouse_cell()
		_dragging = false
		_apply(Input.is_action_pressed("unmark_modifier"))
	queue_redraw()


func _mouse_cell() -> Vector2i:
	# Sem wrap de propósito: a prévia da seleção precisa acompanhar o mouse na tela.
	return _view.mouse_cell_raw()

## Retângulo de células entre o ponto onde o arraste começou e a célula atual.
func _selection_rect() -> Rect2i:
	var top_left := Vector2i(mini(_anchor.x, _current.x), mini(_anchor.y, _current.y))
	var bottom_right := Vector2i(maxi(_anchor.x, _current.x), maxi(_anchor.y, _current.y))
	return Rect2i(top_left, bottom_right - top_left + Vector2i.ONE)


## Itens dentro da seleção, dos mais perto do início do arraste aos mais longe.
## As células da seleção vêm sem wrap: cada uma é enrolada antes de consultar
## os itens. Num mundo pequeno a seleção pode cobrir o mesmo pedaço mais de
## uma vez, então cada célula real é visitada uma vez só.
func _items_in_selection() -> Array[GroundItem]:
	var found: Array[GroundItem] = []
	var seen: Dictionary[Vector2i, bool] = {}
	var rect := _selection_rect()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := _world.wrap_cell(Vector2i(x, y))
			if seen.has(cell):
				continue
			seen[cell] = true
			var item := _items.get_item(cell)
			if item != null:
				found.append(item)
	# Distância com wrap: a "mais perto" respeita a volta do mundo.
	var anchor := _world.wrap_cell(_anchor)
	found.sort_custom(func(a: GroundItem, b: GroundItem) -> bool:
		return _world.wrapped_offset(anchor, a.cell).length_squared() \
				< _world.wrapped_offset(anchor, b.cell).length_squared())
	return found

func _apply(unmark: bool) -> void:
	for item in _items_in_selection():
		if unmark:
			_collection.unmark_item(item)
			continue
		if not _collection.has_free_bandwidth():
			print("bandwidth cheia")
			return
		_collection.mark_item(item)  # fora do alcance: ignora em silêncio


# Prévia da seleção enquanto arrasta.
func _draw() -> void:
	if not _dragging:
		return
	var tile := Vector2(_view.tile_set.tile_size)
	var rect := _selection_rect()
	var top_left := _view.to_global(_view.map_to_local(rect.position) - tile / 2.0)
	var rect_size := Vector2(rect.size) * tile
	var color := UNMARK_COLOR if Input.is_action_pressed("unmark_modifier") else MARK_COLOR
	draw_rect(Rect2(to_local(top_left), rect_size), Color(color, 0.25))
	draw_rect(Rect2(to_local(top_left), rect_size), color, false, 2.0)
