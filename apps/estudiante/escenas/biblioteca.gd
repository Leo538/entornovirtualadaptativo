class_name Biblioteca
extends Node2D
## Comportamiento común de las salas de la biblioteca.

signal regreso_solicitado
signal diagnostico_solicitado

@export var mapa: Node2D
@export var modalidad: EjercicioEvidencia.Modalidad = EjercicioEvidencia.Modalidad.LECTURA
@export var atril: PuntoInteraccion
@export var catalogo_atril: JSON
@export var estacion_actividad: PuntoInteraccion
@export var puesto_consulta: PuntoInteraccion

@onready var camara: Camera2D = $Camara
@onready var suelo: Sprite2D = mapa.get_node("Suelo")
@onready var jugador: Jugador = $Jugador
@onready var hud: HudArchivo = $HudArchivo

var personaje: String
var caso: CatalogoCasos.Caso
var lectura_atril: LecturaCatalogo
var _ruta: RutaDiagnostico
var _cliente: ClienteLecturas
var _estudiante_id: String
var punto_cercano: PuntoInteraccion
var expediente_abierto := false
var cerca_de_salida := false


func configurar(avatar: String, asignado: CatalogoCasos.Caso) -> void:
	personaje = avatar
	caso = asignado


func conectar_lecturas(cliente: ClienteLecturas, estudiante_id: String, ruta: RutaDiagnostico) -> void:
	_ruta = ruta
	_cliente = cliente
	_estudiante_id = estudiante_id


func _ready() -> void:
	get_viewport().size_changed.connect(_encuadrar_sala)
	_encuadrar_sala()
	jugador.global_position = mapa.get_node("PuntoDeEntrada").global_position
	jugador.elegir_avatar(personaje)
	if _cliente != null:
		hud.configurar_atril(_cliente, _estudiante_id, _ruta, modalidad)
		hud.perfil_solicitado.connect(diagnostico_solicitado.emit)
		_ruta.actualizada.connect(_actualizar_ruta)
		hud.recorrido.cambio_de_practica.connect(_actualizar_ruta)
		_actualizar_ruta()
	elif atril != null:
		# La escena aislada y las pruebas sin servidor conservan el catálogo de demostración.
		var lecturas := LecturaCatalogo.cargar(catalogo_atril)
		if not lecturas.is_empty():
			lectura_atril = lecturas[0]
	if caso != null and _cliente == null:
		hud.mostrar_caso(caso, modalidad)
	for punto: PuntoInteraccion in mapa.get_node("Interacciones").get_children():
		if _cliente != null or punto == atril or caso != null:
			punto.proximidad_cambiada.connect(_actualizar_proximidad.bind(punto))
	$Salida.proximidad_cambiada.connect(_actualizar_salida)
	hud.cierre_solicitado.connect(_mostrar_expediente.bind(false))


func _encuadrar_sala() -> void:
	var sala := suelo.global_transform * suelo.get_rect()
	var escala := get_viewport_rect().size / sala.size
	# En ventanas estrechas seguimos al jugador sin reducir las placas a unos pocos píxeles.
	var zoom := minf(escala.y, maxf(escala.x, 1.8))
	camara.zoom = Vector2.ONE * zoom
	camara.global_position = sala.get_center()
	camara.limit_left = roundi(sala.position.x)
	camara.limit_right = roundi(sala.end.x)
	camara.limit_enabled = zoom > escala.x
	set_process(camara.limit_enabled)


func _process(_delta: float) -> void:
	camara.global_position.x = jugador.global_position.x


func _actualizar_proximidad(cerca: bool, punto: PuntoInteraccion) -> void:
	if cerca:
		punto_cercano = punto
	elif punto_cercano == punto:
		punto_cercano = null
	_actualizar_aviso()


func _actualizar_salida(cerca: bool) -> void:
	cerca_de_salida = cerca
	_actualizar_aviso()


func _actualizar_ruta() -> void:
	if atril != null:
		mapa.get_node("Rotulos/Mesa").texto = "Mesa de análisis"
		mapa.get_node("Rotulos/Archivo").texto = "Tutor"
	_actualizar_aviso()


func iniciar_asignacion() -> void:
	if atril != null:
		var punto := puesto_consulta if _mesa_lista() else atril
		jugador.global_position = punto.global_position
		return
	expediente_abierto = true
	jugador.set_physics_process(false)
	hud.abrir_asignacion(_ruta.asignacion.get("sesionId", ""))
	_actualizar_aviso()


func _destino_sala() -> StringName:
	return &"casos_integrados" if modalidad == EjercicioEvidencia.Modalidad.CASOS_INTEGRADOS else &"taller"


func _mesa_lista() -> bool:
	return _ruta.fase == RutaDiagnostico.Fase.ACTIVIDADES or (
		_ruta.destino == &"lecturas" and _ruta.asignacion.get("fase") == "Actividades"
	)


func _aviso_lecturas() -> String:
	if punto_cercano == atril:
		return "E · Releer    |    Mesa de análisis →" if _mesa_lista() else "E · Abrir lectura"
	if punto_cercano == puesto_consulta:
		return "E · Resolver la tarea" if _mesa_lista() else "Primero termina la lectura en el atril"
	if punto_cercano != null:
		return "E · Consultar al tutor"
	if _mesa_lista():
		return "Ve a la mesa de análisis, a la derecha"
	if _ruta.fase == RutaDiagnostico.Fase.COMPLETADO and _ruta.destino != &"lecturas":
		return "Consulta la bitácora · Práctica libre en el atril"
	return _ruta.guia_sala()


func _interactuar_lecturas() -> void:
	if punto_cercano == puesto_consulta and not _mesa_lista():
		return
	expediente_abierto = true
	jugador.set_physics_process(false)
	if punto_cercano == atril or punto_cercano == puesto_consulta:
		var sesion: String = _ruta.asignacion.get("sesionId", "") if _ruta.destino == &"lecturas" else ""
		hud.abrir_asignacion(sesion, punto_cercano == atril, punto_cercano == puesto_consulta)
	else:
		hud.mostrar_expediente(true, false, true)
	_actualizar_aviso()


func _actualizar_aviso() -> void:
	$Salida/Cartel.visible = not cerca_de_salida and punto_cercano == null
	if cerca_de_salida:
		hud.mostrar_aviso("E · Volver al vestíbulo")
	elif _cliente != null and atril != null:
		hud.mostrar_aviso(_aviso_lecturas())
	elif _cliente != null:
		if _ruta.destino != _destino_sala():
			hud.mostrar_aviso("Vuelve a la bitácora para ver tu próxima tarea")
		elif _destino_sala() == &"casos_integrados":
			if punto_cercano == estacion_actividad:
				hud.mostrar_aviso("E · Comparar fuentes")
			elif punto_cercano != null:
				hud.mostrar_aviso("E · Consultar fuentes A y B")
			else:
				hud.mostrar_aviso("Lee las dos fuentes · Compara en la mesa central")
		elif punto_cercano == estacion_actividad:
			var pendiente: bool = _ruta.asignacion.get("fase") == "Actividades" or not hud.recorrido.actividad_en_mesa.is_empty()
			hud.mostrar_aviso("E · Continuar actividad" if pendiente else "E · Abrir refuerzo")
		elif punto_cercano == puesto_consulta:
			hud.mostrar_aviso("E · Consultar al tutor")
		else:
			hud.mostrar_aviso("Mesa de práctica al centro · Ayuda en el tablero")
	elif punto_cercano == null:
		hud.mostrar_aviso("")
	elif punto_cercano == atril:
		hud.mostrar_aviso("E · Abrir lectura" if lectura_atril != null else "Lectura no disponible")
	elif punto_cercano == estacion_actividad:
		hud.mostrar_aviso("E · Ir a la actividad")
	elif punto_cercano == puesto_consulta:
		hud.mostrar_aviso(hud.accion_consulta())
	else:
		hud.mostrar_aviso("E · Abrir expediente")


func _unhandled_input(evento: InputEvent) -> void:
	if expediente_abierto and evento.is_action_pressed("ui_cancel"):
		_mostrar_expediente(false)
	elif evento.is_action_pressed("interactuar"):
		if cerca_de_salida and not expediente_abierto:
			get_viewport().set_input_as_handled()
			regreso_solicitado.emit()
		elif punto_cercano != null:
			get_viewport().set_input_as_handled()
			if not expediente_abierto and _cliente != null and atril == null:
				if _ruta.destino != _destino_sala():
					return
				if _destino_sala() == &"casos_integrados" and punto_cercano != estacion_actividad:
					expediente_abierto = true
					jugador.set_physics_process(false)
					hud.abrir_asignacion(_ruta.asignacion.sesionId, true)
					_actualizar_aviso()
					return
				if punto_cercano == estacion_actividad:
					iniciar_asignacion()
					return
			if not expediente_abierto and _cliente != null and atril != null:
				_interactuar_lecturas()
				return
			_mostrar_expediente(not expediente_abierto)


func _mostrar_expediente(abierto: bool) -> void:
	var abrir_atril := abierto and atril != null and punto_cercano == atril
	if abrir_atril and _cliente == null and lectura_atril == null:
		return
	expediente_abierto = abierto
	jugador.set_physics_process(not abierto)
	if abrir_atril:
		hud.abrir_documento(lectura_atril)
	else:
		hud.mostrar_expediente(
			abierto, punto_cercano == estacion_actividad, punto_cercano == puesto_consulta
		)
	_actualizar_aviso()
