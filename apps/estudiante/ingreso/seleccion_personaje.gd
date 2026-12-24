class_name SeleccionPersonaje
extends Control

signal personaje_elegido(personaje: String)

@onready var grupo: ButtonGroup = %Hombre.button_group


func _ready() -> void:
	grupo.pressed.connect(_actualizar_vista)
	%Continuar.pressed.connect(_continuar)


func _actualizar_vista(elegido: BaseButton) -> void:
	%Error.text = ""
	for boton in grupo.get_buttons():
		boton.get_node("Elegido").visible = boton == elegido


func _continuar() -> void:
	var elegido := grupo.get_pressed_button()
	if elegido == null:
		%Error.text = "Selecciona un personaje para continuar."
		return
	personaje_elegido.emit(elegido.name)
