class_name Jugador
extends CharacterBody2D

const HOMBRE := preload("res://recursos/personajes/hombre.png")
const MUJER := preload("res://recursos/personajes/mujer.png")
const PASOS := [0, 1, 0, 2]

@export var velocidad: float = 106.0
@onready var imagen: Sprite2D = $Imagen
var tiempo_paso: float = 0.0


func elegir_avatar(personaje: String) -> void:
	imagen.texture = MUJER if personaje == "Mujer" else HOMBRE


func _physics_process(delta: float) -> void:
	var direccion := Input.get_vector(
		"mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo"
	)
	velocity = direccion * velocidad
	move_and_slide()
	_animar(direccion, delta)


func _animar(direccion: Vector2, delta: float) -> void:
	var fila := imagen.frame_coords.y
	if not direccion.is_zero_approx():
		imagen.flip_h = direccion.x < 0.0
		if direccion.x != 0.0:
			fila = 1
		else:
			fila = 2 if direccion.y < 0.0 else 0
	tiempo_paso = tiempo_paso + delta if get_position_delta().length() > 0.01 else 0.0
	var paso: int = PASOS[int(tiempo_paso * 10.0) % PASOS.size()]
	imagen.frame_coords = Vector2i(paso, fila)
