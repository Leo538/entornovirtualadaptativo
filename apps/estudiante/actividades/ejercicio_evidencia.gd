class_name EjercicioEvidencia
extends RefCounted
## Práctica local. La devolución no cambia el perfil ni acredita progreso.

enum Modalidad { LECTURA, TALLER, CASOS_INTEGRADOS }

# Los índices se refieren al orden de los fragmentos del expediente.
const EJERCICIOS := {
	"reservas": {
		"pregunta": "¿Qué acción de Ana y Luis permite reproducir el error?",
		"respuesta": 1,
		"pista": "Busca qué hacen los dos antes de que cambie la página.",
		"acierto": "Ambos reservan antes de que se actualice la disponibilidad. Ese es el paso clave.",
		"registro": "El sistema emitió dos confirmaciones para un único equipo.",
		"coincidencia": 2,
		"explicacion": "Las dos confirmaciones superan la capacidad del laboratorio."
	},
	"limites": {
		"pregunta": "¿Qué fragmento explica cómo se eligen las pruebas de frontera?",
		"respuesta": 1,
		"pista": "Busca la relación entre los valores de prueba y el límite.",
		"acierto": "Con un máximo de 30, conviene probar con 29, 30 y 31 estudiantes.",
		"registro": "En la única prueba se inscribieron 20 personas.",
		"coincidencia": 2,
		"explicacion": "Esa prueba deja sin verificar lo que ocurre al llegar al límite de cupos."
	},
	"avisos": {
		"pregunta": "¿Qué frase del pedido original deja el plazo sin precisar?",
		"respuesta": 0,
		"pista": "Busca las palabras con las que la secretaría describe el tiempo de aviso.",
		"acierto": "«Con antelación» no indica un mínimo de minutos que se pueda comprobar.",
		"registro": "La clase empezó a las 9 y el aviso salió a las 8:55.",
		"coincidencia": 1,
		"explicacion": "La diferencia entre las dos horas confirma los cinco minutos de aviso."
	},
	"criterios": {
		"pregunta": "¿Qué fragmento nombra una prueba visible de que se recibió el archivo?",
		"respuesta": 1,
		"pista": "Busca qué recibe el estudiante tras la entrega.",
		"acierto": "El comprobante con fecha y hora permite verificar la entrega.",
		"registro": "El equipo exige que cada criterio pueda comprobarse mediante observación.",
		"coincidencia": 0,
		"explicacion": "La definición explica por qué el equipo pide una condición observable."
	},
	"reportes": {
		"pregunta": "¿Qué fragmento describe el riesgo de duplicar la fórmula?",
		"respuesta": 1,
		"pista": "Busca qué ocurre al añadir el segundo formato.",
		"acierto": "Una copia quedó desactualizada. Compartir el cálculo evita esa diferencia.",
		"registro": "El componente que genera el PDF también calcula las calificaciones.",
		"coincidencia": 0,
		"explicacion": "El fragmento confirma que el módulo tiene dos responsabilidades."
	},
	"capas": {
		"pregunta": "¿Qué fragmento explica la ventaja de separar las tareas?",
		"respuesta": 1,
		"pista": "Busca qué se puede cambiar sin alterar la regla de inscripción.",
		"acierto": "Se puede cambiar el formulario y conservar la validación del cupo.",
		"registro": "La interfaz recoge los datos y otra capa se encarga de guardarlos.",
		"coincidencia": 0,
		"explicacion": "La lectura identifica la persistencia como la capa que almacena los datos."
	}
}

var pregunta: String
var apoyo: String
var evidencia: String
var explicacion: String
var pista: String


func _init(caso: CatalogoCasos.Caso, modalidad: Modalidad) -> void:
	var datos: Dictionary = EJERCICIOS[caso.id]
	if modalidad == Modalidad.CASOS_INTEGRADOS:
		pregunta = "¿Qué fragmento de la lectura respalda este registro?"
		apoyo = datos.registro
		evidencia = caso.fragmentos[datos.coincidencia]
		explicacion = datos.explicacion
		pista = "Compara los detalles del registro con los hechos del texto."
	else:
		pregunta = datos.pregunta
		evidencia = caso.fragmentos[datos.respuesta]
		explicacion = datos.acierto
		pista = datos.pista
		if modalidad == Modalidad.TALLER:
			apoyo = pista


func evaluar(fragmento: String) -> String:
	if fragmento == evidencia:
		return explicacion
	return pista
