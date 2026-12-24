class_name Encuesta
extends Control

signal respondida(tema: String, tipo: String, apoyo: String)

@onready var tema := _crear_opciones(%Tema, CatalogoCasos.TEMAS)
@onready var tipo := _crear_opciones(%Tipo, CatalogoCasos.TIPOS)
@onready var apoyo := _crear_opciones(%Apoyo, CatalogoCasos.APOYOS)


func _ready() -> void:
	%Continuar.pressed.connect(_continuar)


func _crear_opciones(fila: HBoxContainer, opciones: Array) -> ButtonGroup:
	var grupo := ButtonGroup.new()
	for opcion: String in opciones:
		var boton := Button.new()
		boton.text = opcion
		boton.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		boton.theme_type_variation = &"Alternativa"
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.toggle_mode = true
		boton.button_group = grupo
		boton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		fila.add_child(boton)
	grupo.pressed.connect(func(_boton: BaseButton) -> void: %Error.text = "")
	return grupo


func _continuar() -> void:
	for grupo: ButtonGroup in [tema, tipo, apoyo]:
		if grupo.get_pressed_button() == null:
			%Error.text = "Selecciona una opción en cada pregunta."
			return
	respondida.emit(_respuesta(tema), _respuesta(tipo), _respuesta(apoyo))


func _respuesta(grupo: ButtonGroup) -> String:
	return (grupo.get_pressed_button() as Button).text
