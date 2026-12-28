# Lecturas y actividades

## Arranque local

Se necesita Docker Desktop con contenedores Linux y Docker Compose. Los
comandos de PowerShell parten de la raíz del repositorio. El SDK de
.NET 10 se ejecuta dentro de Docker.

```powershell
Set-Location .\services\api
.\Preparar.ps1
docker compose up -d --wait postgres
docker compose build api
docker compose run --rm api migrar
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose up -d api
Get-Content .env | Select-String '^ALUMNO'
```

`Preparar.ps1` crea `.env` con claves aleatorias solo si falta y descarga
[el catálogo de main](https://github.com/Papuxking/virtual-world-reading-ai-backend/blob/main/LECTURAS_TIPOLOGIAS_TEXTUALES.json)
si no hay una copia. Ambos archivos se excluyen de Git y de la imagen.
También puedes colocar una copia en
`services/api/datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json`. Para actualizarla
usa `.\Preparar.ps1 -ActualizarCatalogo` y vuelve a ejecutar la importación.

La base de datos escucha en `127.0.0.1:55432` y la API en
`http://127.0.0.1:5180`. Comprueba [salud](http://127.0.0.1:5180/salud)
y [OpenAPI](http://127.0.0.1:5180/openapi/v1.json). Para detener el
entorno usa `docker compose down`. El volumen conserva los datos.
En los siguientes arranques basta con `docker compose up -d` si el
código, el contenido y el esquema no han cambiado. Conserva `.env`
mientras uses el mismo volumen.

## Actualizar una instalación de la versión anterior

Desde `services/api`, conserva el archivo `.env`, el catálogo y el volumen
existentes. Aplica las migraciones con la nueva imagen antes de abrir Godot.

```powershell
docker compose up -d --wait postgres
docker compose build api
docker compose run --rm api migrar
docker compose up -d api
```

## Verificación con F5

Abre `apps/estudiante/project.godot` con Godot 4.8. El cliente usa
`http://127.0.0.1:5180/api` por defecto. Para otro entorno, define
`$env:EVA_API_URL` con la URL completa, incluido `/api`, antes de
iniciar el editor. También admite el ajuste de proyecto `archivo/api_url`.
La variable de entorno tiene prioridad.

1. Pulsa F5. Usa `alumno10` o `alumno11`, también válidos con el sufijo
   `@test.com`. Sus claves son `ALUMNO10_PASSWORD` y `ALUMNO11_PASSWORD`
   de `.env`. El acceso de desarrollo se ofrece únicamente en Development.
2. Elige personaje y completa la encuesta si están pendientes. Debes
   llegar al vestíbulo. Con WASD o las flechas, ve al oeste del patio y
   pulsa E en la puerta de Lecturas.
3. Con una cuenta nueva, prueba primero la mesa de la derecha. Las preguntas
   siguen bloqueadas. Pulsa E frente al atril del centro, cambia de página
   y cierra el juego con F8. Vuelve a ingresar y abre el libro para recuperar
   la página en el mismo dispositivo.
4. Pulsa **Terminé de leer**. Al volver a la sala, camina hasta la mesa de
   análisis. Puedes reiniciar antes de llegar. El vestíbulo debe indicar
   **Continuar actividades** y permitirte ir directamente a la mesa.
5. Pulsa E en la mesa. Confirma dos respuestas, pide una pista en la
   tercera pregunta y reinicia. Regresa a la mesa y verifica que se
   mantienen la pregunta y la pista. Los errores admiten una corrección.
6. Termina las seis preguntas, revisa el resumen y vuelve a la biblioteca.
   Reinicia y comprueba que puedes seguir caminando. Consulta el resultado
   desde **Ver mi perfil lector** en el tutor.
7. Vuelve al atril y abre **Actividades**. Confirma la primera respuesta,
   reinicia y comprueba que la práctica continúa en la segunda pregunta.
   El perfil del diagnóstico debe conservar los mismos resultados.
8. Para simular una interrupción, ejecuta `docker compose stop api` antes
   de confirmar la lectura o una respuesta. Espera el aviso, ejecuta
   `docker compose start api` y vuelve a intentarlo. Si recreas el
   contenedor, vuelve a iniciar sesión para obtener un token nuevo.

## Importación y reglas

El comando `importar` procesa exclusivamente la lectura 20. Conserva cinco
párrafos y la referencia final en campos separados. Convierte `activites`
en preguntas y presenta el nivel `Critico` como «Crítico». Cada revisión
se identifica con el ID de origen y el SHA-256 del contenido de esa
lectura y su banco. Una importación idéntica no crea otra revisión.
Una revisión nueva conserva las sesiones en curso vinculadas a su versión.

Las 12 preguntas tienen cuatro opciones cada una. La práctica del atril
usa los ítems 1, 5 y 9. El diagnóstico inicial usa dos rondas en orden
literal, inferencial y crítico, con los ítems 2, 6, 10, 3, 7 y 11.
Cada estudiante tiene un único diagnóstico, incluso si se publica otra
revisión del texto. Las sesiones de práctica siguen siendo independientes
por estudiante y versión. Las asignaciones se guardan al crear cada sesión.

La migración `DiagnosticoInicial` identifica como práctica las sesiones que
ya existían. Para verificar la separación ejecuta las pruebas de integración
de esta guía. Comprueban dos aperturas simultáneas, la reanudación con otro
cliente y el aislamiento entre las dos cuentas y ambos tipos de sesión.

Para verificar la importación puedes repetir el comando y consultar las
cantidades. Con una versión deben aparecer 1, 12 y 48.

```powershell
docker compose run --rm api importar /datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json
docker compose exec -T postgres psql -U archivo -d archivo -c "SELECT (SELECT count(*) FROM lecturas) lecturas, (SELECT count(*) FROM preguntas) preguntas, (SELECT count(*) FROM opciones) opciones"
```

## API

ASP.NET Core emite tokens Bearer protegidos mediante Data Protection. El
cliente conserva el token en memoria. Salvo el acceso de desarrollo, las
rutas de la tabla requieren `Authorization: Bearer <token>`. La identidad
se obtiene del token y cada consulta de sesión incluye al propietario.

| Método y ruta | Operación |
| --- | --- |
| `POST /api/acceso` | Autenticar con `usuario` y `clave` |
| `GET /api/yo` | Consultar el identificador del estudiante autenticado |
| `POST /api/diagnostico` | Crear o recuperar el diagnóstico inicial, incluso si terminó |
| `GET /api/diagnostico` | Consultar el diagnóstico propio sin crearlo |
| `PUT /api/sesiones/{id}/lectura-finalizada` | Confirmar la lectura del diagnóstico propio sin duplicar el avance |
| `GET /api/perfil-lector` | Consultar el perfil propio, parcial o terminado, con 404 si aún no se inició |
| `POST /api/sesiones/{id}/ayudas` | Pedir una pista para la pregunta actual mediante `preguntaId` |
| `GET /api/lecturas/20` | Consultar la última revisión sin claves de respuesta |
| `POST /api/lecturas/20/sesion` | Iniciar o recuperar lectura, pendientes y recibos |
| `GET /api/lecturas/20/sesion` | Consultar la sesión activa, con 404 si no hay ninguna |
| `GET /api/sesiones/{id}` | Consultar una sesión propia, incluso terminada |
| `POST /api/sesiones/{id}/respuestas` | Confirmar `envioId` (UUID), `preguntaId` de origen y `codigo` de opción e `intento` opcional |

La respuesta se confirma en una transacción de PostgreSQL que bloquea
la fila de la sesión. Un reintento idéntico devuelve el recibo guardado.
Reutilizar el identificador con otros datos o repetir el mismo intento con
otro identificador devuelve 409. Una opción ajena devuelve 400. Una sesión
ajena se trata como inexistente (404).

## Fases del diagnóstico

Consultar el estado desde el vestíbulo con `GET /api/diagnostico` devuelve
404 si todavía no hay sesión. Solo se crea al abrir el atril con
`POST /api/diagnostico`. El campo `fase` se calcula en el dominio.

- `Lectura` entrega el documento con la lista de preguntas pendientes vacía.
  En esta fase, pedir pistas o enviar respuestas devuelve 409.
- `Actividades` comienza al confirmar la lectura. Repetir la confirmación
  conserva la primera fecha. La mesa recupera los ítems pendientes y sus
  respuestas guardadas mediante la misma consulta del diagnóstico.
- `Completado` conserva el perfil y permite acceder a la práctica del atril.

La migración `FaseLectura` usa la fecha de la primera respuesta como referencia
para los diagnósticos anteriores. Las sesiones vacías conservan la lectura
pendiente. En la práctica, `fase` queda en `null` y los tres ítems siguen
disponibles. La prueba de migración cubre estos estados en un esquema aislado.

## Evidencias del diagnóstico

La API devuelve el perfil en el diagnóstico y lo expone al futuro motor de
adaptación mediante `Recorrido.PerfilLector`. PostgreSQL guarda una fila de
`perfil_lector` por sesión diagnóstica y dimensión. La respuesta, el avance
y los contadores se confirman en la misma transacción.

- El intento 1 es el predeterminado. Cada ítem cuenta una vez en
  `respondidos` y solo la primera respuesta cuenta para `aciertos`.
- Una pista solicitada antes de confirmar queda vinculada al ítem y se
  recupera al reabrirlo. Consultar el texto forma parte de la actividad.
  `conAyuda` cuenta ítems con pista y `aciertosSinAyuda` permite distinguir
  el rendimiento autónomo.
- Tras un error se puede corregir una vez el último ítem respondido con
  `intento: 2` y otro UUID. Se guardan `reintentos` y `aciertosEnReintento`.
  El reenvío del mismo UUID por un corte de red mantiene los contadores.
- Como criterio provisional, `faltaEvidencia` sigue activo mientras haya
  menos de dos primeras respuestas sin ayuda en la dimensión. Puede quedar
  activo al completar los seis ítems. Los resultados describen lo observado
  y no asignan un nivel de dominio.
- Las respuestas del atril pertenecen a sesiones de tipo `Practica` y se
  mantienen fuera del diagnóstico. El acceso al perfil usa la identidad
  autenticada, sin aceptar un identificador de estudiante del cliente.

## Pruebas y desarrollo

```powershell
docker compose --profile pruebas run --rm --build pruebas
```

Las pruebas unitarias verifican el orden, las opciones y los reintentos.
La integración crea un esquema temporal en el PostgreSQL de Compose, aplica
la migración, importa dos veces, contrasta los datos con la fuente, prueba
dos cuentas y envíos concurrentes y elimina solo ese esquema al terminar.
Sin `EVA_TEST_POSTGRES` la ejecución local de `dotnet test` omite la prueba
de integración. Compose entrega esa variable al contenedor de pruebas.

Con el SDK de .NET 10 local, para comprobar las migraciones desde
`services/api` usa los siguientes comandos.

```powershell
dotnet tool restore
dotnet build Archivo.slnx
dotnet ef migrations has-pending-model-changes --project Infrastructure --startup-project Api
```

El dominio define el contenido y la evaluación. Application transforma la
fuente y construye las respuestas públicas. Infrastructure implementa los
repositorios y las migraciones con EF Core y Npgsql. Api configura los
endpoints, la autenticación y la inyección de dependencias.
