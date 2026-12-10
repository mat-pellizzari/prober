class_name StructureProbeType
extends ProbeType
## Probe de estrutura: remove os blocos do footprint (qualquer resistência,
## sem item) e instala a estrutura. Se chega ao alcance máximo sem acertar
## nada, instala na última célula. Serve para qualquer StructureType.

@export var structure: StructureType


func on_hit(probe: Probe, cell: Vector2i) -> void:
	_install(probe, cell)


func on_expired(probe: Probe) -> void:
	_install(probe, probe.current_cell())


func _install(probe: Probe, cell: Vector2i) -> void:
	var ctx := probe.context
	cell = ctx.world.wrap_cell(cell)
	# Ocupado por outra estrutura: o probe se perde.
	# (Instalar ao lado, sem destruí-la, fica para o próximo passo.)
	if not ctx.structures.can_place(cell, structure.footprint):
		return
	for y in structure.footprint.y:
		for x in structure.footprint.x:
			ctx.world.remove_block(cell + Vector2i(x, y))  # no-op se já vazio
	structure.build(probe, cell)
