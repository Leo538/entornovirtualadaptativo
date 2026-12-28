class_name IndicadorAcceso
extends CanvasLayer

var _ruta: RutaDiagnostico
var _cerca := false
var junto_a_bitacora := false


func _ready() -> void:
	$Duracion.timeout.connect(mostrar_acceso.bind(true))


func seguir_ruta(ruta: RutaDiagnostico) -> void:
	_ruta = ruta
	ruta.actualizada.connect(_actualizar_guia)
	_actualizar_guia()


func _actualizar_guia() -> void:
	if not _cerca:
		mostrar_acceso(false)


func mostrar_acceso(cerca: bool) -> void:
	_cerca = cerca
	$Duracion.stop()
	%Aviso.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	%Texto.autowrap_mode = TextServer.AUTOWRAP_OFF
	%Texto.theme_type_variation = &"TextoHud"
	%Texto.text = "E · Entrar" if cerca else ""
	if junto_a_bitacora:
		%Texto.text = "E · Consultar bitácora"
	elif not cerca and _ruta != null:
		%Texto.text = _ruta.guia_vestibulo()
		%Texto.theme_type_variation = &"CampoTitulo"
	$Centro.offset_top = -14.0
	$Centro.offset_bottom = -14.0
	%Aviso.visible = not %Texto.text.is_empty()


func mostrar_mensaje(mensaje: String) -> void:
	%Aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	%Texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Texto.theme_type_variation = &"CampoTitulo"
	%Texto.text = mensaje
	$Centro.offset_bottom = -68.0
	$Duracion.start()
