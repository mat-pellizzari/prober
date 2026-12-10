class_name StructureProbeType
extends ProbeType
## Probe de estrutura. Todo acerto causa dano ao bloco atingido (como qualquer
## probe) e, além disso, tenta instalar a estrutura:
##   - normal: na última célula livre antes do impacto. Se o footprint inteiro
##     não couber ali (bloco ou outra estrutura no caminho), só o dano
##     acontece e o probe some.
##   - `forces_footprint`: no próprio ponto do impacto, removendo os blocos do
##     footprint (sem item). Instala antes de aplicar o dano.
## Se chega ao alcance máximo sem acertar nada, instala na célula atual (com
## a mesma regra de footprint). Serve para qualquer StructureType.

@export var structure: StructureType


func stops_at_structures() -> bool:
	return true


func on_hit(probe: Probe, cell: Vector2i) -> void:
	if structure.forces_footprint:
		_install_forced(probe, cell)
		super.on_hit(probe, cell)
		return
	super.on_hit(probe, cell)
	if probe.has_last_free_cell:
		_install_free(probe, probe.last_free_cell)


func on_expired(probe: Probe) -> void:
	if structure.forces_footprint:
		_install_forced(probe, probe.current_cell())
	else:
		_install_free(probe, probe.current_cell())


## Só instala se o footprint inteiro estiver livre de estruturas e de blocos.
func _install_free(probe: Probe, cell: Vector2i) -> void:
	var ctx := probe.context
	cell = ctx.world.wrap_cell(cell)
	if not ctx.structures.can_place(cell, structure.footprint):
		return
	for y in structure.footprint.y:
		for x in structure.footprint.x:
			if not ctx.world.is_empty(cell + Vector2i(x, y)):
				return
	structure.build(probe, cell)


## Remove os blocos do footprint (qualquer resistência, sem item) e instala.
## Nunca sobrescreve outra estrutura: se não couber, não instala.
func _install_forced(probe: Probe, cell: Vector2i) -> void:
	var ctx := probe.context
	cell = ctx.world.wrap_cell(cell)
	if not ctx.structures.can_place(cell, structure.footprint):
		return
	for y in structure.footprint.y:
		for x in structure.footprint.x:
			ctx.world.remove_block(cell + Vector2i(x, y))  # no-op se já vazio
	structure.build(probe, cell)
