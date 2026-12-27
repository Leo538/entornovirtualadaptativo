class_name Login
extends Control

signal ingreso_solicitado(usuario: String, clave: String)

@onready var usuario: LineEdit = %Usuario
@onready var clave: LineEdit = %Clave


func _ready() -> void:
	usuario.grab_focus()
	usuario.text_changed.connect(_limpiar_error)
	clave.text_changed.connect(_limpiar_error)
	usuario.text_submitted.connect(func(_valor: String) -> void: clave.grab_focus())
	clave.text_submitted.connect(func(_valor: String) -> void: _enviar())
	%Entrar.pressed.connect(_enviar)
	%VerClave.toggled.connect(_alternar_visibilidad)


func bloquear(ocupado: bool) -> void:
	%Entrar.disabled = ocupado
	%VerClave.disabled = ocupado
	usuario.editable = not ocupado
	clave.editable = not ocupado


func mostrar_error(mensaje: String) -> void:
	%Error.text = mensaje
	%Error.visible = not mensaje.is_empty()
	%MargenError.visible = %Error.visible


func _limpiar_error(_valor: String) -> void:
	mostrar_error("")


func _enviar() -> void:
	if %Entrar.disabled:
		return
	if usuario.text.strip_edges().is_empty() or clave.text.strip_edges().is_empty():
		mostrar_error("Completa el correo o usuario y la contraseña.")
		return
	mostrar_error("")
	ingreso_solicitado.emit(usuario.text.strip_edges(), clave.text)


func _alternar_visibilidad(visible_clave: bool) -> void:
	clave.secret = not visible_clave
	%VerClave.tooltip_text = "Ocultar contraseña" if visible_clave else "Mostrar contraseña"
	clave.grab_focus()
	clave.caret_column = clave.text.length()
