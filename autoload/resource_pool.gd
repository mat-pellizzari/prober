extends Node
## Pool global de recursos coletados. Sem teto de capacidade.

var _amounts: Dictionary[StringName, int] = {}


## Soma `amount` ao recurso. Quantidades menores ou iguais a 0 são ignoradas.
func add(resource_id: StringName, amount: int) -> void:
	if amount <= 0:
		return
	_amounts[resource_id] = get_amount(resource_id) + amount
	EventBus.resources_changed.emit(resource_id, _amounts[resource_id])


func get_amount(resource_id: StringName) -> int:
	return _amounts.get(resource_id, 0)


## Zera o pool (início de uma run). Avisa cada recurso que tinha saldo.
func reset() -> void:
	var ids := _amounts.keys()
	_amounts.clear()
	for id in ids:
		EventBus.resources_changed.emit(id, 0)
