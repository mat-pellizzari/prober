extends Node
## consumidoras (custo > 0) ou produtoras (custo < 0). A cada tick o custo
## líquido é debitado. Energia em 0 quando um tick acontece = game over.

const START_ENERGY := 8

var energy := START_ENERGY

var _costs: Dictionary[Node, int] = {}


func _ready() -> void:
	EventBus.tick_happened.connect(_on_tick_happened)


## Começa uma run: energia inicial e game over zerado. Emite energy_changed.
func reset() -> void:
	energy = START_ENERGY
	EventBus.energy_changed.emit(energy)


## Registra (ou atualiza) o custo por tick de uma fonte. Custo negativo = produz.
## O registro é removido sozinho quando o nó sai da árvore.
func add_consumer(source: Node, cost: int) -> void:
	_costs[source] = cost
	var cleanup := remove_consumer.bind(source)
	if not source.tree_exiting.is_connected(cleanup):
		source.tree_exiting.connect(cleanup)


func remove_consumer(source: Node) -> void:
	_costs.erase(source)


## Custo líquido por tick (consumo menos produção).
func net_cost() -> int:
	var total := 0
	for cost in _costs.values():
		total += cost
	return total


func _on_tick_happened(_day: int) -> void:
	if energy <= 0:
		EventBus.game_over.emit()
		return
		
	energy = maxi(0, energy - net_cost())
	EventBus.energy_changed.emit(energy)
