class_name FogLayer
extends Node2D
## Fog of war visual. Um retângulo que acompanha a câmera, desenhado por cima
## de tudo (z_index alto) com um shader, então estruturas, itens e pockets
## somem na fog sem que eles precisem saber dela.
##
## Estados por célula:
##   - visível: círculo de visão da Prober (set_vision) ou pocket visível
##     (add_visible). É o jogo como está.
##   - vista: dentro de um círculo revelado por reveal() (o futuro PingProbe).
##     Cinza com outline branco nos blocos. É uma foto do momento: não
##     acompanha quebras.
##   - desconhecida: cinza liso.
##
## Os círculos são contínuos, como o pocket do beacon (não alinhados às
## células). O shader desenha cada círculo de forma analítica; aqui ficam
## só os dados:
##   - as listas de círculos (centro e raio em pixels), e a cada mudança de
##     câmera só os que aparecem na tela vão para o shader;
##   - uma textura R8 de 1 pixel por célula: "era bloco quando foi revelada".
##
## Deve ser filho do WorldView (usa o espaço local dele).

## Máximo de círculos de cada lista na tela ao mesmo tempo (igual ao do shader).
const MAX_CIRCLES := 64

## Raio dos pockets de debug (teclas Z e X), em células.
@export var debug_pocket_radius: int = 5
@export var fog_color := Color(0.25, 0.25, 0.28)
@export var outline_color := Color.WHITE
## Espessura do outline, em pixels de tela.
@export var outline_width: float = 1.5

var _view: WorldView
var _world: WorldData
var _camera: Camera2D

var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial

## Círculos: x, y = centro e z = raio, em pixels locais do WorldView.
## Visão da Prober (z = 0: sem visão), pockets visíveis extras e revelados.
var _prober_vision := Vector3.ZERO
var _visibles: Array[Vector3] = []
var _reveals: Array[Vector3] = []

## Área (espaço local do WorldView) coberta pelo retângulo da fog.
var _rect := Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # a câmera anda com o jogo pausado
	z_index = 100


func setup(view: WorldView, world: WorldData, camera: Camera2D) -> void:
	_view = view
	_world = world
	_camera = camera

	_image = Image.create(world.size.x, world.size.y, false, Image.FORMAT_R8)
	_texture = ImageTexture.create_from_image(_image)

	_material = ShaderMaterial.new()
	_material.shader = preload("res://world/fog/fog.gdshader")
	_material.set_shader_parameter("mask", _texture)
	_material.set_shader_parameter("world_cells", Vector2(world.size))
	_material.set_shader_parameter("tile_size", Vector2(view.tile_set.tile_size))
	_material.set_shader_parameter("fog_color", fog_color)
	_material.set_shader_parameter("outline_color", outline_color)
	_material.set_shader_parameter("outline_width", outline_width)
	material = _material
	_send_circles()


## Define o círculo de visão da Prober (centro e raio em células). Chamar de
## novo quando a intel aumentar o raio.
func set_vision(center_cell: Vector2i, radius: int) -> void:
	_prober_vision = _circle(center_cell, radius)
	_send_circles()


## Cria um pocket visível (o jogo aparece como está) e permanente.
func add_visible(center_cell: Vector2i, radius: int) -> void:
	_visibles.append(_circle(center_cell, radius))
	_send_circles()


## Revela um círculo: ele vira "vista" e guarda quais células eram bloco
## agora. Revelar de novo atualiza essa foto nas células do novo círculo.
func reveal(center_cell: Vector2i, radius: int) -> void:
	_reveals.append(_circle(center_cell, radius))
	# Máscara: toda célula que o círculo toca (mesmo que pela metade).
	for dy in range(-radius - 1, radius + 2):
		for dx in range(-radius - 1, radius + 2):
			var gap := Vector2(maxf(absf(dx) - 0.5, 0.0), maxf(absf(dy) - 0.5, 0.0))
			if gap.length() > radius:
				continue
			var cell := _world.wrap_cell(center_cell + Vector2i(dx, dy))
			var is_block := _world.get_block(cell) != null
			_image.set_pixel(cell.x, cell.y, Color(1.0 if is_block else 0.0, 0.0, 0.0))
	_texture.update(_image)
	_send_circles()


## Círculo em pixels locais: centro no meio da célula, raio `raio * tile`
## (a mesma geometria do pocket do beacon).
func _circle(center_cell: Vector2i, radius: int) -> Vector3:
	var tile := Vector2(_view.tile_set.tile_size)
	var center := (Vector2(center_cell) + Vector2(0.5, 0.5)) * tile
	return Vector3(center.x, center.y, radius * tile.x)


## Manda ao shader só os círculos que podem aparecer na tela agora.
func _send_circles() -> void:
	var visibles := PackedVector4Array()
	if _prober_vision.z > 0.0:
		visibles.append(Vector4(_prober_vision.x, _prober_vision.y, _prober_vision.z, 0.0))
	_cull_into(visibles, _visibles)
	_set_list("visibles", "visible_count", visibles)

	var reveals := PackedVector4Array()
	_cull_into(reveals, _reveals)
	_set_list("reveals", "reveal_count", reveals)


## Acrescenta a `list` os círculos que tocam a tela (distância com wrap),
## até MAX_CIRCLES no total.
func _cull_into(list: PackedVector4Array, circles: Array[Vector3]) -> void:
	var world_px := _view.world_pixel_size()
	var center := _rect.get_center()
	var reach := _rect.size.length() / 2.0
	for circle in circles:
		if list.size() >= MAX_CIRCLES:
			return
		var d := Vector2(circle.x, circle.y) - center
		d -= world_px * (d / world_px + Vector2(0.5, 0.5)).floor()
		if d.length() <= reach + circle.z:
			list.append(Vector4(circle.x, circle.y, circle.z, 0.0))


func _set_list(array_name: String, count_name: String, list: PackedVector4Array) -> void:
	var count := list.size()
	list.resize(MAX_CIRCLES)
	_material.set_shader_parameter(array_name, list)
	_material.set_shader_parameter(count_name, count)


func _process(_delta: float) -> void:
	if _camera == null:
		return
	# Cobre exatamente o que a câmera enxerga, com uma célula de folga.
	var half := get_viewport_rect().size / _camera.zoom / 2.0
	var center := _view.to_local(_camera.get_screen_center_position())
	var rect := Rect2(center - half, half * 2.0).grow(float(_view.tile_set.tile_size.x))
	if rect != _rect:
		_rect = rect
		_send_circles()
		queue_redraw()


func _draw() -> void:
	draw_rect(_rect, Color.WHITE)  # a cor real vem do shader


# DEBUG temporário (até existirem o PingProbe e a intel): Z cria um pocket
# visível e X um pocket de visão parcial (vista), ao redor do mouse.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_Z:
		add_visible(_view.mouse_cell(), debug_pocket_radius)
	elif event.keycode == KEY_X:
		reveal(_view.mouse_cell(), debug_pocket_radius)
