class_name CollectionSystem
extends Node
## Executa a coleta na virada do tick e, só depois, envelhece os itens que sobraram.
## Avisa o HUD (EventBus.bandwidth_changed) sempre que a bandwidth usada muda.

var _items: ItemManager
var _beacons: Array[Beacon] = []


func setup(items: ItemManager) -> void:
	_items = items
	EventBus.tick_happened.connect(_on_tick_happened)
	EventBus.item_spoiled.connect(_on_item_spoiled)
	EventBus.structure_removed.connect(_on_structure_removed)


func add_beacon(beacon: Beacon) -> void:
	_beacons.append(beacon)
	_emit_bandwidth()


func remove_beacon(beacon: Beacon) -> void:
	_beacons.erase(beacon)
	_emit_bandwidth()


func _on_tick_happened(_day: int) -> void:
	for beacon in _beacons:
		for cell in beacon.marked_cells():
			_collect(cell)
		beacon.clear_marks()
	_items.age_all()
	_emit_bandwidth()

## Beacon removido: solta as marcações (o item volta a ficar livre) e sai da lista.
func _on_structure_removed(structure: Node) -> void:
	var beacon := structure as Beacon
	if beacon == null:
		return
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
	_emit_bandwidth()


## Marca o item no primeiro beacon que o aceitar (alcance e bandwidth livre).
## Se algum beacon já marcou este item, não marca de novo: o mesmo item
## não pode gastar a bandwidth de dois beacons.
func mark_item(item: GroundItem) -> bool:
	for beacon in _beacons:
		if beacon.is_marked(item.cell):
			return false
	for beacon in _beacons:
		if beacon.mark(item):
			_emit_bandwidth()
			return true
	return false


func unmark_item(item: GroundItem) -> void:
	for beacon in _beacons:
		beacon.unmark(item.cell)
	_emit_bandwidth()


## Algum beacon ainda tem bandwidth livre?
func has_free_bandwidth() -> bool:
	for beacon in _beacons:
		if beacon.free_bandwidth() > 0:
			return true
	return false


func _emit_bandwidth() -> void:
	var total := 0
	var used := 0
	for beacon in _beacons:
		total += beacon.bandwidth
		used += beacon.bandwidth - beacon.free_bandwidth()
	EventBus.bandwidth_changed.emit(used, total)
