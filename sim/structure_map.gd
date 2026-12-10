class_name StructureMap
extends RefCounted
## Registro de quais estruturas ocupam quais células. Sem nós visuais.
## Estruturas podem ocupar mais de uma célula (footprint).

var _world: WorldData
var _by_cell: Dictionary[Vector2i, Node] = {}
var _cells_of: Dictionary[Node, Array] = {}
## Se a estrutura tem colisão (probes que param em estruturas batem nela).
var _solid: Dictionary[Node, bool] = {}

func _init(world: WorldData) -> void:
	_world = world
	EventBus.structure_removed.connect(remove)


## Cabe uma estrutura com esse footprint, com canto superior esquerdo em `origin`?
func can_place(origin: Vector2i, footprint: Vector2i) -> bool:
	for cell in _footprint_cells(origin, footprint):
		if _by_cell.has(cell):
			return false
	return true


## Registra a estrutura. Retorna false se já estiver registrada ou se
## alguma célula estiver ocupada (nada é sobrescrito).
func place(structure: Node, origin: Vector2i, footprint: Vector2i, has_collision := true) -> bool:
	if _cells_of.has(structure) or not can_place(origin, footprint):
		return false
	var cells := _footprint_cells(origin, footprint)
	for cell in cells:
		_by_cell[cell] = structure
	_cells_of[structure] = cells
	_solid[structure] = has_collision
	return true


## Libera as células da estrutura. Chame antes de destruí-la.
func remove(structure: Node) -> void:
	for cell in _cells_of.get(structure, []):
		_by_cell.erase(cell)
	_cells_of.erase(structure)
	_solid.erase(structure)


## Estrutura na célula, ou null se estiver livre.
func get_structure(cell: Vector2i) -> Node:
	return _by_cell.get(_world.wrap_cell(cell))


func is_occupied(cell: Vector2i) -> bool:
	return _by_cell.has(_world.wrap_cell(cell))

## Há uma estrutura com colisão na célula?
func is_solid(cell: Vector2i) -> bool:
	var structure: Node = _by_cell.get(_world.wrap_cell(cell))
	return structure != null and _solid.get(structure, true)

func cells_of(structure: Node) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	result.assign(_cells_of.get(structure, []))
	return result


func _footprint_cells(origin: Vector2i, footprint: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in footprint.y:
		for x in footprint.x:
			cells.append(_world.wrap_cell(origin + Vector2i(x, y)))
	return cells
