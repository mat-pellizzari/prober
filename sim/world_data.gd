class_name WorldData
extends RefCounted
## Dados do mundo: qual bloco está em cada célula e quanto dano acumulou.
## Sem nós visuais. O mundo dá a volta em si mesmo (wrap-around).

## id 0 = célula vazia (bloco quebrado). Os tipos registrados começam em 1.
const EMPTY := 0

## Quantidade de estágios visuais de dano (1 = pouco, DAMAGE_STAGES = quase quebrando).
const DAMAGE_STAGES := 3

var size: Vector2i

var _cells: PackedInt32Array
## Dano acumulado só das células atingidas e ainda não quebradas.
var _damage: Dictionary[Vector2i, int] = {}
## Posição no array = id do bloco. Índice 0 é o "vazio" (null).
var _types: Array[BlockType] = []
var _ids: Dictionary[BlockType, int] = {}


func _init(p_size: Vector2i, p_block_types: Array[BlockType]) -> void:
	size = p_size
	_cells.resize(size.x * size.y)  # começa tudo zerado = vazio
	_types.append(null)
	for block_type in p_block_types:
		_ids[block_type] = _types.size()
		_types.append(block_type)


## Leva qualquer coordenada para dentro do mundo (wrap-around).
func wrap_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, size.x), posmod(cell.y, size.y))

## Menor deslocamento de `from` até `to`, considerando que o mundo dá a volta.
## Ex.: num mundo de largura 16, de x=15 para x=1 o deslocamento é +2, não -14.
## Serve para medir distâncias e ordenar coisas "mais perto" com wrap.
func wrapped_offset(from: Vector2i, to: Vector2i) -> Vector2i:
	var d := to - from
	var half := size / 2
	return Vector2i(
		posmod(d.x + half.x, size.x) - half.x,
		posmod(d.y + half.y, size.y) - half.y)

## Bloco na célula, ou null se estiver vazia.
func get_block(cell: Vector2i) -> BlockType:
	return _types[_cells[_index(cell)]]


func is_empty(cell: Vector2i) -> bool:
	return _cells[_index(cell)] == EMPTY


func get_damage(cell: Vector2i) -> int:
	return _damage.get(wrap_cell(cell), 0)

## Estágio de dano da célula: 0 = sem dano, 1..DAMAGE_STAGES = danificado.
func get_damage_stage(cell: Vector2i) -> int:
	var block_type := get_block(cell)
	var total := get_damage(cell)
	if block_type == null or total <= 0:
		return 0
	return _stage_for(total, block_type.resistance)


## Células com dano acumulado (ainda não quebradas). Usado pela view para
## redesenhar o overlay quando um chunk é reaproveitado.
func damaged_cells() -> Array:
	return _damage.keys()


func _stage_for(total: int, resistance: int) -> int:
	return clampi(ceili(float(total * DAMAGE_STAGES) / resistance), 1, DAMAGE_STAGES)

## Coloca um bloco na célula. null esvazia a célula.
func set_block(cell: Vector2i, block_type: BlockType) -> void:
	var id := EMPTY
	if block_type != null:
		if not _ids.has(block_type):
			push_error("BlockType não registrado: %s" % block_type.id)
			return
		id = _ids[block_type]
	cell = wrap_cell(cell)
	_cells[_index(cell)] = id
	_damage.erase(cell)


## Preenche o mundo inteiro com um tipo de bloco (null esvazia tudo).
## Grava o array de uma vez, em vez de chamar set_block célula por célula
## (1M de chamadas levavam ~5,8 s). Também zera o dano acumulado, como o
## set_block fazia em cada célula.
func fill(block_type: BlockType) -> void:
	var id := EMPTY
	if block_type != null:
		if not _ids.has(block_type):
			push_error("BlockType não registrado: %s" % block_type.id)
			return
		id = _ids[block_type]
	_cells.fill(id)
	_damage.clear()

## Aplica dano à célula. Retorna true se o bloco quebrou.
## Se o bloco sobreviveu, avisa o novo estágio de dano pelo EventBus.
func apply_damage(cell: Vector2i, amount: int) -> bool:
	cell = wrap_cell(cell)
	var block_type := get_block(cell)
	if block_type == null:
		return false
	var total: int = _damage.get(cell, 0) + amount
	if total < block_type.resistance:
		_damage[cell] = total
		EventBus.block_damaged.emit(cell, _stage_for(total, block_type.resistance))
		return false
	set_block(cell, null)
	EventBus.block_broken.emit(cell, block_type, true)
	return true
	
## Remove o bloco sem gerar item (uma estrutura toma o lugar dele),
## qualquer que seja a resistência. Não faz nada se a célula já está vazia.
func remove_block(cell: Vector2i) -> void:
	cell = wrap_cell(cell)
	var block_type := get_block(cell)
	if block_type == null:
		return
	set_block(cell, null)
	EventBus.block_broken.emit(cell, block_type, false)

func _index(cell: Vector2i) -> int:
	cell = wrap_cell(cell)
	return cell.y * size.x + cell.x
