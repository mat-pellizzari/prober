class_name Prober
extends Node2D
## A torreta colossal. Ocupa um footprint no grid e tem um canhão que segue
## o mouse com delay enquanto a Prober está controlada.
## Disparo, cooldown e munição vêm no próximo passo.

const FOOTPRINT := Vector2i(3, 3)

const ENERGY_COST := 2

## Suavização do giro: maior = o canhão acompanha o mouse mais rápido.
@export var turn_speed: float = 6.0
## Distância do centro até a ponta do canhão, em pixels.
@export var barrel_length: float = 32.0

## Segundos entre tiros.
@export var cooldown: float = 30.0
## Alcance máximo do tiro, em células.
@export var range_cells: int = 20
## Raio de visão da Prober, em células (a intel vai aumentar isso depois).
@export var vision_radius: int = 15
## Dano de cada probe.
@export var probe_power: int = 1

var beacon: Beacon

var ammo := 200

## Probe detonável (PingProbe) em voo: só um por vez.
var _flying_detonable: Probe

var _cooldown_left := 0.0

var _context: ProbeContext
var _view: WorldView

## Posição real: centro do corpo, em coordenadas locais do WorldView.
## O nó fica parado nela; o desenho é repetido em todas as cópias visíveis.
var _real_pos := Vector2.ZERO
## Deslocamentos das cópias visíveis, relativos à posição real.
var _offsets: Array[Vector2] = []

var controlled := false

var _aim_angle := 0.0
var _body_size := Vector2.ZERO


## Registra a Prober no centro do mapa e a posiciona.
func setup(context: ProbeContext, beacon_type: BeaconType) -> void:
	_context = context
	var world := context.world
	var structures := context.structures
	var view := context.view
	_view = view
	var tile := Vector2(view.tile_set.tile_size)

	_body_size = tile * Vector2(FOOTPRINT)

	var origin := world.size / 2 - FOOTPRINT / 2
	# Sem colisão: os probes que ela mesma dispara saem de dentro do footprint.
	if not structures.place(self, origin, FOOTPRINT, false):
		push_error("Prober: não coube no mapa")
		return
	beacon = Beacon.new()
	add_child(beacon)
	beacon.setup(world, origin + FOOTPRINT / 2, beacon_type)  # embutido: sem corpo próprio
	EnergySystem.add_consumer(self, ENERGY_COST)
	var top_left := view.map_to_local(origin) - tile / 2.0
	global_position = view.to_global(top_left + _body_size / 2.0)
	_real_pos = view.to_local(global_position)
	view.images_changed.connect(_update_images)
	_update_images()

func set_controlled(value: bool) -> void:
	controlled = value
	queue_redraw()


## Direção em que o canhão está apontando (vetor unitário).
func get_aim_direction() -> Vector2:
	return Vector2.from_angle(_aim_angle)


## Posição global da ponta do canhão, de onde os probes vão sair.
func get_muzzle_position() -> Vector2:
	return global_position + get_aim_direction() * barrel_length

## Recalcula em quais cópias do mapa a Prober aparece.
func _update_images() -> void:
	_offsets = _view.image_offsets(_real_pos)
	queue_redraw()

func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if not controlled:
		return
	# Mira na cópia da Prober mais próxima do mouse: se o mouse está sobre outra
	# cópia do mapa, o canhão aponta para ela (o caminho mais curto com wrap).
	var to_mouse = _view.wrapped_vector(
			_real_pos, _view.to_local(get_global_mouse_position()))
	var target_angle = to_mouse.angle()
	# Suavização exponencial: não depende do framerate.
	_aim_angle = lerp_angle(_aim_angle, target_angle, 1.0 - exp(-turn_speed * delta))
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		_try_fire()
	elif controlled and event.is_action_pressed("ammo_slot_1"):
		AmmoPool.select_index(0)
	elif controlled and event.is_action_pressed("ammo_slot_2"):
		AmmoPool.select_index(1)
	elif controlled and event.is_action_pressed("ammo_slot_3"):
		AmmoPool.select_index(2)
	elif controlled and event.is_action_pressed("ammo_next"):
		AmmoPool.select_next()


func _try_fire() -> void:
	if not controlled:
		return
	var type := AmmoPool.selected()
	if type == null:
		return
	# Munição detonável já em voo: o clique pinga em vez de lançar outro,
	# sem gastar munição nem cooldown.
	if type.detonates_on_click() and _has_flying_detonable():
		_flying_detonable.detonate()
		return
	if _cooldown_left > 0.0 or not AmmoPool.consume(type):
		return
	var probe := Probe.new()
	get_parent().add_child(probe)  # no pai, para não se mover com a torreta
	probe.launch(type, _context, get_muzzle_position(), get_aim_direction())
	if type.detonates_on_click():
		_flying_detonable = probe
	_cooldown_left = cooldown


func _has_flying_detonable() -> bool:
	return is_instance_valid(_flying_detonable) \
			and not _flying_detonable.is_queued_for_deletion()

# Visual provisório, até existir arte. Desenha uma vez por cópia visível.
func _draw() -> void:
	for offset in _offsets:
		_draw_one(offset)


func _draw_one(offset: Vector2) -> void:
	if beacon != null:
		beacon.draw_area(self, offset, float(_view.tile_set.tile_size.x))
	var half := _body_size / 2.0
	var body := Rect2(offset - half, _body_size)
	draw_rect(body, Color(0.35, 0.37, 0.42))
	if controlled:
		draw_rect(body, Color(1.0, 0.85, 0.2), false, 2.0)
	# O canhão gira em volta do centro desta cópia.
	draw_set_transform(offset, _aim_angle)
	draw_rect(Rect2(0.0, -3.0, barrel_length, 6.0), Color(0.75, 0.78, 0.85))
	draw_set_transform(Vector2.ZERO)
