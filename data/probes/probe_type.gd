class_name ProbeType
extends Resource
## Um tipo de probe/munição: dados e comportamento. O nó Probe só voa e chama
## on_hit / on_expired. Para um comportamento novo, estenda esta classe.

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
## Cor do círculo provisório, até existir arte.
@export var color: Color = Color.WHITE
## Dano causado ao bloco atingido (tipos de estrutura ignoram).
@export var power: int = 1
## Alcance máximo, em células.
@export var max_range_cells: int = 20
## Velocidade de voo em pixels por segundo.
@export var speed: float = 400.0


## O probe encontrou um bloco em `cell`. O probe é destruído logo depois.
func on_hit(probe: Probe, cell: Vector2i) -> void:
	probe.context.world.apply_damage(cell, power)

## Este probe para ao bater numa estrutura com colisão? Por padrão voa por cima.
func stops_at_structures() -> bool:
	return false

## Este probe colide com blocos? Por padrão sim.
func collides_with_blocks() -> bool:
	return true

## Um segundo clique detona este probe em voo? Por padrão não.
func detonates_on_click() -> bool:
	return false

## O probe chegou ao alcance máximo sem acertar nada.
func on_expired(_probe: Probe) -> void:
	pass
