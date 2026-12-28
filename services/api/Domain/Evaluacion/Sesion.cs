using Archivo.Domain.Contenido;

namespace Archivo.Domain.Evaluacion;

public sealed class ConflictoDeSesion(string mensaje) : Exception(mensaje);
public sealed class RespuestaInvalida(string mensaje) : Exception(mensaje);

public enum TipoSesion { Practica, Diagnostico, Recomendada }
public enum FaseDiagnostico { Lectura, Actividades, Completado }

public sealed class Sesion
{
    public Guid Id { get; init; } = Guid.NewGuid();
    public TipoSesion Tipo { get; init; }
    public required string EstudianteId { get; init; }
    public Guid LecturaId { get; init; }
    public required Lectura Lectura { get; init; }
    public DateTimeOffset IniciadaEn { get; init; } = DateTimeOffset.UtcNow;
    public DateTimeOffset? LecturaFinalizadaEn { get; private set; }
    public FaseDiagnostico? Fase => Tipo == TipoSesion.Practica ? null
        : TerminadaEn.HasValue ? FaseDiagnostico.Completado
        : LecturaFinalizadaEn.HasValue ? FaseDiagnostico.Actividades : FaseDiagnostico.Lectura;
    public DateTimeOffset? TerminadaEn { get; private set; }
    public List<Asignacion> Asignaciones { get; init; } = [];
    public List<PerfilDimension> Perfil { get; init; } = [];

    public static Sesion Iniciar(string estudiante, Lectura lectura, TipoSesion tipo = TipoSesion.Practica)
    {
        var preguntas = tipo switch
        {
            TipoSesion.Diagnostico => lectura.SeleccionarDiagnostico(),
            TipoSesion.Practica => lectura.SeleccionarPreguntas(),
            _ => throw new ArgumentException("Una práctica recomendada requiere un ítem asignado.", nameof(tipo))
        };
        return new Sesion
        {
            Tipo = tipo,
            Perfil = tipo == TipoSesion.Diagnostico
                ? Enum.GetValues<Nivel>().Select(n => new PerfilDimension { Nivel = n }).ToList() : [],
            EstudianteId = estudiante,
            Lectura = lectura,
            LecturaId = lectura.Id,
            Asignaciones = preguntas.Select((pregunta, indice) =>
                new Asignacion { Pregunta = pregunta, PreguntaId = pregunta.Id, Orden = indice + 1 }).ToList()
        };
    }

    public static Sesion Recomendar(string estudiante, Lectura lectura, int preguntaId)
    {
        var pregunta = lectura.Preguntas.Single(p => p.OrigenId == preguntaId);
        return new Sesion
        {
            Tipo = TipoSesion.Recomendada,
            EstudianteId = estudiante,
            Lectura = lectura,
            LecturaId = lectura.Id,
            Asignaciones = [new Asignacion { Pregunta = pregunta, PreguntaId = pregunta.Id, Orden = 1 }]
        };
    }

    public void FinalizarLectura()
    {
        if (Tipo == TipoSesion.Practica)
            throw new ConflictoDeSesion("La práctica libre no necesita confirmar la lectura.");
        LecturaFinalizadaEn ??= DateTimeOffset.UtcNow;
    }

    private void VerificarLectura()
    {
        if (Fase == FaseDiagnostico.Lectura)
            throw new ConflictoDeSesion("Confirma que terminaste de leer antes de iniciar las preguntas.");
    }

    public Asignacion PedirAyuda(int preguntaId)
    {
        VerificarLectura();
        var actual = Pendiente();
        if (Tipo == TipoSesion.Practica || actual == null || actual.Pregunta.OrigenId != preguntaId)
            throw new ConflictoDeSesion("Solo puedes pedir ayuda para la pregunta actual.");

        actual.AyudaSolicitadaEn ??= DateTimeOffset.UtcNow;
        return actual;
    }

    public Respuesta Responder(Guid envioId, int preguntaId, string codigo, int intento = 1)
    {
        VerificarLectura();
        if (envioId == Guid.Empty || preguntaId <= 0 || string.IsNullOrWhiteSpace(codigo) || intento is < 1 or > 2)
            throw new RespuestaInvalida("Revisa el identificador del envío, la pregunta, la opción y el intento.");

        // Un reenvío de red recupera el mismo recibo, incluso después de terminar.
        var anterior = Asignaciones.SelectMany(a => a.Intentos).SingleOrDefault(r => r.EnvioId == envioId);
        if (anterior != null)
        {
            if (anterior.Codigo != codigo || anterior.Intento != intento ||
                !Asignaciones.Any(a => a.PreguntaId == anterior.PreguntaId && a.Pregunta.OrigenId == preguntaId))
                throw new ConflictoDeSesion("Ese envío ya se utilizó con otros datos.");
            return anterior;
        }

        var actual = intento == 1 ? Pendiente() : ParaReintento();
        if (actual == null || actual.Pregunta.OrigenId != preguntaId)
            throw new ConflictoDeSesion("La pregunta o el intento no corresponden al avance actual.");
        if (!actual.Pregunta.Opciones.Any(o => o.Codigo == codigo))
            throw new RespuestaInvalida("La opción no pertenece a esta pregunta.");

        var respuesta = new Respuesta
        {
            SesionId = Id,
            PreguntaId = actual.PreguntaId,
            EnvioId = envioId,
            Intento = intento,
            UsoAyuda = actual.AyudaSolicitadaEn.HasValue,
            Codigo = codigo,
            Correcta = codigo == actual.Pregunta.Clave,
            Justificacion = Tipo == TipoSesion.Diagnostico && intento == 1 && codigo != actual.Pregunta.Clave
                ? "Puedes volver a intentarlo o continuar. Tu primera respuesta ya está guardada."
                : actual.Pregunta.Justificacion
        };
        actual.Intentos.Add(respuesta);
        if (Tipo == TipoSesion.Diagnostico)
            Perfil.Single(d => d.Nivel == actual.Pregunta.Nivel).Registrar(respuesta);
        if (TerminadaEn == null && Pendiente() == null)
            TerminadaEn = respuesta.RespondidaEn;
        return respuesta;
    }

    private Asignacion? Pendiente() =>
        Asignaciones.Where(a => a.Intentos.Count == 0).MinBy(a => a.Orden);

    private Asignacion? ParaReintento()
    {
        if (Tipo != TipoSesion.Diagnostico)
            return null;
        // Una corrección opcional del último error, sin sustituir la evidencia inicial.
        var ultima = Asignaciones.Where(a => a.Intentos.Count > 0).MaxBy(a => a.Orden);
        return ultima?.Intentos is [{ Correcta: false }] ? ultima : null;
    }
}

public sealed class Asignacion
{
    public Guid SesionId { get; init; }
    public Guid PreguntaId { get; init; }
    public required Pregunta Pregunta { get; init; }
    public required int Orden { get; init; }
    public DateTimeOffset? AyudaSolicitadaEn { get; internal set; }
    public List<Respuesta> Intentos { get; init; } = [];
}

public sealed class Respuesta
{
    public Guid SesionId { get; init; }
    public Guid PreguntaId { get; init; }
    public required Guid EnvioId { get; init; }
    public required int Intento { get; init; }
    public bool UsoAyuda { get; init; }
    public required string Codigo { get; init; }
    public required bool Correcta { get; init; }
    public required string Justificacion { get; init; }
    public DateTimeOffset RespondidaEn { get; init; } = DateTimeOffset.UtcNow;
}
