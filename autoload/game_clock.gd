extends Node
## Relógio do jogo: conta o dia, emite o tick e controla a pausa global.
## process_mode = ALWAYS para poder ouvir o input de pausa mesmo pausado;
## a contagem de tempo é bloqueada manualmente enquanto pausado.

## Duração de um dia em segundos reais (provisório: 8 min).
var day_duration: float = 480.0

var day: int = 0
var _elapsed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if is_paused():
		return
	_elapsed += delta
	if _elapsed >= day_duration:
		_elapsed -= day_duration
		_advance_day()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


## Fração do dia atual já decorrida (0.0 a 1.0), útil para o HUD.
func day_progress() -> float:
	return _elapsed / day_duration


func is_paused() -> bool:
	return get_tree().paused


func set_paused(value: bool) -> void:
	if is_paused() == value:
		return
	get_tree().paused = value
	EventBus.pause_changed.emit(value)


func toggle_pause() -> void:
	set_paused(not get_tree().paused)


## Encerra o dia atual imediatamente e começa o próximo.
func skip_to_next_tick() -> void:
	_elapsed = 0.0
	_advance_day()


func _advance_day() -> void:
	day += 1
	EventBus.tick_happened.emit(day)
