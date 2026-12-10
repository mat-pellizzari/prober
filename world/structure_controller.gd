class_name StructureController
extends Node
## Decide qual estrutura o player controla. A ação `interact` sobre uma
## estrutura controlável a assume; `interact` fora de qualquer uma solta o controle.

var _view: WorldView
var _structures: StructureMap
var _controlled: Node


func setup(view: WorldView, structures: StructureMap) -> void:
	_view = view
	_structures = structures
	EventBus.structure_removed.connect(_on_structure_removed)


func _unhandled_input(event: InputEvent) -> void:
	# DEBUG temporário: Delete remove a estrutura sob o mouse. Apagar depois.
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_DELETE:
		_debug_remove_under_mouse()
		return
	if not event.is_action_pressed("interact"):
		return
	var cell := _view.mouse_cell()
	var target := _structures.get_structure(cell)
	if target != null and not target.has_method("set_controlled"):
		target = null
	_set_controlled(target)


func _set_controlled(target: Node) -> void:
	if target == _controlled:
		return
	if _controlled != null:
		_controlled.call("set_controlled", false)
	_controlled = target
	if _controlled != null:
		_controlled.call("set_controlled", true)


## A estrutura controlada foi removida: só esquece a referência.
func _on_structure_removed(structure: Node) -> void:
	if structure == _controlled:
		_controlled = null


# DEBUG temporário (junto com o Delete acima).
func _debug_remove_under_mouse() -> void:
	var target := _structures.get_structure(_view.mouse_cell()) as Structure
	if target == null:
		print("debug: nenhuma estrutura removível sob o mouse")
		return
	target.remove()
