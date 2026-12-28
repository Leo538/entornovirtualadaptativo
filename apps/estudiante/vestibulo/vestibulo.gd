class_name Vestibulo
extends Node2D

signal entrada_solicitada(destino: StringName, puerta: StringName)

var _cliente: ClienteLecturas
var _ruta: RutaDiagnostico
@onready var bitacora: Bitacora = $Bitacora

var personaje: String
var origen: StringName
var puerta_cercana: Puerta:
	get:
		return accesos.cercana

@onready var jugador: Jugador = $Jugador
@onready var accesos: AccesosGalerias = $Accesos
@onready var indicador: IndicadorAcceso = $IndicadorAcceso
@onready var camara: Camera2D = $Jugador/Camara


func configurar(avatar: String, desde: StringName) -> void:
	personaje = avatar
	origen = desde


func _ready() -> void:
	jugador.elegir_avatar(personaje)
	var inicio := accesos.buscar_retorno(origen)
	if inicio == null:
		inicio = $MapaVestibulo/Entrada
	jugador.global_position = inicio.global_position
	accesos.proximidad_cambiada.connect(indicador.mostrar_acceso)
	get_viewport().size_changed.connect(_ajustar_camara)
	_ajustar_camara()


func seguir_ruta(ruta: RutaDiagnostico, cliente: ClienteLecturas) -> void:
	_ruta = ruta
	_cliente = cliente
	indicador.seguir_ruta(ruta)
	ruta.actualizada.connect(_orientar)
	$PuntoBitacora.proximidad_cambiada.connect(_acercarse)
	bitacora.cerrada.connect(_cerrar_bitacora)
	bitacora.iniciar.connect(_iniciar)


func _orientar() -> void:
	accesos.orientar(_ruta.destino)
	if bitacora.visible:
		bitacora.presentar(_ruta)


func _acercarse(cerca: bool) -> void:
	indicador.junto_a_bitacora = cerca
	indicador.mostrar_acceso(false)


func _cerrar_bitacora() -> void:
	bitacora.hide()
	jugador.set_physics_process(true)


func _iniciar() -> void:
	var destino := _ruta.destino
	_cerrar_bitacora()
	if not destino.is_empty():
		entrada_solicitada.emit(destino, &"Bitacora")


func _ajustar_camara() -> void:
	var suelo: Sprite2D = $MapaVestibulo/Suelo
	var limites := suelo.global_transform * suelo.get_rect()
	camara.limit_left = roundi(limites.position.x)
	camara.limit_top = roundi(limites.position.y)
	camara.limit_right = roundi(limites.end.x)
	camara.limit_bottom = roundi(limites.end.y)
	var minimo := get_viewport_rect().size / limites.size
	camara.zoom = Vector2.ONE * maxf(0.75, maxf(minimo.x, minimo.y))
	camara.reset_smoothing()


func habilitar_paso_temporal(habilitado: bool) -> void:
	accesos.habilitar_paso_temporal(habilitado)
	indicador.mostrar_acceso(puerta_cercana != null)


func _unhandled_input(evento: InputEvent) -> void:
	if bitacora.visible:
		if evento.is_action_pressed("ui_cancel") or evento.is_action_pressed("interactuar"):
			get_viewport().set_input_as_handled()
			_cerrar_bitacora()
		return
	if indicador.junto_a_bitacora and evento.is_action_pressed("interactuar"):
		get_viewport().set_input_as_handled()
		jugador.set_physics_process(false)
		bitacora.presentar(_ruta)
		if _ruta.fase == RutaDiagnostico.Fase.SIN_CONEXION or _ruta.asignacion.get("estado") == "Error":
			_ruta.consultar(_cliente)
		return
	if puerta_cercana == null or not evento.is_action_pressed("interactuar"):
		return
	get_viewport().set_input_as_handled()
	if puerta_cercana.disponible:
		entrada_solicitada.emit(puerta_cercana.destino, puerta_cercana.name)
	else:
		indicador.mostrar_mensaje(puerta_cercana.mensaje)
