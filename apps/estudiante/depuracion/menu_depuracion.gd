class_name MenuDepuracion
extends CanvasLayer

signal acceso_cambiado(habilitado: bool)
signal destino_solicitado(destino: StringName)

var todas_habilitadas: bool:
	get:
		return %Todas.button_pressed

@onready var panel: PanelContainer = %Panel


func _ready() -> void:
	get_viewport().size_changed.connect(_ubicar_menu)
	_ubicar_menu()
	%Alternar.toggled.connect(_mostrar_menu)
	%Fondo.gui_input.connect(_cerrar_desde_fondo)
	%Todas.toggled.connect(_cambiar_acceso)
	%Vestibulo.pressed.connect(_ir_a.bind(&"vestibulo"))
	%Lecturas.pressed.connect(_ir_a.bind(&"lecturas"))
	%Taller.pressed.connect(_ir_a.bind(&"taller"))
	%CasosIntegrados.pressed.connect(_ir_a.bind(&"casos_integrados"))


func _ubicar_menu() -> void:
	# En vertical dejamos libre la franja inferior para las acciones del jugador.
	var arriba := get_viewport().get_visible_rect().size.x < 680.0
	$Columna.alignment = BoxContainer.ALIGNMENT_BEGIN if arriba else BoxContainer.ALIGNMENT_END
	$Columna.move_child(%Alternar, 0 if arriba else 1)
	_actualizar_boton()


func _mostrar_menu(abierto: bool) -> void:
	%Fondo.visible = abierto
	panel.visible = abierto
	get_tree().paused = abierto
	if abierto:
		%Todas.grab_focus()
	else:
		%Alternar.release_focus()


func _cambiar_acceso(activo: bool) -> void:
	_actualizar_boton()
	acceso_cambiado.emit(activo)


func _actualizar_boton() -> void:
	var compacto: bool = $Columna.alignment == BoxContainer.ALIGNMENT_BEGIN
	%Alternar.text = "Depuración · Todas" if todas_habilitadas and not compacto else "Depuración"
	%Alternar.tooltip_text = "Todas las salas habilitadas" if todas_habilitadas else ""


func _ir_a(destino: StringName) -> void:
	%Alternar.button_pressed = false
	destino_solicitado.emit(destino)


func _cerrar_desde_fondo(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.pressed:
		%Fondo.accept_event()
		%Alternar.button_pressed = false


func _input(evento: InputEvent) -> void:
	if panel.visible and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		%Alternar.button_pressed = false


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_ubicar_menu)
	if is_instance_valid(panel) and panel.visible:
		get_tree().paused = false
