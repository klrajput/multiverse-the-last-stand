class_name InputCommand
extends RefCounted
## One frame of player intent. Every input source (keyboard/mouse, touch, bots, network)
## produces this, so gameplay code never reads Input directly.

var move: Vector2 = Vector2.ZERO
var look: Vector2 = Vector2.ZERO
var attack: bool = false
var ability_1: bool = false
var ability_2: bool = false
var ultimate: bool = false
var jump: bool = false
var dodge: bool = false
var pause: bool = false
var collection: bool = false
var choice: int = 0
var confirm: bool = false


func clear_actions() -> void:
	attack = false
	ability_1 = false
	ability_2 = false
	ultimate = false
	jump = false
	dodge = false
	pause = false
	collection = false
	choice = 0
	confirm = false
