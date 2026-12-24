class_name PerfilEstudiante
extends RefCounted

var estudiante_id: String
var personaje: String
var tema: String
var tipo_lectura: String
var apoyo: String
var caso: CatalogoCasos.Caso


func _init(identificador: String) -> void:
	estudiante_id = identificador


func asignar_preferencias(nuevo_tema: String, tipo: String, nuevo_apoyo: String) -> void:
	tema = nuevo_tema
	tipo_lectura = tipo
	apoyo = nuevo_apoyo
	caso = CatalogoCasos.recomendar(tema, tipo_lectura, apoyo)


func cargar() -> void:
	var archivo := ConfigFile.new()
	if archivo.load(_ruta()) != OK:
		return
	var elegido: String = str(archivo.get_value("perfil", "personaje", ""))
	if elegido in ["Hombre", "Mujer"]:
		personaje = elegido
	tema = str(archivo.get_value("preferencias", "tema", ""))
	tipo_lectura = str(archivo.get_value("preferencias", "tipo_lectura", ""))
	apoyo = str(archivo.get_value("preferencias", "apoyo", ""))
	if tema not in CatalogoCasos.TEMAS or tipo_lectura not in CatalogoCasos.TIPOS:
		return
	var caso_id := str(archivo.get_value("perfil", "caso_id", ""))
	caso = CatalogoCasos.obtener(caso_id, apoyo)
	if caso == null:
		caso = CatalogoCasos.recomendar(tema, tipo_lectura, apoyo)


func guardar() -> Error:
	var archivo := ConfigFile.new()
	archivo.set_value("perfil", "estudiante_id", estudiante_id)
	archivo.set_value("perfil", "personaje", personaje)
	if caso != null:
		archivo.set_value("preferencias", "tema", tema)
		archivo.set_value("preferencias", "tipo_lectura", tipo_lectura)
		archivo.set_value("preferencias", "apoyo", apoyo)
		archivo.set_value("perfil", "caso_id", caso.id)
	return archivo.save(_ruta())


func _ruta() -> String:
	return "user://perfil_%s.cfg" % estudiante_id.validate_filename()
