extends Node
## Munição da Prober: quantidade por ProbeType e o tipo selecionado.
## Só guarda dados e emite sinais, no padrão do ResourcePool.

var _amounts: Dictionary[ProbeType, int] = {}
## Ordem de registro = ordem das teclas 1, 2, ...
var _order: Array[ProbeType] = []
var _selected: ProbeType


func add(type: ProbeType, amount: int) -> void:
	if amount <= 0:
		return
	if not _amounts.has(type):
		_amounts[type] = 0
		_order.append(type)
	_amounts[type] += amount
	if _selected == null:
		_selected = type
		EventBus.ammo_selected.emit(type)
	EventBus.ammo_changed.emit(type, _amounts[type])


## Gasta 1 unidade. Retorna false se não há munição desse tipo.
func consume(type: ProbeType) -> bool:
	if get_amount(type) <= 0:
		return false
	_amounts[type] -= 1
	EventBus.ammo_changed.emit(type, _amounts[type])
	return true


func get_amount(type: ProbeType) -> int:
	return _amounts.get(type, 0)


func types() -> Array[ProbeType]:
	return _order


func selected() -> ProbeType:
	return _selected


func select(type: ProbeType) -> void:
	if type == _selected or not _amounts.has(type):
		return
	_selected = type
	EventBus.ammo_selected.emit(type)


func select_index(index: int) -> void:
	if index >= 0 and index < _order.size():
		select(_order[index])


func select_next() -> void:
	if _order.is_empty():
		return
	select(_order[(_order.find(_selected) + 1) % _order.size()])


func reset() -> void:
	for type in _order:
		EventBus.ammo_changed.emit(type, 0)
	_amounts.clear()
	_order.clear()
	_selected = null
