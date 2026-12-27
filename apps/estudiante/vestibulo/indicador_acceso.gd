class_name IndicadorAcceso
extends CanvasLayer


func _ready() -> void:
	$Duracion.timeout.connect(mostrar_acceso.bind(true))


func mostrar_acceso(cerca: bool) -> void:
	$Duracion.stop()
	%Aviso.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	%Texto.autowrap_mode = TextServer.AUTOWRAP_OFF
	%Texto.theme_type_variation = &"TextoHud"
	%Texto.text = "E · Entrar"
	$Centro.offset_top = -14.0
	$Centro.offset_bottom = -14.0
	%Aviso.visible = cerca


func mostrar_mensaje(mensaje: String) -> void:
	%Aviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	%Texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	%Texto.theme_type_variation = &"CampoTitulo"
	%Texto.text = mensaje
	$Centro.offset_bottom = -68.0
	$Duracion.start()
