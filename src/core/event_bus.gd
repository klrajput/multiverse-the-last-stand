class_name EventBus
extends RefCounted
## Signal hub so systems (combat, feel, HUD, audio) do not need direct references.

signal damage_dealt(target: Node, amount: float, info: Dictionary)
signal combatant_died(actor: Node)
signal combatant_respawned(actor: Node)
signal ability_used(hero: Node, slot: String)
signal hero_action(hero: Node, action: String)
signal enemy_spawned(enemy: Node)
signal game_finished(victory: bool)
signal game_restarted()
signal draft_opened()
signal draft_closed()
signal fusion_unlocked(fusion_id: String)
signal boss_spawned(boss: Node)
signal boss_phase_changed(phase: int)
signal boss_defeated()

static var instance: EventBus = EventBus.new()
