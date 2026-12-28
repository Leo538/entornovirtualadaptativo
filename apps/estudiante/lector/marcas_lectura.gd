extends RefCounted
## Las marcas son intervalos [inicio, fin) en el texto de una página.

enum Herramienta { NINGUNA, SUBRAYAR, RESALTAR, BORRAR }

var _archivo := ConfigFile.new()
var _ruta: String
var _clave: String


func cargar(ruta: String, titulo: String) -> Error:
	_archivo.clear()
	_clave = titulo.uri_encode()
	_ruta = ruta
	if ruta.is_empty() or not FileAccess.file_exists(ruta):
		return OK
	var error := _archivo.load(ruta)
	if error != OK:
		# Evitar sobrescribir un archivo que no se pudo recuperar.
		_ruta = ""
	return error


func leer(pagina: int, texto: String) -> Array[Vector3i]:
	var tramos: Array[Vector3i] = []
	var registro: Variant = _archivo.get_value(_clave, str(pagina), {})
	if not registro is Dictionary or registro.get("texto") != texto:
		return tramos
	var guardados: Variant = registro.get("tramos")
	if not guardados is Array:
		return tramos
	for tramo: Variant in guardados:
		if not tramo is Vector3i or tramo.z not in [Herramienta.SUBRAYAR, Herramienta.RESALTAR]:
			continue
		if tramo.x >= 0 and tramo.x < tramo.y and tramo.y <= texto.length():
			tramos.append(tramo)
	return tramos


func actualizar(
		pagina: int, texto: String, seleccion: Vector2i, herramienta: Herramienta
) -> Error:
	var desde := maxi(0, seleccion.x)
	var hasta := mini(texto.length(), seleccion.y)
	if desde >= hasta or herramienta == Herramienta.NINGUNA:
		return ERR_INVALID_PARAMETER
	var resultado: Array[Vector3i] = []
	for tramo in leer(pagina, texto):
		if tramo.y <= desde or tramo.x >= hasta:
			resultado.append(tramo)
		elif herramienta != Herramienta.BORRAR and tramo.z != herramienta:
			resultado.append(tramo)
		else:
			if tramo.x < desde:
				resultado.append(Vector3i(tramo.x, desde, tramo.z))
			if tramo.y > hasta:
				resultado.append(Vector3i(hasta, tramo.y, tramo.z))
	if herramienta != Herramienta.BORRAR:
		resultado.append(Vector3i(desde, hasta, herramienta))
	_archivo.set_value(_clave, str(pagina), {"texto": texto, "tramos": resultado})
	return OK if _ruta.is_empty() else _archivo.save(_ruta)


func ultima_pagina(sesion: String) -> int:
	return int(_archivo.get_value(_clave, "pagina_" + sesion, 0))


func guardar_pagina(sesion: String, pagina: int) -> Error:
	if _ruta.is_empty():
		return OK
	_archivo.set_value(_clave, "pagina_" + sesion, pagina)
	return _archivo.save(_ruta)
