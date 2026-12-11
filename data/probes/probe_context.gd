class_name ProbeContext
extends RefCounted
## Sistemas que um Probe (e o ProbeType que ele carrega) pode usar.
## Sistema novo = um campo aqui e uma linha no construtor.

var world: WorldData
var structures: StructureMap
var collection: CollectionSystem
var view: WorldView
var fog: FogLayer


func _init(p_world: WorldData, p_structures: StructureMap,
		p_collection: CollectionSystem, p_view: WorldView, p_fog: FogLayer) -> void:
	world = p_world
	structures = p_structures
	collection = p_collection
	view = p_view
	fog = p_fog
