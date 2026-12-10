class_name StructureType
extends Resource
## Um tipo de estrutura lançável. Só dados; `build` cria o nó da estrutura.
## Para um tipo novo, estenda esta classe e sobrescreva `build`.

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
## Cor do desenho provisório, até existir arte.
@export var color: Color = Color.WHITE
## Células ocupadas, a partir do canto superior esquerdo.
@export var footprint := Vector2i.ONE
## Custo de energia por tick, em inteiros (escala dobrada).
@export var energy_cost: int = 0
## Probes que param em estruturas batem nesta? (false = voam por cima)
@export var has_collision := true
## Ocupa o footprint de qualquer jeito: remove os blocos dele (sem item) em vez
## de desistir quando não cabe. Nunca sobrescreve outra estrutura.
@export var forces_footprint := false

## Cria a estrutura em `cell`. O probe fornece o mundo e os sistemas.
func build(_probe: Probe, _cell: Vector2i) -> void:
	push_error("StructureType.build não implementado em '%s'" % id)
