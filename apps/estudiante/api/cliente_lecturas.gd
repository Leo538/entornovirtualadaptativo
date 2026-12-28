class_name ClienteLecturas
extends ServicioAcceso
## El token pertenece a la ejecución del juego. No se escribe en el perfil local.

const URL_LOCAL := "http://127.0.0.1:5180/api"


class Resultado:
	var codigo: int
	var datos: Dictionary
	var mensaje: String

	func _init(estado: int, contenido: Dictionary, detalle: String = "") -> void:
		codigo = estado
		datos = contenido
		mensaje = detalle

	func correcto() -> bool:
		return codigo == 200 and not datos.is_empty()


var _raiz: Node
var _url: String
var _token: String


func _init(raiz: Node) -> void:
	_raiz = raiz
	_url = OS.get_environment("EVA_API_URL").strip_edges().trim_suffix("/")
	if _url.is_empty():
		_url = ProjectSettings.get_setting("archivo/api_url", URL_LOCAL)


func autenticar(usuario: String, clave: String) -> String:
	_token = ""
	error_acceso = ""
	var acceso := await _solicitar("/acceso", HTTPClient.METHOD_POST, {
		"usuario": usuario, "clave": clave
	})
	if not acceso.correcto():
		if acceso.codigo != 401:
			error_acceso = "No se pudo conectar al servicio de ingreso. Vuelve a intentarlo."
		return ""
	_token = acceso.datos.get("accessToken", "")
	if _token.is_empty():
		return ""
	var identidad := await _solicitar("/yo", HTTPClient.METHOD_GET)
	if not identidad.correcto():
		_token = ""
		error_acceso = "No se pudo recuperar el perfil. Vuelve a intentarlo."
		return ""
	return identidad.datos.get("id", "")


func recuperar_diagnostico() -> Resultado:
	return await _solicitar("/diagnostico", HTTPClient.METHOD_GET)


func abrir_lectura_inicial() -> Resultado:
	return await _solicitar("/primera-practica", HTTPClient.METHOD_POST)


func finalizar_lectura(sesion: String) -> Resultado:
	return await _solicitar("/sesiones/%s/lectura-finalizada" % sesion.uri_encode(), HTTPClient.METHOD_PUT)


func pedir_ayuda(sesion: String, pregunta_id: int) -> Resultado:
	return await _solicitar("/sesiones/%s/ayudas" % sesion.uri_encode(), HTTPClient.METHOD_POST,
			{"preguntaId": pregunta_id})


func obtener_recomendacion() -> Resultado:
	return await _solicitar("/recomendacion", HTTPClient.METHOD_POST)


func recuperar_sesion(sesion: String) -> Resultado:
	return await _solicitar("/sesiones/%s" % sesion.uri_encode(), HTTPClient.METHOD_GET)


func iniciar_o_retomar(origen: int) -> Resultado:
	return await _solicitar("/lecturas/%d/sesion" % origen, HTTPClient.METHOD_POST)


func responder(sesion: String, envio: Dictionary) -> Resultado:
	return await _solicitar("/sesiones/%s/respuestas" % sesion.uri_encode(), HTTPClient.METHOD_POST, envio)


func _solicitar(ruta: String, metodo: HTTPClient.Method, cuerpo: Dictionary = {}) -> Resultado:
	var peticion := HTTPRequest.new()
	peticion.timeout = 10.0
	peticion.max_redirects = 0
	_raiz.add_child(peticion)
	var cabeceras := PackedStringArray(["Accept: application/json"])
	if not _token.is_empty():
		cabeceras.append("Authorization: Bearer " + _token)
	var datos := ""
	if not cuerpo.is_empty():
		cabeceras.append("Content-Type: application/json")
		datos = JSON.stringify(cuerpo)

	var error := peticion.request(_url + ruta, cabeceras, metodo, datos)
	if error != OK:
		peticion.queue_free()
		return Resultado.new(0, {}, "No se pudo iniciar la conexión.")
	var respuesta: Array = await peticion.request_completed
	peticion.queue_free()
	if respuesta[0] != HTTPRequest.RESULT_SUCCESS:
		return Resultado.new(0, {}, "No se pudo contactar con el servidor.")
	var codigo: int = respuesta[1]
	var bytes: PackedByteArray = respuesta[3]
	var json := JSON.new()
	var contenido := {}
	if not bytes.is_empty() and json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary:
		contenido = json.data
	return Resultado.new(codigo, contenido, contenido.get("detail", ""))



static func nuevo_id_envio() -> String:
	# UUID v4 generado una sola vez por confirmación, incluso si se pierde el recibo.
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hexadecimal := bytes.hex_encode()
	return hexadecimal.insert(20, "-").insert(16, "-").insert(12, "-").insert(8, "-")
