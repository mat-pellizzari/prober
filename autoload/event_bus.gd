extends Node
## Barramento global de eventos. Só declara sinais, sem lógica.
## Quem produz o evento emite; quem se interessa conecta.

@warning_ignore_start("unused_signal")

# --- Tempo ---
## O jogo foi pausado ou despausado.
signal pause_changed(is_paused: bool)

## Emitido na virada do dia. `day` começa em 0.
signal tick_happened(day: int)

# --- Mundo ---
signal block_damaged(cell: Vector2i, stage: int)
## Um probe quebrou ou removeu um bloco na célula `cell`.
## `drops_item` é false quando uma estrutura tomou o lugar (sem item).
signal block_broken(cell: Vector2i, block_type: BlockType, drops_item: bool)
## Um item passou a existir na célula `cell`.
signal item_spawned(cell: Vector2i, item_type: ItemType)
## Um item estragou no chão (some logo em seguida).
signal item_spoiled(cell: Vector2i)

# --- Energia ---
## Energia em inteiros (escala dobrada: inicial 8, Prober consome 2 por tick).
signal energy_changed(value: int)
## Energia zerada e um tick aconteceu.
signal game_over

# --- Coleta ---
## A bandwidth de coleta mudou. `used` = itens marcados, `total` = soma das
## bandwidths de todos os beacons.
signal bandwidth_changed(used: int, total: int)

# --- Recursos ---
## Um recurso do pool global mudou. `total` é a nova quantidade.
signal resources_changed(resource_id: StringName, total: int)

# --- Estruturas ---
## Uma estrutura vai ser removida. Emitido ANTES do queue_free, para os
## sistemas ainda poderem ler footprint e posição. Quem remove chama
## Structure.remove(); os sistemas escutam este sinal e se limpam sozinhos.
signal structure_removed(structure: Node)

# --- Prober ---
## A quantidade de munição de um tipo mudou. `total` é a nova quantidade.
signal ammo_changed(probe_type: ProbeType, total: int)
## O tipo de munição selecionado mudou.
signal ammo_selected(probe_type: ProbeType)

@warning_ignore_restore("unused_signal")
