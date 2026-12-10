extends CanvasLayer

@onready var energy_label: Label = %EnergyLabel
@onready var day_label: Label = %DayLabel
@onready var resources_list: VBoxContainer = %ResourcesList
@onready var paused_label: Label = %PausedLabel
@onready var ammo_label: Label = %AmmoLabel
@onready var skip_button: Button = %SkipButton
@onready var bandwidth_label: Label = %BandwidthLabel

var _resource_labels: Dictionary = {}


func _ready() -> void:
	EventBus.energy_changed.connect(_on_energy_changed)
	EventBus.tick_happened.connect(_on_tick_happened)
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.ammo_changed.connect(_on_ammo_changed)
	EventBus.ammo_selected.connect(_on_ammo_selected)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.bandwidth_changed.connect(_on_bandwidth_changed)

	skip_button.text = "Próximo tick"
	skip_button.pressed.connect(GameClock.skip_to_next_tick)
	paused_label.text = "PAUSADO"

	# Estado inicial (não depende de ter pegado um sinal antes de existir)
	_on_pause_changed(GameClock.is_paused())
	_on_energy_changed(EnergySystem.energy)   # AJUSTAR: nome do getter/variável
	_on_tick_happened(GameClock.day)          # AJUSTAR: nome do getter/variável
	_on_bandwidth_changed(0, 0)
	_refresh_ammo()


func _on_energy_changed(value: int) -> void:
	energy_label.text = "Energia: %d" % value


func _on_tick_happened(day: int) -> void:
	day_label.text = "Dia %d" % day


func _on_bandwidth_changed(used: int, total: int) -> void:
	bandwidth_label.text = "Bandwidth: %d/%d" % [used, total]


func _on_ammo_changed(_type: ProbeType, _total: int) -> void:
	_refresh_ammo()


func _on_ammo_selected(_type: ProbeType) -> void:
	_refresh_ammo()


## Mostra todos os tipos de munição; ">" marca o selecionado.
func _refresh_ammo() -> void:
	var lines: Array[String] = []
	for type in AmmoPool.types():
		var mark := "> " if type == AmmoPool.selected() else "   "
		lines.append("%s%s: %d" % [mark, type.display_name, AmmoPool.get_amount(type)])
	ammo_label.text = "\n".join(lines)


func _on_pause_changed(is_paused: bool) -> void:
	paused_label.visible = is_paused


func _on_resources_changed(resource_id, total: int) -> void:
	var label: Label = _resource_labels.get(resource_id)
	if label == null:
		label = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		resources_list.add_child(label)
		_resource_labels[resource_id] = label
	label.text = "%s: %d" % [resource_id, total]
