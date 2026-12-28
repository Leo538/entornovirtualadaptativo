class_name RutaDiagnostico
extends RefCounted
## La fase viene de la API. Consultar el vestíbulo nunca crea una sesión.

signal actualizada

enum Fase { CONSULTANDO, NUEVA, LECTURA, ACTIVIDADES, COMPLETADO, SIN_CONEXION }

var fase := Fase.CONSULTANDO
var hay_respuestas := false
var _consulta := 0


func consultar(cliente: ClienteLecturas) -> void:
	_consulta += 1
	var solicitud := _consulta
	var resultado := await cliente.recuperar_diagnostico()
	if solicitud != _consulta:
		return
	if resultado.correcto():
		recibir(resultado.datos)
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
			return "Tu práctica  ·  Consulta al tutor de Lecturas"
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
			return "Consulta al tutor, a la derecha"
		Fase.ACTIVIDADES:
			return "Ve a la mesa de análisis, a la derecha"
		Fase.SIN_CONEXION:
			return "Vuelve a conectar desde el atril"
		Fase.NUEVA, Fase.LECTURA:
			return "Acércate al atril del centro"
		_:
			return ""
