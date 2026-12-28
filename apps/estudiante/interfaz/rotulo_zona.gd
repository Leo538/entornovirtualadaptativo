extends Area2D

@export var texto: String:
	set(valor):
		texto = valor
		if is_node_ready():
			$Centro/Placa/Nombre.text = valor


func _ready() -> void:
	$Centro/Placa/Nombre.text = texto
	# Dejar a la vista tanto el objeto como el avatar cuando se superponen a la placa.
	body_entered.connect(func(_jugador: Node2D) -> void: $Centro.hide())
	body_exited.connect(func(_jugador: Node2D) -> void: $Centro.show())
