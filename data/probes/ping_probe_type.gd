class_name PingProbeType
extends ProbeType
## PingProbe (Explore). Não colide com blocos nem com estruturas: voa por cima
## de tudo, não causa dano e "pinga" revelando um círculo na fog
## (FogLayer.reveal). Pinga ao chegar ao alcance máximo ou quando o jogador
## clica de novo com este tipo selecionado (ver Prober._try_fire).

## Raio da revelação, em células.
@export var reveal_radius: int = 10


func collides_with_blocks() -> bool:
	return false


func detonates_on_click() -> bool:
	return true


## Nunca é chamado (não colide com blocos), mas garante que não cause dano.
func on_hit(_probe: Probe, _cell: Vector2i) -> void:
	pass


## Alcance máximo ou clique do jogador (Probe.detonate): pinga.
func on_expired(probe: Probe) -> void:
	probe.context.fog.reveal(probe.current_cell(), reveal_radius)
