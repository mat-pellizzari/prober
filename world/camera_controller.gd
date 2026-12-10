class_name CameraController
extends Camera2D
## Câmera do jogo: movimento (WASD e arrastar com o botão do meio) e zoom
## pela roda do mouse, focado no cursor.
##
## Roda com o jogo pausado (process_mode ALWAYS), como a UI.
## Não conhece o mundo nem os chunks: só move e dá zoom. Quem precisar saber
## onde a câmera está lê `global_position` e `zoom`.
##
## Ações necessárias no Input Map:
##   camera_up (W), camera_down (S), camera_left (A), camera_right (D)
##   camera_drag (botão do meio do mouse)
## A roda do mouse é lida direto do evento, não precisa de ação.

## Velocidade do movimento por teclado, em pixels DE TELA por segundo.
## Dividida pelo zoom, para a velocidade percebida ser a mesma em qualquer zoom.
@export var move_speed: float = 600.0

## Limites do zoom (1.0 = tamanho normal; maior = mais perto).
@export var zoom_min: float = 0.5
@export var zoom_max: float = 3.0

## Fator multiplicativo aplicado a cada "clique" da roda.
@export var zoom_step: float = 1.1

var _dragging := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position_smoothing_enabled = false  # sem delay: a posição é exata


## Centraliza a câmera numa posição global.
func focus_on(world_position: Vector2) -> void:
	global_position = world_position


func _process(delta: float) -> void:
	var direction := Input.get_vector(
			"camera_left", "camera_right", "camera_up", "camera_down")
	if direction == Vector2.ZERO:
		return
	global_position += direction * move_speed * delta / zoom.x


# _unhandled_input: se um botão da UI (ex.: "Próximo tick") consumir o clique,
# a câmera não reage.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_drag"):
		_dragging = true
	elif event.is_action_released("camera_drag"):
		_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		# Arrastar move o mundo junto com o mouse, então a câmera vai no sentido oposto.
		global_position -= (event as InputEventMouseMotion).relative / zoom.x
	elif event is InputEventMouseButton and event.is_pressed():
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at_cursor(zoom_step)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at_cursor(1.0 / zoom_step)


## Aplica o zoom mantendo parado o ponto do mundo que está sob o cursor.
## Com a câmera centralizada na tela, o ponto sob o cursor é:
##   global_position + deslocamento_do_cursor / zoom
## Para esse ponto não se mover, compensamos a posição pela diferença
## entre o valor antes e depois do zoom.
func _zoom_at_cursor(factor: float) -> void:
	var old_zoom := zoom.x
	var new_zoom := clampf(old_zoom * factor, zoom_min, zoom_max)
	if is_equal_approx(old_zoom, new_zoom):
		return  # já no limite
	var cursor_offset := get_viewport().get_mouse_position() - get_viewport_rect().size / 2.0
	global_position += cursor_offset / old_zoom - cursor_offset / new_zoom
	zoom = Vector2(new_zoom, new_zoom)
