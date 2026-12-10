class_name ItemManager
extends Node
## Cria os itens quando blocos quebram e os envelhece a cada tick.
## Mantém o registro célula -> item (base para o beacon marcar e coletar depois).

var _view: WorldView
var _items: Dictionary[Vector2i, GroundItem] = {}


func setup(view: WorldView) -> void:
	_view = view
	EventBus.block_broken.connect(_on_block_broken)


## Item na célula, ou null se não houver.
func get_item(cell: Vector2i) -> GroundItem:
	return _items.get(cell)


func _on_block_broken(cell: Vector2i, block_type: BlockType, drops_item: bool) -> void:
	if not drops_item or block_type.drop_item == null or _items.has(cell):
		return
	var item := GroundItem.new()
	add_child(item)
	item.setup(block_type.drop_item, cell, _view)
	_items[cell] = item
	EventBus.item_spawned.emit(cell, block_type.drop_item)


## Envelhece todos os itens 1 tick. Chamado pelo CollectionSystem, depois da coleta.
func age_all() -> void:
	for cell in _items.keys():
		var item := _items[cell]
		if item.age():
			EventBus.item_spoiled.emit(cell)
			remove_item(cell)


## Remove o item da célula (coletado ou estragado).
func remove_item(cell: Vector2i) -> void:
	var item: GroundItem = _items.get(cell)
	if item == null:
		return
	_items.erase(cell)
	item.queue_free()
