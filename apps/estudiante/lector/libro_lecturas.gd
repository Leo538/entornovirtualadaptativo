class_name LibroLecturas
extends Control
## El atril proporciona la lectura. La sala conserva la navegación y el control del jugador.

signal cierre_solicitado
signal actividades_solicitadas
signal fin_lectura_solicitado

const Marcas = preload("marcas_lectura.gd")
const Hoja = preload("hoja_lectura.gd")
const Estuche = preload("estuche_lectura.gd")
const Pliegue = preload("pliegue_hoja.gd")
const ANCHO_ESTUCHE_LATERAL := 690.0
const TAMANO_MESA := Vector2(754, 640)

@export var ruta_marcas := "user://marcas_lectura.cfg"
@export var animar_paginas := true

@onready var titulo: Label = %Titulo
@onready var tipologia: Label = %Tipologia
@onready var texto: Hoja = %Texto
@onready var contador: Label = %Contador
@onready var anterior: Button = %Anterior
@onready var siguiente: Button = %Siguiente
@onready var cerrar: Button = %Cerrar
@onready var estuche: Estuche = %Estuche
@onready var cubierta: PanelContainer = %Cubierta
@onready var pliegue: Pliegue = %Pliegue

var _marcas := Marcas.new()
var _herramienta := Marcas.Herramienta.NINGUNA
var _paginas := PackedStringArray()
var _indice := 0
var _sesion_lectura := ""
var _apertura: Tween
var _espera: Tween


func _ready() -> void:
	anterior.pressed.connect(_pasar.bind(-1))
	siguiente.pressed.connect(_pasar.bind(1))
	cerrar.pressed.connect(cierre_solicitado.emit)
	%Actividades.pressed.connect(actividades_solicitadas.emit)
	%TerminarLectura.pressed.connect(fin_lectura_solicitado.emit)
	%Abrir.pressed.connect(_abrir_cubierta)
	estuche.herramienta_elegida.connect(_elegir)
	texto.seleccion_confirmada.connect(_aplicar_marca)
	resized.connect(_ajustar)
	visibility_changed.connect(_al_cambiar_visibilidad)
	_ajustar()


func indicar_sala(nombre: String) -> void:
	$Centro/Mesa/Cabecera/Sala.text = nombre


func abrir(lectura: LecturaCatalogo, sesion_lectura: String = "") -> void:
	_detener_animaciones()
	_sesion_lectura = sesion_lectura
	%Actividades.hide()
	%TerminarLectura.visible = not sesion_lectura.is_empty()
	%TerminarLectura.text = "Terminé de leer"
	%ErrorLectura.hide()
	titulo.text = lectura.titulo
	%TituloCubierta.text = lectura.titulo
	tipologia.text = lectura.tipologia.to_upper()
	_paginas = lectura.paginas
	_indice = 0
	_herramienta = Marcas.Herramienta.NINGUNA
	estuche.indicar(_herramienta)
	if _marcas.cargar(ruta_marcas, lectura.titulo) != OK:
		estuche.avisar_error()
	if not _sesion_lectura.is_empty():
		_indice = clampi(_marcas.ultima_pagina(_sesion_lectura), 0, _paginas.size() - 1)
	_mostrar_pagina()
	_mostrar_cubierta()


func consultar(lectura: LecturaCatalogo, fuente: String) -> void:
	abrir(lectura)
	_espera.kill()
	_indice = lectura.inicio_b if fuente == "B" else 0
	_mostrar_pagina()
	%Margenes.show()
	estuche.show()
	_terminar_apertura()
	%Actividades.text = "Volver a la tarea"
	%Actividades.show()


func confirmar_lectura(enviando: bool) -> void:
	%TerminarLectura.disabled = enviando
	%TerminarLectura.text = "Guardando…" if enviando else "Reintentar"
	%ErrorLectura.visible = not enviando


func habilitar_actividades(completada: bool) -> void:
	%Actividades.text = "Resultados" if completada else "Actividades"
	%Actividades.show()


func _ajustar() -> void:
	var compacto := size.x < ANCHO_ESTUCHE_LATERAL
	$Centro/Mesa/Cabecera/Sala.visible = size.x >= 500.0
	%Puesto.vertical = compacto
	%Puesto.add_theme_constant_override("separation", 10 if compacto else 23)
	%Soporte.custom_minimum_size = Vector2(0, 66) if compacto else Vector2(212, 0)
	%Mesa.custom_minimum_size = size.min(TAMANO_MESA)
	estuche.ajustar(compacto)


func _mostrar_cubierta() -> void:
	%Actividades.disabled = true
	%TerminarLectura.disabled = true
	%Margenes.hide()
	estuche.hide()
	cubierta.scale = Vector2.ONE
	cubierta.show()
	%Abrir.disabled = false
	%Abrir.grab_focus()
	_espera = create_tween()
	_espera.tween_interval(1.25)
	_espera.tween_callback(_abrir_cubierta)


func _abrir_cubierta() -> void:
	if not cubierta.visible or %Abrir.disabled:
		return
	_espera.kill()
	%Abrir.disabled = true
	%Margenes.show()
	estuche.show()
	if not animar_paginas:
		_terminar_apertura()
		return
	estuche.modulate.a = 0.0
	_apertura = create_tween()
	_apertura.tween_property(cubierta, "scale:x", 0.015, 0.48).set_trans(Tween.TRANS_CUBIC)
	_apertura.parallel().tween_property(estuche, "modulate:a", 1.0, 0.30).set_delay(0.17)
	_apertura.finished.connect(_terminar_apertura)


func _terminar_apertura() -> void:
	%Actividades.disabled = false
	%TerminarLectura.disabled = false
	cubierta.hide()
	estuche.modulate.a = 1.0
	if siguiente.disabled:
		cerrar.grab_focus()
	else:
		siguiente.grab_focus()


func _al_cambiar_visibilidad() -> void:
	if not is_visible_in_tree():
		_detener_animaciones()


func _detener_animaciones() -> void:
	if _espera != null:
		_espera.kill()
	if _apertura != null:
		_apertura.kill()
	pliegue.detener()


func _pasar(direccion: int) -> void:
	var destino := _indice + direccion
	if destino < 0 or destino >= _paginas.size():
		return
	_indice = destino
	if not _sesion_lectura.is_empty() and _marcas.guardar_pagina(_sesion_lectura, _indice) != OK:
		estuche.avisar_error()
	_mostrar_pagina()
	if animar_paginas and not cubierta.visible:
		pliegue.pasar(direccion)
	if siguiente.disabled:
		anterior.grab_focus()
	elif anterior.disabled:
		siguiente.grab_focus()


func _mostrar_pagina() -> void:
	var contenido := _paginas[_indice]
	texto.mostrar(contenido, _marcas.leer(_indice, contenido))
	contador.text = "%d / %d" % [_indice + 1, _paginas.size()]
	anterior.disabled = _indice == 0
	siguiente.disabled = _indice == _paginas.size() - 1


func _elegir(modo: Marcas.Herramienta) -> void:
	if modo == _herramienta and not texto.has_selection():
		_herramienta = Marcas.Herramienta.NINGUNA
	else:
		_herramienta = modo
	estuche.indicar(_herramienta)
	_aplicar_marca()


func _aplicar_marca() -> void:
	if _herramienta == Marcas.Herramienta.NINGUNA or not texto.has_selection():
		return
	var seleccion := texto.seleccion()
	if _marcas.actualizar(_indice, texto.text, seleccion, _herramienta) != OK:
		estuche.avisar_error()
	texto.actualizar_marcas(_marcas.leer(_indice, texto.text))


# El TextEdit también recibe Av Pág y Re Pág cuando se selecciona un fragmento.
func _input(evento: InputEvent) -> void:
	if not is_visible_in_tree() or cubierta.visible or not evento is InputEventKey:
		return
	if not evento.pressed or evento.get_modifiers_mask() != 0:
		return
	if evento.keycode in [KEY_UP, KEY_DOWN] and texto.get_v_scroll_bar().visible:
		texto.scroll_vertical += 1 if evento.keycode == KEY_DOWN else -1
		get_viewport().set_input_as_handled()
		return
	if evento.echo:
		return
	match evento.keycode:
		KEY_PAGEUP: _pasar(-1)
		KEY_PAGEDOWN: _pasar(1)
		KEY_1: _elegir(Marcas.Herramienta.SUBRAYAR)
		KEY_2: _elegir(Marcas.Herramienta.RESALTAR)
		KEY_3: _elegir(Marcas.Herramienta.BORRAR)
		_: return
	get_viewport().set_input_as_handled()
