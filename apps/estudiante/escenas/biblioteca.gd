extends Node2D

@onready var camara: Camera2D = $Camara
@onready var suelo: Sprite2D = $MapaBiblioteca/Suelo


func _ready() -> void:
	get_viewport().size_changed.connect(_encuadrar_sala)
	_encuadrar_sala()


func _encuadrar_sala() -> void:
	var sala := suelo.get_rect()
	var escala := get_viewport_rect().size / sala.size
	camara.global_position = suelo.to_global(sala.get_center())
	camara.zoom = Vector2.ONE * minf(escala.x, escala.y)
