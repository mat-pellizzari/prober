class_name BlockType
extends Resource
## Define o que um bloco é. Cada tipo de bloco do jogo é um .tres desta classe.

@export var id: StringName
@export var display_name: String

@export_group("Visual")
## Coordenadas do tile no atlas do TileSet usado pelo TileMapLayer.
@export var atlas_coords: Vector2i

@export_group("Quebra")
## Dano total necessário para quebrar o bloco.
## Cada probe causa dano conforme o seu poder (1 no probe inicial).
@export var resistance: int = 1
## Item que aparece na célula quando o bloco quebra (sempre 1 item).
@export var drop_item: ItemType
