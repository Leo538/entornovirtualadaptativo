# Entorno Virtual Adaptativo

## Objetivo

Desarrollar un entorno virtual que adapte progresivamente las lecturas y las
actividades al desempeño de los estudiantes de Ingeniería de Software de la UTA
para apoyar la comprensión lectora literal, inferencial y crítica.

La primera práctica y la práctica libre usan el banco de «Otavalo,
una joya para visitar». Godot recupera desde ASP.NET Core y PostgreSQL
las preguntas asignadas, las respuestas y el perfil lector de cada cuenta.
La bitácora muestra la tarea y la sala elegidas por el motor entre diez lecturas aprobadas.
Las secciones de alcance y arquitectura describen también los incrementos
previstos.

Consulta la [guía local de la API](services/api/README.md) para preparar
las cuentas, importar el banco y ejecutar las pruebas con Docker Compose.

## Alcance general

### Experiencia del estudiante

El estudiante elige su avatar y entra en la biblioteca. La primera tarea
de Lecturas aporta evidencia al perfil. El pretest y el postest oficiales
se aplican en papel. La encuesta y la entrevista de investigación se
realizan fuera del juego.

El estudiante recorrerá una biblioteca 2D con objetos interactivos y una
estética de *pixel art* en tonos cálidos. En las actividades podrá marcar
evidencias en el texto, relacionar fragmentos y justificar sus decisiones
mediante respuestas abiertas.

### Gestión docente

El docente podrá cargar, editar, previsualizar y publicar lecturas, escenarios
y actividades. También podrá revisar los intentos y las justificaciones de los
estudiantes. El tutor proporcionará los materiales definitivos.

En una etapa posterior, la IA generativa ayudará al docente a preparar borradores
de materiales que podrá revisar antes de publicarlos.

### Evaluación y adaptación

La API registra las evidencias, los intentos, las pistas y las decisiones de
adaptación. El perfil orienta la recomendación. Para cambiar de
dificultad, el servidor considera las primeras respuestas sin ayuda a ítems
distintos de la misma habilidad y dificultad. La [guía del piloto](services/api/README.md#motor-de-recomendación)
describe la selección del material, las reglas y sus parámetros.

## Arquitectura prevista

### Tecnologías y estructura del repositorio

- **`apps/estudiante`** alojará el entorno en Godot 4 con GDScript, el
  renderizador Compatibility y exportación web. El código se organizará por
  funciones, como biblioteca, ingreso, lectura y actividades. Las escenas
  reutilizables, el acceso a la API y los recursos gráficos se mantendrán
  separados.
- **`apps/administracion`** alojará el panel docente en Angular 22 y TypeScript
  con componentes *standalone*. Cada función del panel concentrará sus llamadas
  HTTP en sus propios servicios.
- **`services/api`** alojará una API REST con ASP.NET Core sobre .NET 10 LTS y
  documentación OpenAPI. Será un monolito modular con módulos de contenido,
  evaluación y adaptación. Los tres compartirán una base de datos PostgreSQL
  a la que accederán mediante EF Core y Npgsql.
- **`docs`** reunirá las decisiones técnicas y los diagramas cuando se necesiten.

Se prevé servir los tres componentes bajo un único dominio. La ruta `/` dará
acceso al entorno del estudiante, `/admin/` al panel docente y `/api/` a la API.
El proveedor de alojamiento se definirá más adelante.

### Capas y dependencias de la API

| Capa | Responsabilidad y dependencias |
| --- | --- |
| `Domain` | Contendrá las entidades, los criterios de evaluación y las reglas de negocio. Será independiente de HTTP, Entity Framework, PostgreSQL y OpenAI. |
| `Application` | Dependerá de `Domain` y declarará las interfaces externas que necesite. Coordinará casos de uso como publicar una actividad, registrar un intento, actualizar el perfil y asignar el siguiente contenido. |
| `Infrastructure` | Implementará las interfaces de `Application` para la persistencia y las integraciones externas, incluida la IA cuando se incorpore. También gestionará las migraciones. |
| `Api` | Expondrá los endpoints, recibirá y devolverá objetos de transferencia de datos (DTO) e invocará los casos de uso de `Application`. Configurará la autenticación y registrará las dependencias de `Infrastructure`. |

### Ejemplo de procesamiento de una respuesta

En una actividad, el estudiante deberá seleccionar los fragmentos que respaldan
una afirmación y justificar su elección.

1. Godot enviará a la API los fragmentos elegidos y la justificación.
2. La API registrará el intento. Para evaluar la parte verificable, comparará
   la selección con las evidencias definidas para la actividad. La justificación
   quedará disponible para la revisión docente.
3. El servidor aplicará una regla de adaptación. Por ejemplo, si falta una
   evidencia necesaria, devolverá una pista para orientar la relectura. Si la
   selección cumple el criterio, devolverá la siguiente actividad.
4. Godot mostrará la pista o abrirá la actividad indicada por el servidor.
   Desde el panel de Angular, el docente podrá consultar el resultado, los
   fragmentos seleccionados y la justificación.

## Prácticas de implementación

- Usar nombres descriptivos, funciones con una sola responsabilidad y módulos
  que puedan probarse por separado.
- Aplicar la inyección de dependencias y usar DTO en los límites de la API.
  Introducir interfaces cuando exista una dependencia externa o una variación
  real. Usar el patrón *Strategy* cuando haya varios tipos de evaluación con
  lógica distinta.
- Cubrir las reglas de evaluación y adaptación con pruebas unitarias. Verificar
  los endpoints y la persistencia con pruebas de integración.
- Mantener las credenciales fuera de Git y documentar la configuración con
  valores de ejemplo al incorporar cada proyecto.
- Hacer un commit por cada cambio comprobable y documentar en cada incremento
  cómo verificar el recorrido implementado.

## Recorrido implementado

1. [Prepara la API y PostgreSQL](services/api/README.md). Abre
   `apps/estudiante/project.godot` con Godot 4.8 y pulsa F5.
2. Inicia sesión con una de las dos cuentas locales. En el primer ingreso
   elige un personaje si todavía no tienes uno.
3. En el vestíbulo, sigue la indicación hacia **Lecturas**, al oeste del
   patio. Camina con WASD o las flechas y pulsa E junto a la puerta.
4. Acércate al atril central y pulsa E. Lee «Otavalo, una joya para visitar»
   a tu ritmo. **Volver a la sala** cierra el libro sin confirmar la lectura.
   **Terminé de leer** guarda la fase y habilita la mesa de análisis.
5. Pulsa E en la mesa derecha. Selecciona una opción, pulsa **Consultar texto**
   y **Volver a la tarea**. Comprueba que la opción sigue marcada. Puedes
   pedir una pista antes de confirmar. Su uso queda registrado.
6. Confirma la respuesta, revisa el resultado y vuelve al vestíbulo por la
   salida sur. La primera observación deja evidencia insuficiente.
7. En el vestíbulo, acércate al círculo junto a la **Bitácora**, a la derecha
   de la entrada. Pulsa E para consultar el destino, la tarea, el motivo
   y la ayuda. **Iniciar** y **Continuar** te llevan al punto correspondiente.
   En Lecturas pulsa E en el atril o la mesa.
8. También puedes ir a pie por la puerta iluminada. En **Lecturas**, al
   oeste, consulta al tutor junto al archivo. En el **Taller de lectura**, al
   norte, abre la mesa central. En «Los colores en la física» selecciona
   un párrafo y pide una pista al tutor si la necesitas. Después localiza
   otro dato sin ayuda.
9. En **Casos integrados**, al este, consulta las fuentes A y B. Recupera
   un dato, relaciona indicios y justifica tu conclusión con un fragmento
   de cada texto. Tras completar la tarea consulta la nueva decisión en
   la bitácora. Si la asignación está en otra sala o se agota el catálogo,
   el atril de Lecturas permite abrir la práctica libre.

Para reproducir las tres rutas con F5, sigue la [prueba con dos perfiles
y una base aislada](services/api/README.md#comprobar-dos-perfiles-con-f5).

### Al volver a ingresar

El vestíbulo muestra **Continuar lectura** si falta confirmar el libro o
**Continuar actividades** si ya puedes ir a la mesa. La API conserva las
asignaciones, las respuestas y el perfil. Los diagnósticos completados
permiten entrar directamente al vestíbulo sin repetir el cuestionario.

La última página de la primera práctica se recuerda en el dispositivo por cuenta
y sesión, junto con las marcas del libro. El avatar se guarda localmente. PostgreSQL conserva la práctica pendiente. Al volver,
consulta la bitácora para abrir el libro o continuar en la pregunta asignada.
El panel docente queda para un incremento posterior.

## Pruebas de Godot sin conexión

Con Godot 4.8 disponible como `godot` en el PATH, ejecuta desde la raíz
del repositorio los siguientes comandos.

```powershell
godot --headless --path apps/estudiante --import
godot --headless --path apps/estudiante --script res://pruebas/diagnostico.gd
godot --headless --path apps/estudiante --script res://pruebas/recorrido.gd
godot --headless --path apps/estudiante --script res://pruebas/recomendacion.gd
```

La prueba del diagnóstico simula la respuesta del servidor para comprobar
el ingreso al vestíbulo, el bloqueo de la mesa, la confirmación del libro,
la reanudación con pista, los reenvíos, la corrección y el resumen. La prueba
de recorrido cubre el ingreso y la navegación. La de recomendación comprueba
el tutor, la mesa, la recuperación tras un corte y la falta de contenido.
Las tres deben terminar con cero fallos. Para probar la persistencia real, sigue la [guía de integración con PostgreSQL](services/api/README.md).
