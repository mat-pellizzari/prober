class_name BeaconType
extends StructureType
## Tipo de beacon: bandwidth de coleta e raio do pocket.

@export var bandwidth: int = 5
## Raio do pocket, em células.
@export var radius: int = 10


func build(probe: Probe, cell: Vector2i) -> void:
	var ctx := probe.context
	var beacon := Beacon.new()
	probe.get_parent().add_child(beacon)
	if not beacon.setup(ctx.world, cell, self, ctx.structures, ctx.view):
		return  # não coube: o beacon já se liberou
	ctx.collection.add_beacon(beacon)
