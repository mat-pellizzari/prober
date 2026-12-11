class_name Probe
extends Node2D
## Probe: voa em linha reta na direção do disparo. A cada passo consulta o
## WorldData; no primeiro bloco que encontra chama type.on_hit e é destruído.
## Se o tipo para em estruturas (type.stops_at_structures), uma estrutura com
## colisão também conta como acerto. Se chega ao alcance máximo sem acertar
## nada, chama type.on_expired e é destruído. Poder, alcance, velocidade e
## comportamento vêm do ProbeType.
##
## O mundo dá a volta: o probe atravessa a borda e reaparece do outro lado.
##   - _real_pos: posição real, em coordenadas locais do WorldView, sempre
##     dentro do mundo. É a que vale para células e colisão.
##   - global_position: acompanha a posição real.
##   - o desenho é repetido em todas as cópias do mapa que a câmera está vendo
##     (WorldView.image_offsets).
##
## Premissa: o WorldView não tem rotação e está em escala 1.

var type: ProbeType
## Sistemas do jogo, para o ProbeType agir sobre o mundo.
var context: ProbeContext
## Última célula livre (sem bloco e sem estrutura com colisão) por onde o
## probe passou. No acerto, é a célula logo antes do que ele atingiu. Só vale
## se `has_last_free_cell`: se o primeiro passo já acerta, não existe.
var last_free_cell := Vector2i.ZERO
var has_last_free_cell := false

var _real_pos := Vector2.ZERO
var _direction := Vector2.RIGHT
var _max_distance := 0.0
var _max_step := 0.0
var _travelled := 0.0
## Deslocamentos das cópias visíveis, relativos à posição real.
var _offsets: Array[Vector2] = []


## Dispara o probe. `from` é uma posição global (a boca do canhão).
func launch(p_type: ProbeType, p_context: ProbeContext, from: Vector2,
		direction: Vector2) -> void:
	type = p_type
	context = p_context
	_direction = direction
	_max_distance = float(type.max_range_cells * context.view.tile_set.tile_size.x)
	# Passos menores que meia célula: o probe nunca pula uma célula.
	_max_step = context.view.tile_set.tile_size.x * 0.4
	_real_pos = context.view.wrap_local(context.view.to_local(from))
	# Com o jogo pausado o probe não se move, mas a câmera sim.
	context.view.images_changed.connect(_update_visual)
	_update_visual()


## Célula em que o probe está agora, já dentro do mundo.
func current_cell() -> Vector2i:
	return context.world.wrap_cell(context.view.local_to_map(_real_pos))

## Encerra o probe agora, como se tivesse chegado ao alcance máximo.
func detonate() -> void:
	if is_queued_for_deletion():
		return
	type.on_expired(self)
	queue_free()

func _process(delta: float) -> void:
	var remaining := type.speed * delta
	while remaining > 0.0:
		var step := minf(remaining, _max_step)
		remaining -= step
		_real_pos = context.view.wrap_local(_real_pos + _direction * step)
		_travelled += step
		if _resolve_cell():
			return
		if _travelled >= _max_distance:
			detonate()
			return
	_update_visual()


## Olha a célula atual. Retorna true se o probe terminou (acertou um bloco ou,
## se o tipo para em estruturas, uma estrutura com colisão).
func _resolve_cell() -> bool:
	var cell := current_cell()
	var hit_block := type.collides_with_blocks() and not context.world.is_empty(cell)
	var hit_structure := type.stops_at_structures() and context.structures.is_solid(cell)
	if not hit_block and not hit_structure:
		last_free_cell = cell
		has_last_free_cell = true
		return false
	type.on_hit(self, cell)
	queue_free()
	return true


## Acompanha a posição real e recalcula em quais cópias do mapa aparece.
## Só pede redesenho quando a lista de cópias muda.
func _update_visual() -> void:
	global_position = context.view.to_global(_real_pos)
	var offsets = context.view.image_offsets(_real_pos)
	if offsets != _offsets:
		_offsets = offsets
		queue_redraw()


# Visual provisório, até existir arte. Um círculo por cópia visível.
func _draw() -> void:
	for offset in _offsets:
		draw_circle(offset, 3.0, type.color)
