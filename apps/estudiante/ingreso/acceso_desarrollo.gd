class_name AccesoDesarrollo
extends ServicioAcceso

# Datos ficticios de la demostración local, sin acceso a la API.
const CORREO := "alumno10@test.com"
const USUARIO := "alumno10"
const CLAVE := "demo10"


static func disponible() -> bool:
	return OS.has_feature("editor") and OS.is_debug_build()


func autenticar(usuario: String, clave: String) -> String:
	if disponible() and usuario.strip_edges().to_lower() in [CORREO, USUARIO] and clave == CLAVE:
		return "demo-10"
	return ""
