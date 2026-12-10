class_name GroundItem
extends Node2D
## Um item no chão. Guarda o contador regressivo de vida (estado que muda),
## enquanto o ItemType guarda só a vida total (dado fixo).
##
## O nó fica PARADO na posição real (centro da célula). Como o mundo dá a volta,
## o item é desenhado em todas as cópias do mapa que a câmera está vendo
## (WorldView.image_offsets). Os deslocamentos só são recalculados quando o
## conjunto de chunks muda (sinal images_changed).
##
## Premissa: o WorldView não tem rotação e está em escala 1.

const MARK_COLOR := Color(1.0, 0.2, 0.7)

var item_type: ItemType
var cell: Vector2i
var ticks_left := 0

var marked := false

var _view: WorldView
## Deslocamentos das cópias visíveis, relativos à posição real.
var _offsets: Array[Vector2] = []


func setup(p_item_type: ItemType, p_cell: Vector2i, view: WorldView) -> void:
	item_type = p_item_type
	cell = p_cell
	ticks_left = p_item_type.ground_life_ticks
	_view = view
	# `cell` já vem enrolada, então o centro da célula está dentro do mundo.
	global_position = view.to_global(view.map_to_local(cell))
	view.images_changed.connect(_update_images)
	_update_images()


func set_marked(value: bool) -> void:
	marked = value
	queue_redraw()


## Envelhece 1 tick. Retorna true se o item estragou.
## ground_life_ticks = 0 significa que nunca estraga.
func age() -> bool:
	if item_type.ground_life_ticks == 0:
		return false
	ticks_left -= 1
	return ticks_left <= 0


## Recalcula em quais cópias do mapa o item aparece.
func _update_images() -> void:
	_offsets = _view.image_offsets(_view.map_to_local(cell))
	queue_redraw()


# Visual provisório: o ícone do item, ou um quadradinho se não houver ícone.
# Marcado para coleta: contorno rosa em volta. Desenha uma vez por cópia visível.
func _draw() -> void:
	for offset in _offsets:
		_draw_one(offset)


func _draw_one(offset: Vector2) -> void:
	var item_size := Vector2(8.0, 8.0)
	if item_type != null and item_type.icon != null:
		item_size = item_type.icon.get_size()
		draw_texture(item_type.icon, offset - item_size / 2.0)
	else:
		var rect := Rect2(offset - item_size / 2.0, item_size)
		draw_rect(rect, Color(0.85, 0.85, 0.6))
		draw_rect(rect, Color.BLACK, false, 1.0)
	if marked:
		var pad := Vector2(2.0, 2.0)
		draw_rect(Rect2(offset - item_size / 2.0 - pad, item_size + pad * 2.0),
				MARK_COLOR, false, 2.0)
