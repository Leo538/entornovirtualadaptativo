extends PanelContainer
## Presenta los útiles y comunica la elección sin editar el texto.

const Marcas = preload("marcas_lectura.gd")
const Util = preload("ilustracion_util.gd")

signal herramienta_elegida(modo: Marcas.Herramienta)

@onready var bandeja: BoxContainer = $Interior/Bandeja
@onready var aviso: Label = $Interior/Aviso

var _botones: Dictionary[Marcas.Herramienta, Button] = {}
var _compacto := false


func _ready() -> void:
	_agregar("Subrayar", Color("#54a998"), Marcas.Herramienta.SUBRAYAR, Util.Modelo.LAPIZ)
	_agregar("Resaltar", Color("#ce9d44"), Marcas.Herramienta.RESALTAR, Util.Modelo.MARCADOR)
	_agregar("Borrar", Color("#698c9d"), Marcas.Herramienta.BORRAR, Util.Modelo.GOMA)


func _agregar(nombre: String, tono: Color, modo: Marcas.Herramienta, modelo: Util.Modelo) -> void:
	var boton := Button.new()
	boton.name = nombre
	boton.text = nombre
	boton.theme_type_variation = &"BotonLibro"
	boton.toggle_mode = true
	boton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.tooltip_text = "%s · %d" % [nombre, modo]
	bandeja.add_child(boton)
	for estado in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var estilo := boton.get_theme_stylebox(estado).duplicate() as StyleBoxFlat
		var activo: bool = estado == &"pressed" or estado == &"hover_pressed"
		estilo.bg_color = Color("#28534e") if activo else Color("#12363b")
		estilo.border_color = tono if activo or estado == &"hover" else tono.darkened(0.25)
		estilo.border_width_left = 3
		estilo.border_width_bottom = 3
		boton.add_theme_stylebox_override(estado, estilo)
	var icono := Util.new()
	icono.name = "Icono"
	icono.modelo = modelo
	icono.tono = tono
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.position = Vector2(7, 20)
	icono.size = Vector2(70, 40)
	icono.scale = Vector2(0.90, 0.90)
	boton.add_child(icono)
	boton.pressed.connect(herramienta_elegida.emit.bind(modo))
	_botones[modo] = boton


func ajustar(compacto: bool) -> void:
	_compacto = compacto
	bandeja.vertical = not compacto
	$Interior/Titulo.visible = not compacto
	aviso.visible = not compacto
	for boton: Button in _botones.values():
		boton.custom_minimum_size.y = 40 if compacto else 77
		boton.add_theme_font_size_override("font_size", 15 if compacto else 18)
		boton.alignment = HORIZONTAL_ALIGNMENT_CENTER if compacto else HORIZONTAL_ALIGNMENT_LEFT
		boton.get_node("Icono").visible = not compacto
		for estado in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			var estilo := boton.get_theme_stylebox(estado) as StyleBoxFlat
			estilo.content_margin_left = 8 if compacto else 78
			estilo.content_margin_right = 8


func indicar(modo: Marcas.Herramienta) -> void:
	for herramienta in _botones:
		_botones[herramienta].set_pressed_no_signal(herramienta == modo)
	aviso.visible = not _compacto
	if modo == Marcas.Herramienta.NINGUNA:
		aviso.text = "Selecciona un fragmento o activa una herramienta."
	else:
		aviso.text = "%s · arrastra sobre el texto" % _botones[modo].text


func avisar_error() -> void:
	aviso.text = "No se pudieron guardar las marcas en este dispositivo."
	aviso.show()
