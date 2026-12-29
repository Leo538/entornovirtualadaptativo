class_name Bitacora
extends CanvasLayer

signal iniciar
signal cerrada


func _ready() -> void:
	%Iniciar.pressed.connect(iniciar.emit)
	%Cerrar.pressed.connect(cerrada.emit)


func presentar(ruta: RutaDiagnostico) -> void:
	show()
	var datos := ruta.asignacion
	var sala: String = RutaDiagnostico.SALAS.get(ruta.destino, "Mi recorrido")
	%Destino.text = "BITÁCORA   ·   " + sala.to_upper()
	%Titulo.text = "Otavalo, una joya para visitar"
	%Tarea.text = "Abre el libro en el atril. Después, resuelve la práctica en la mesa."
	%Motivo.text = "Tu trabajo orientará las próximas lecturas."
	%Ayuda.text = "Puedes consultar el texto y pedir pistas."
	%Iniciar.visible = true
	%Iniciar.text = ruta.accion()
	match ruta.fase:
		RutaDiagnostico.Fase.CONSULTANDO, RutaDiagnostico.Fase.SIN_CONEXION:
			_espera(ruta.fase == RutaDiagnostico.Fase.SIN_CONEXION)
		RutaDiagnostico.Fase.ACTIVIDADES:
			%Tarea.text = "Continúa la práctica en la mesa de análisis."
		RutaDiagnostico.Fase.COMPLETADO:
			if datos.is_empty() or datos.get("estado") == "Error":
				_espera(not datos.is_empty())
			else:
				_presentar_practica(ruta)
	$Scroll.scroll_vertical = 0
	if %Iniciar.visible:
		%Iniciar.grab_focus()
	else:
		%Cerrar.grab_focus()


func _espera(error: bool) -> void:
	%Titulo.text = "Sin conexión" if error else "Consultando tu avance…"
	%Tarea.text = "Vuelve a abrir la bitácora para reintentar." if error else ""
	%Motivo.text = ""
	%Ayuda.text = ""
	%Iniciar.hide()


func _presentar_practica(ruta: RutaDiagnostico) -> void:
	var datos := ruta.asignacion
	var disponible := not ruta.destino.is_empty()
	%Iniciar.visible = disponible
	%Titulo.text = datos.titulo if disponible else "Sin práctica disponible"
	%Tarea.text = datos.mensaje
	%Motivo.text = datos.motivo
	%Ayuda.text = datos.get("ayuda", "")
	if ruta.destino == &"lecturas":
		%Ayuda.text = "Pulsa E en la mesa para responder." if datos.fase == "Actividades" else "Pulsa E en el atril para abrir el libro."
	elif not disponible:
		%Ayuda.text = "Tu avance está guardado. Vuelve al vestíbulo o consulta al docente."

	var progreso: Dictionary = datos.get("progreso", {})
	if progreso.is_empty():
		return
	var habilidades := {
		"LocalizarDatos": "Localizar datos explícitos",
		"InferirSignificado": "Inferir significados",
		"EvaluarFuncion": "Evaluar la función de una expresión"
	}
	var nombre: String = habilidades.get(datos.habilidad, datos.dimension)
	var avance := "%s · Nivel %d\n%d de %d respuestas válidas · Aciertos %d\nLecturas distintas %d (mínimo %d)" % [
		nombre, int(datos.dificultad), int(progreso.validas), int(progreso.minimoItems),
		int(progreso.aciertos), int(progreso.lecturas), int(progreso.minimoLecturas)
	]
	if datos.regla == "PracticaAdicional":
		var faltan := maxi(0, int(progreso.minimoItems) - int(progreso.validas))
		var textos := maxi(0, int(progreso.minimoLecturas) - int(progreso.lecturas))
		var requisitos := PackedStringArray()
		if faltan > 0:
			requisitos.append("Falta una respuesta sin pista." if faltan == 1 else "Faltan %d respuestas sin pista." % faltan)
		if textos > 0:
			requisitos.append("Necesitas otra lectura." if textos == 1 else "Necesitas %d lecturas más." % textos)
		if not disponible:
			requisitos.insert(0, "Sin más tareas elegibles para esta habilidad y nivel.")
		%Tarea.text = " ".join(requisitos)
		%Motivo.text = avance + "\nCuenta el primer intento sin pista de cada pregunta, incluso si fallas."
	else:
		%Motivo.text = avance + "\n" + datos.motivo
