class_name RutaDiagnostico
extends RefCounted
## La API decide la fase y la asignación. Solo el atril inicia el diagnóstico.

signal actualizada

enum Fase { CONSULTANDO, NUEVA, LECTURA, ACTIVIDADES, COMPLETADO, SIN_CONEXION }

var fase := Fase.CONSULTANDO
var hay_respuestas := false
var _consulta := 0
var asignacion: Dictionary = {}
var destino: StringName:
	get:
		if fase == Fase.COMPLETADO:
			var sala: Variant = asignacion.get("destino")
			return StringName(sala) if sala is String and SALAS.has(StringName(sala)) else &""
		return &"lecturas"

const SALAS := {
	&"lecturas": "Lecturas · oeste",
	&"taller": "Taller de lectura · norte",
	&"casos_integrados": "Casos integrados · este"
}


func actualizar_practica(cliente: ClienteLecturas) -> void:
	_consulta += 1
	var solicitud := _consulta
	asignacion = {}
	actualizada.emit()
	var respuesta := await cliente.obtener_recomendacion()
	if solicitud != _consulta:
		return
	asignacion = respuesta.datos if respuesta.correcto() else {"estado": "Error"}
	actualizada.emit()


func accion() -> String:
	var empezada: bool = fase in [Fase.LECTURA, Fase.ACTIVIDADES] or asignacion.get("fase") == "Actividades"
	return "Continuar" if empezada else "Iniciar"


func consultar(cliente: ClienteLecturas) -> void:
	_consulta += 1
	var solicitud := _consulta
	var resultado := await cliente.recuperar_diagnostico()
	if solicitud != _consulta:
		return
	if resultado.correcto():
		recibir(resultado.datos)
		if fase == Fase.COMPLETADO:
			actualizar_practica(cliente)
	else:
		fase = Fase.NUEVA if resultado.codigo == 404 else Fase.SIN_CONEXION
		actualizada.emit()


func recibir(datos: Dictionary) -> void:
	# Un libro recién abierto tiene prioridad sobre consultas previas todavía en vuelo.
	_consulta += 1
	hay_respuestas = not datos.respuestas.is_empty()
	match datos.fase:
		"Lectura":
			fase = Fase.LECTURA
		"Actividades":
			fase = Fase.ACTIVIDADES
		"Completado":
			fase = Fase.COMPLETADO
		_:
			fase = Fase.SIN_CONEXION
	actualizada.emit()


func guia_vestibulo() -> String:
	match fase:
		Fase.COMPLETADO:
			if asignacion.is_empty():
				return "Consultando tu práctica…"
			if destino.is_empty():
				return "Consulta la bitácora junto a la entrada"
			return "%s  ·  %s" % [accion(), SALAS.get(destino, "Bitácora")]
		Fase.NUEVA:
			return "Iniciar lectura  ·  Ve a Lecturas, al oeste"
		Fase.LECTURA:
			return "Continuar lectura  ·  Lecturas, al oeste"
		Fase.ACTIVIDADES:
			return "Continuar actividades  ·  Lecturas, al oeste"
		Fase.SIN_CONEXION:
			return "Sin conexión  ·  Vuelve a intentarlo en el atril"
		_:
			return ""


func guia_sala() -> String:
	match fase:
		Fase.COMPLETADO:
			if destino == &"taller":
				return "Refuerzo en el Taller · Vuelve al vestíbulo"
			return "Práctica con el tutor · Lectura libre en el atril"
		Fase.ACTIVIDADES:
			return "Ve a la mesa de análisis, a la derecha"
		Fase.SIN_CONEXION:
			return "Vuelve a conectar desde el atril"
		Fase.NUEVA, Fase.LECTURA:
			return "Acércate al atril del centro"
		_:
			return ""
