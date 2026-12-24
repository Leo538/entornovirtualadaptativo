class_name CatalogoCasos
extends RefCounted

const TEMAS := ["Pruebas y errores", "Requisitos", "Diseño de software"]
const TIPOS := ["Caso práctico", "Texto explicativo"]
const APOYOS := ["Pista inicial", "Glosario", "Sin apoyo"]

# Catálogo local de demostración. Cada texto tiene dos apoyos opcionales.
const CASOS := {
	"reservas": {
		"titulo": "Dos reservas para un turno",
		"fragmentos": [
			"Ana y Luis ven libre el mismo turno de laboratorio.",
			"Ambos pulsan Reservar antes de que la página se actualice.",
			"Cada uno recibe una confirmación, pero solo hay un equipo disponible."
		],
		"pregunta": "¿Qué pasos repetirías para reproducir el error?",
		"pista": "Fíjate en el intervalo entre consultar la disponibilidad y confirmar la reserva.",
		"glosario": "Concurrencia. Dos operaciones avanzan durante un mismo intervalo de tiempo."
	},
	"limites": {
		"titulo": "El límite de inscripciones",
		"fragmentos": [
			"Una asignatura admite hasta 30 estudiantes.",
			"Las pruebas de frontera comprueban qué ocurre justo antes del límite, en el límite y después de él.",
			"Probar solo con un grupo de 20 dejaría sin verificar la regla principal."
		],
		"pregunta": "¿Qué tres cantidades probarías?",
		"pista": "El último cupo disponible también debe poder asignarse.",
		"glosario": "Valor de frontera. Dato que se encuentra en el extremo de un intervalo permitido."
	},
	"avisos": {
		"titulo": "El aviso que nunca llegó",
		"fragmentos": [
			"La secretaría pide avisar de los cambios de aula con antelación.",
			"El sistema envía un correo cinco minutos antes de clase.",
			"Quienes vienen desde otro edificio llegan tarde."
		],
		"pregunta": "¿Qué información falta en el requisito para poder comprobarlo?",
		"pista": "Piensa en cómo medirías la expresión «con antelación».",
		"glosario": "Requisito. Condición que el sistema debe cumplir para satisfacer una necesidad."
	},
	"criterios": {
		"titulo": "¿Cuándo está lista una entrega?",
		"fragmentos": [
			"Un criterio de aceptación describe una condición observable.",
			"Para la entrega de una tarea, «el sistema funciona bien» aporta menos información que «al recibir el archivo se muestra un comprobante con fecha y hora»."
		],
		"pregunta": "¿Qué evidencia permite verificar el segundo criterio?",
		"pista": "Busca el resultado que puede observar el estudiante.",
		"glosario": "Criterio de aceptación. Condición comprobable que permite dar por cumplido un requisito."
	},
	"reportes": {
		"titulo": "Un reporte, dos formatos",
		"fragmentos": [
			"El sistema calcula las notas en el mismo módulo que genera los informes PDF.",
			"Al agregar un formato de hoja de cálculo, el equipo duplica la fórmula del promedio y una versión queda desactualizada."
		],
		"pregunta": "¿Qué parte convendría compartir?",
		"pista": "Distingue el cálculo de las notas de la forma de presentarlas.",
		"glosario": "Módulo. Conjunto de elementos de software que resuelven una responsabilidad concreta."
	},
	"capas": {
		"titulo": "Las capas de una aplicación",
		"fragmentos": [
			"La interfaz recoge los datos, las reglas determinan si son válidos y la capa de persistencia los almacena.",
			"Separar estas tareas permite cambiar el formulario sin modificar la regla que valida un cupo."
		],
		"pregunta": "¿Qué parte seguiría igual si la inscripción se hiciera desde un teléfono?",
		"pista": "Identifica la decisión que debe mantenerse en cualquier dispositivo.",
		"glosario": "Persistencia. Conservación de datos para recuperarlos en una sesión posterior."
	}
}
const POR_TEMA := {
	"Pruebas y errores": ["reservas", "limites"],
	"Requisitos": ["avisos", "criterios"],
	"Diseño de software": ["reportes", "capas"]
}


class Caso:
	var id: String
	var titulo: String
	var fragmentos: PackedStringArray
	var pregunta: String
	var ayuda: String
	var texto: String:
		get:
			return " ".join(fragmentos) + "\n\n" + pregunta


static func recomendar(tema: String, tipo: String, apoyo: String) -> Caso:
	if not POR_TEMA.has(tema) or tipo not in TIPOS or apoyo not in APOYOS:
		return null
	return obtener(POR_TEMA[tema][TIPOS.find(tipo)], apoyo)


static func obtener(id: String, apoyo: String) -> Caso:
	if not CASOS.has(id) or apoyo not in APOYOS:
		return null
	var caso := Caso.new()
	caso.id = id
	var datos: Dictionary = CASOS[id]
	caso.titulo = datos.titulo
	caso.fragmentos = PackedStringArray(datos.fragmentos)
	caso.pregunta = datos.pregunta
	match apoyo:
		"Pista inicial":
			caso.ayuda = datos.pista
		"Glosario":
			caso.ayuda = datos.glosario
	return caso
