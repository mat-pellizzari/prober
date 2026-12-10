class_name ItemType
extends Resource
## Define o que um item é. Cada item do jogo é um .tres desta classe.

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D

@export_group("Rendimento")
## Recurso que este item rende ao ser coletado e processado.
@export var resource_id: StringName
## Rendimento minimo
@export_range(1, 3) var base_yield: int = 1
## Teto de rendimento
@export_range(1, 3) var max_yield: int = 3

@export_group("Validade")
## Ticks até o item estragar. 0 = nunca estraga.
@export var ground_life_ticks: int = 0

@export_group("Prioridade de coleta")
## Os dois entram, combinados, na marcação automática do beacon.
## A fórmula exata fica para depois.
@export var rarity: int = 0
