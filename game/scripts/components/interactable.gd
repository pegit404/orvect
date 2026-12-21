class_name Interactable
extends Node
# 掛載於 Node，節點名稱必須是 Interactable，父節點必須是 RigidBody3D。

@export var display_name: String = "物件"
@export var can_pick_up: bool = false
@export var can_grab: bool = false
