class_name EventBus
extends RefCounted
## Signal hub so systems (combat, feel, HUD, audio) do not need direct references.

signal damage_dealt(target: Node, amount: float, info: Dictionary)
signal combatant_died(actor: Node)
signal combatant_respawned(actor: Node)
signal ability_used(hero: Node, slot: String)
signal hero_action(hero: Node, action: String)

static var instance: EventBus = EventBus.new()
