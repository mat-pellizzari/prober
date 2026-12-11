extends Node2D

@onready var view: WorldView = $WorldView

## Tamanho do mundo em células. Precisa ser múltiplo de 16 (tamanho do chunk).
@export var world_size := Vector2i(1024, 1024)
## Fração das células que viram rocha. Só para teste, até existir geração de mundo.
@export_range(0.0, 1.0, 0.001) var rock_density := 0.02
## Munição inicial. Só para teste, até existir o início de run.
@export var starting_artillery := 200
@export var starting_beacons := 200
@export var starting_pings := 200

var world: WorldData
var structures: StructureMap

var items: ItemManager
var collection: CollectionSystem
var prober: Prober

func _ready() -> void:
	
	var dirt := load("res://data/blocks/dirt_block.tres") as BlockType
	var rock := load("res://data/blocks/rock_block.tres") as BlockType
	var types: Array[BlockType] = [dirt, rock]

	var started := Time.get_ticks_msec()
	world = WorldData.new(world_size, types)
	world.fill(dirt)
	print("fill: %d ms" % (Time.get_ticks_msec() - started))
	var rock_count := int(world_size.x * world_size.y * rock_density)
	for i in rock_count:
		world.set_block(Vector2i(randi() % world_size.x, randi() % world_size.y), rock)
	print("mundo %s: %d rochas, pronto em %d ms" % [
			world_size, rock_count, Time.get_ticks_msec() - started])
	view.bind(world)
	
	# Câmera: começa centralizada no meio do mapa.
	var camera := CameraController.new()
	add_child(camera)
	camera.focus_on(view.to_global(view.map_to_local(world.size / 2)))
	view.set_camera(camera)
	
	structures = StructureMap.new(world)

	var fog := FogLayer.new()
	view.add_child(fog)  # filho do WorldView: usa o espaço local dele
	fog.setup(view, world, camera)

	var controller := StructureController.new()
	add_child(controller)
	controller.setup(view, structures)
	
	EventBus.ammo_changed.connect(func(t: ProbeType, total: int) -> void:
		print("munição ", t.display_name, ": ", total))
	
	items = ItemManager.new()
	add_child(items)
	items.setup(view)

	collection = CollectionSystem.new()
	add_child(collection)
	collection.setup(items)

	var artillery_probe := load("res://data/probes/artillery_probe.tres") as ProbeType
	var beacon_probe := load("res://data/probes/beacon_probe.tres") as ProbeType
	var ping_probe := load("res://data/probes/ping_probe.tres") as ProbeType
	var beacon_type := load("res://data/structures/beacon.tres") as BeaconType
	AmmoPool.reset()
	AmmoPool.add(artillery_probe, starting_artillery)
	AmmoPool.add(beacon_probe, starting_beacons)
	AmmoPool.add(ping_probe, starting_pings)
	
	prober = Prober.new()
	prober.cooldown = 0.0  # só para teste; o valor real é 30.0
	add_child(prober)
	prober.setup(ProbeContext.new(world, structures, collection, view, fog), beacon_type)
	collection.add_beacon(prober.beacon)
	fog.set_vision(prober.beacon.center_cell, prober.vision_radius)

	EventBus.item_spawned.connect(func(cell, t): print("item: ", t.display_name, " em ", cell))
	GameClock.day_duration = 30.0
	EventBus.energy_changed.connect(func(e): print("energia: ", e))
	
	EventBus.game_over.connect(func() -> void:
		print("GAME OVER")
		GameClock.set_paused(true)
	)
	
	EnergySystem.reset()
	
	EventBus.resources_changed.connect(func(id, total): print("recurso ", id, ": ", total))
	
	var marking := MarkingController.new()
	add_child(marking)
	marking.setup(view, world, items, collection)
