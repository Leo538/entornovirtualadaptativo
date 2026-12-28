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
				%Iniciar.visible = not ruta.destino.is_empty()
				%Titulo.text = datos.titulo if %Iniciar.visible else "Sin práctica disponible"
				%Tarea.text = datos.mensaje
				%Motivo.text = datos.motivo
				%Ayuda.text = datos.get("ayuda", "")
				if not %Iniciar.visible:
					%Ayuda.text = "Tu avance está guardado. Vuelve al vestíbulo para recorrer la biblioteca."
				elif ruta.destino == &"lecturas":
					%Ayuda.text = "En la mesa puedes consultar el texto o pedir una pista al tutor."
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
