class_name CollectionSystem
extends Node
## Executa a coleta na virada do tick e, só depois, envelhece os itens que sobraram.
## Avisa o HUD (EventBus.bandwidth_changed) sempre que a bandwidth usada muda.
##
## Bandwidth compartilhada: beacons com pockets sobrepostos formam um grupo
## (encadeado: A toca B e B toca C = um grupo só, inclusive com o beacon da
## Prober). O limite de marcações é da soma das bandwidths do grupo. Beacons
## isolados são grupos de um beacon só. Os grupos são recalculados só quando
## um beacon entra ou sai.

var _items: ItemManager
var _beacons: Array[Beacon] = []

## Cada grupo é um Array[Beacon]; _group_of liga cada beacon ao seu grupo.
var _groups: Array[Array] = []
var _group_of: Dictionary[Beacon, Array] = {}

## Ordem em que as células foram marcadas (maior = mais recente). Serve para
## decidir quais marcações soltar quando um grupo perde bandwidth.
var _mark_seq := 0
var _mark_order: Dictionary[Vector2i, int] = {}


func setup(items: ItemManager) -> void:
	_items = items
	EventBus.tick_happened.connect(_on_tick_happened)
	EventBus.item_spoiled.connect(_on_item_spoiled)
	EventBus.structure_removed.connect(_on_structure_removed)


func add_beacon(beacon: Beacon) -> void:
	_beacons.append(beacon)
	_rebuild_groups()
	_emit_bandwidth()


func remove_beacon(beacon: Beacon) -> void:
	_beacons.erase(beacon)
	_rebuild_groups()  # se o grupo encolheu, solta as marcações em excesso
	_emit_bandwidth()


func _on_tick_happened(_day: int) -> void:
	for beacon in _beacons:
		for cell in beacon.marked_cells():
			_collect(cell)
		beacon.clear_marks()
	_mark_order.clear()
	_items.age_all()
	_emit_bandwidth()

## Beacon removido: solta as marcações (o item volta a ficar livre) e sai da lista.
func _on_structure_removed(structure: Node) -> void:
	var beacon := structure as Beacon
	if beacon == null:
		return
	for cell in beacon.marked_cells():
		_mark_order.erase(cell)
	beacon.clear_marks()
	remove_beacon(beacon)  # já emite bandwidth_changed

func _collect(cell: Vector2i) -> void:
	var item := _items.get_item(cell)
	if item == null:
		return
	var type := item.item_type
	var amount := randi_range(type.base_yield, maxi(type.base_yield, type.max_yield))
	ResourcePool.add(type.resource_id, amount)
	_items.remove_item(cell)


## Item estragado libera a bandwidth de quem o tinha marcado.
func _on_item_spoiled(cell: Vector2i) -> void:
	for beacon in _beacons:
		beacon.unmark(cell)
	_mark_order.erase(cell)
	_emit_bandwidth()


## Marca o item no beacon que o alcança, se o grupo dele tiver bandwidth livre.
## Se algum beacon já marcou este item, não marca de novo: o mesmo item
## não pode gastar a bandwidth duas vezes.
## Todo beacon que alcança um item está no mesmo grupo (os pockets dele se
## sobrepõem), então o primeiro que alcançar já decide.
func mark_item(item: GroundItem) -> bool:
	for beacon in _beacons:
		if beacon.is_marked(item.cell):
			return false
	for beacon in _beacons:
		if not beacon.in_range(item.cell):
			continue
		if _group_free(_group_of[beacon]) <= 0:
			return false
		if not beacon.mark(item):
			return false
		_mark_seq += 1
		_mark_order[item.cell] = _mark_seq
		_emit_bandwidth()
		return true
	return false


func unmark_item(item: GroundItem) -> void:
	for beacon in _beacons:
		beacon.unmark(item.cell)
	_mark_order.erase(item.cell)
	_emit_bandwidth()


## Algum grupo ainda tem bandwidth livre?
func has_free_bandwidth() -> bool:
	for group in _groups:
		if _group_free(group) > 0:
			return true
	return false


## Refaz os grupos por sobreposição de pockets (busca em largura, então a
## cadeia A-B-C cai no mesmo grupo). Depois solta o excesso de marcações.
func _rebuild_groups() -> void:
	_groups.clear()
	_group_of.clear()
	for start in _beacons:
		if _group_of.has(start):
			continue
		var group: Array[Beacon] = []
		var queue: Array[Beacon] = [start]
		_group_of[start] = group
		while not queue.is_empty():
			var current: Beacon = queue.pop_back()
			group.append(current)
			for other in _beacons:
				if not _group_of.has(other) and current.overlaps(other):
					_group_of[other] = group
					queue.append(other)
		_groups.append(group)
	_trim_excess()


## Grupo que ficou com mais marcações que bandwidth (um beacon saiu e o grupo
## se dividiu ou encolheu): solta as marcações mais recentes até caber.
func _trim_excess() -> void:
	for group in _groups:
		var excess := _group_used(group) - _group_total(group)
		if excess <= 0:
			continue
		var cells: Array[Vector2i] = []
		for beacon: Beacon in group:
			cells.append_array(beacon.marked_cells())
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return _mark_order.get(a, 0) > _mark_order.get(b, 0))
		for i in excess:
			for beacon: Beacon in group:
				beacon.unmark(cells[i])
			_mark_order.erase(cells[i])


func _group_total(group: Array) -> int:
	var total := 0
	for beacon: Beacon in group:
		total += beacon.bandwidth
	return total


func _group_used(group: Array) -> int:
	var used := 0
	for beacon: Beacon in group:
		used += beacon.marked_count()
	return used


func _group_free(group: Array) -> int:
	return _group_total(group) - _group_used(group)


func _emit_bandwidth() -> void:
	var total := 0
	var used := 0
	for beacon in _beacons:
		total += beacon.bandwidth
		used += beacon.marked_count()
	EventBus.bandwidth_changed.emit(used, total)
