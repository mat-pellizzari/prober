class_name Structure
extends Node2D
## Base das estruturas lançadas. Cuida do que toda estrutura repete: ocupar o
## footprint no StructureMap, registrar o consumo de energia, guardar a
## posição real (coordenadas locais do WorldView) e redesenhar nas cópias
## visíveis do mapa. A estrutura concreta só escreve a lógica e o _draw.
##
## Para remover, sempre use remove() (nunca queue_free direto): ele avisa o
## EventBus e os sistemas (StructureMap, CollectionSystem...) se limpam.

## Células ocupadas, copiadas do StructureType na instalação.
var footprint := Vector2i.ONE

var _view: WorldView
## Posição real do centro do corpo, em coordenadas locais do WorldView.
var _real_pos := Vector2.ZERO
## Deslocamentos das cópias visíveis, relativos à posição real.
var _offsets: Array[Vector2] = []
var _removed := false


## Ocupa o footprint a partir de `cell` (canto superior esquerdo), registra a
## energia e começa a se desenhar. Retorna false se não coube; nesse caso
## nada foi registrado e quem chamou deve liberar o nó.
func install(p_type: StructureType, cell: Vector2i, structures: StructureMap,
		view: WorldView) -> bool:
	if not structures.place(self, cell, p_type.footprint, p_type.has_collision):
		return false
	_view = view
	footprint = p_type.footprint
	var tile := Vector2(view.tile_set.tile_size)
	var top_left := view.map_to_local(cell) - tile / 2.0
	_real_pos = view.wrap_local(top_left + tile * Vector2(footprint) / 2.0)
	global_position = view.to_global(_real_pos)
	EnergySystem.add_consumer(self, p_type.energy_cost)
	view.images_changed.connect(_update_images)
	_update_images()
	return true


## Remove a estrutura. Os sistemas se limpam pelo sinal structure_removed.
func remove() -> void:
	if _removed:
		return
	_removed = true
	EventBus.structure_removed.emit(self)
	queue_free()


## Tamanho do corpo em pixels (footprint x célula). Só vale depois do install.
func body_pixel_size() -> Vector2:
	return Vector2(_view.tile_set.tile_size) * Vector2(footprint)


func _update_images() -> void:
	_offsets = _view.image_offsets(_real_pos)
	queue_redraw()
