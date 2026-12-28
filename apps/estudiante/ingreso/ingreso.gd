extends Node

const SELECCION := preload("res://ingreso/seleccion_personaje.tscn")
const ENCUESTA := preload("res://ingreso/encuesta.tscn")
const DIAGNOSTICO := preload("res://diagnostico/diagnostico_inicial.tscn")
const VESTIBULO := preload("res://vestibulo/vestibulo.tscn")
const SALAS := {
	&"lecturas": preload("res://escenas/biblioteca.tscn"),
	&"taller": preload("res://escenas/taller.tscn"),
	&"casos_integrados": preload("res://escenas/casos_integrados.tscn")
}

var servicio: ServicioAcceso
var perfil: PerfilEstudiante
var depuracion: MenuDepuracion
var ruta: RutaDiagnostico
@onready var pantalla: Node = $Login


func _ready() -> void:
	var login := pantalla as Login
	if servicio == null:
		servicio = ClienteLecturas.new(self)
	login.ingreso_solicitado.connect(_autenticar)


func _autenticar(usuario: String, clave: String) -> void:
	var login := pantalla as Login
	login.bloquear(true)
	var identificador: String = await servicio.autenticar(usuario, clave)
	if identificador.is_empty():
		login.bloquear(false)
		var error := servicio.error_acceso
		login.mostrar_error(error if not error.is_empty() else "El correo, usuario o contraseña no son correctos.")
		return
	perfil = PerfilEstudiante.new(identificador)
	perfil.cargar()
	_continuar()


func _continuar() -> void:
	if perfil.personaje.is_empty():
		var selector := SELECCION.instantiate() as SeleccionPersonaje
		selector.personaje_elegido.connect(_elegir_personaje)
		_mostrar(selector)
	elif perfil.caso == null:
		var encuesta := ENCUESTA.instantiate() as Encuesta
		encuesta.respondida.connect(_responder)
		_mostrar(encuesta)
	else:
		_entrar_en_biblioteca()


func _entrar_en_biblioteca() -> void:
	if OS.has_feature("editor") and OS.is_debug_build() and depuracion == null:
		depuracion = preload("res://depuracion/menu_depuracion.tscn").instantiate()
		add_child(depuracion)
		depuracion.destino_solicitado.connect(_abrir_sala)
		depuracion.acceso_cambiado.connect(_actualizar_puertas)
	_abrir_vestibulo()


func _abrir_diagnostico() -> void:
	if ruta == null or ruta.fase not in [RutaDiagnostico.Fase.ACTIVIDADES, RutaDiagnostico.Fase.COMPLETADO]:
		return
	if depuracion != null:
		depuracion.hide()
	var diagnostico := DIAGNOSTICO.instantiate() as DiagnosticoInicial
	diagnostico.continuar.connect(_abrir_vestibulo)
	_mostrar(diagnostico)
	diagnostico.iniciar(servicio as ClienteLecturas)


func _mostrar(siguiente: Node) -> void:
	# Retirar las colisiones anteriores antes del primer paso de física en la nueva sala.
	pantalla.queue_free()
	remove_child(pantalla)
	pantalla = siguiente
	add_child(pantalla)


func _abrir_vestibulo(origen: StringName = &"") -> void:
	var vestibulo := VESTIBULO.instantiate() as Vestibulo
	vestibulo.configurar(perfil.personaje, origen)
	vestibulo.entrada_solicitada.connect(_abrir_sala)
	_mostrar(vestibulo)
	if servicio is ClienteLecturas:
		ruta = RutaDiagnostico.new()
		vestibulo.seguir_ruta(ruta, servicio as ClienteLecturas)
		ruta.consultar(servicio as ClienteLecturas)
	if depuracion != null:
		depuracion.show()
		_actualizar_puertas(depuracion.todas_habilitadas)


func _actualizar_puertas(habilitadas: bool) -> void:
	if pantalla is Vestibulo:
		pantalla.habilitar_paso_temporal(habilitadas)


func _abrir_sala(destino: StringName, puerta: StringName = &"") -> void:
	if destino == &"vestibulo":
		_abrir_vestibulo()
		return
	var escena: PackedScene = SALAS.get(destino)
	if escena == null:
		push_warning("Sala pendiente: %s" % destino)
		return
	var sala := escena.instantiate() as Biblioteca
	sala.configurar(perfil.personaje, perfil.caso)
	var asignada := ruta != null and ruta.destino == destino
	if servicio is ClienteLecturas and (destino == &"lecturas" or asignada):
		sala.conectar_lecturas(servicio as ClienteLecturas, perfil.estudiante_id, ruta)
		sala.diagnostico_solicitado.connect(_abrir_diagnostico)
	var origen := destino if puerta.is_empty() or puerta == &"Bitacora" else puerta
	sala.regreso_solicitado.connect(_abrir_vestibulo.bind(origen))
	_mostrar(sala)
	if puerta == &"Bitacora" and asignada:
		sala.iniciar_asignacion()


func _elegir_personaje(personaje: String) -> void:
	perfil.personaje = personaje
	_guardar_y_continuar()


func _responder(tema: String, tipo: String, apoyo: String) -> void:
	perfil.asignar_preferencias(tema, tipo, apoyo)
	_guardar_y_continuar()


func _guardar_y_continuar() -> void:
	if perfil.guardar() != OK:
		push_warning("No se pudo guardar el perfil local. El avance durará esta sesión.")
	_continuar()
