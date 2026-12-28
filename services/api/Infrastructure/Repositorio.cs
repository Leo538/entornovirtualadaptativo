using Archivo.Application;
using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Archivo.Infrastructure;

public sealed class Repositorio(ArchivoDb db, Recomendaciones recomendaciones) : IContenidos, ISesiones
{
    public Task<Lectura?> Buscar(int origenId, CancellationToken ct) =>
        db.Lecturas.Include(l => l.Preguntas).ThenInclude(p => p.Opciones).AsSplitQuery()
            .Where(l => l.OrigenId == origenId).OrderByDescending(l => l.ImportadaEn).FirstOrDefaultAsync(ct);

    public async Task<bool> Importar(Lectura lectura, CancellationToken ct)
    {
        if (await db.Lecturas.AnyAsync(l => l.OrigenId == lectura.OrigenId && l.Version == lectura.Version, ct))
            return false;

        db.Lecturas.Add(lectura);
        try
        {
            await db.SaveChangesAsync(ct);
            return true;
        }
        catch (DbUpdateException ex) when (Duplicado(ex, "IX_lecturas_OrigenId_Version"))
        {
            db.ChangeTracker.Clear();
            return false;
        }
    }

    private IQueryable<Sesion> DelEstudiante(string estudiante) =>
        db.Sesiones.Where(s => s.EstudianteId == estudiante)
            .Include(s => s.Lectura)
            .Include(s => s.Perfil)
            .Include(s => s.Asignaciones).ThenInclude(a => a.Intentos)
            .Include(s => s.Asignaciones).ThenInclude(a => a.Pregunta).ThenInclude(p => p.Opciones)
            .AsSplitQuery();

    public Task<Sesion?> Buscar(string estudiante, Guid id, CancellationToken ct) =>
        DelEstudiante(estudiante).SingleOrDefaultAsync(s => s.Id == id, ct);

    public Task<Sesion?> Activa(string estudiante, int lecturaId, CancellationToken ct) =>
        DelEstudiante(estudiante)
            .Where(s => s.Tipo == TipoSesion.Practica && s.Lectura.OrigenId == lecturaId && s.TerminadaEn == null)
            .OrderByDescending(s => s.IniciadaEn).FirstOrDefaultAsync(ct);

    public Task<Sesion?> Diagnostico(string estudiante, CancellationToken ct) =>
        DelEstudiante(estudiante).SingleOrDefaultAsync(s => s.Tipo == TipoSesion.Diagnostico, ct);

    public async Task<Sesion> ObtenerOCrear(string estudiante, Lectura lectura, TipoSesion tipo, CancellationToken ct, bool entradaBreve = false)
    {
        var existentes = DelEstudiante(estudiante).Where(s => s.Tipo == tipo);
        if (tipo == TipoSesion.Practica)
            existentes = existentes.Where(s => s.LecturaId == lectura.Id);
        var previa = await existentes.SingleOrDefaultAsync(ct);
        if (previa != null)
            return previa;

        var sesion = Sesion.Iniciar(estudiante, lectura, tipo, entradaBreve);
        db.Sesiones.Add(sesion);
        try
        {
            await db.SaveChangesAsync(ct);
            return sesion;
        }
        catch (DbUpdateException ex) when (Duplicado(ex, "IX_sesiones_EstudianteId_LecturaId")
            || Duplicado(ex, "IX_sesiones_EstudianteId"))
        {
            // Dos aperturas simultáneas deben devolver las mismas asignaciones.
            db.ChangeTracker.Clear();
            return await existentes.SingleAsync(ct);
        }
    }

    public Task<Sesion?> FinalizarLectura(string estudiante, Guid id, CancellationToken ct) =>
        Modificar(estudiante, id, sesion =>
        {
            sesion.FinalizarLectura();
            return sesion;
        }, ct);

    public Task<Respuesta?> Responder(string estudiante, Guid id, EnvioDto envio, CancellationToken ct) =>
        Modificar(estudiante, id, s => s.Responder(envio.EnvioId, envio.PreguntaId, envio.Codigo, envio.Intento, envio.Fragmentos), ct);

    public Task<Asignacion?> PedirAyuda(string estudiante, Guid id, int preguntaId, CancellationToken ct) =>
        Modificar(estudiante, id, s => s.PedirAyuda(preguntaId), ct);

    private async Task<T?> Modificar<T>(string estudiante, Guid id, Func<Sesion, T> accion, CancellationToken ct)
        where T : class
    {
        await using var transaccion = await db.Database.BeginTransactionAsync(ct);
        // Serializar solo los envíos de esta sesión para que un reintento vea el recibo confirmado.
        var propia = await db.Sesiones.FromSql(
            $"""SELECT * FROM sesiones WHERE "Id" = {id} AND "EstudianteId" = {estudiante} FOR UPDATE""")
            .SingleOrDefaultAsync(ct);
        if (propia == null)
            return null;

        var sesion = await DelEstudiante(estudiante).SingleAsync(s => s.Id == id, ct);
        var pendiente = sesion.TerminadaEn == null;
        var resultado = accion(sesion);
        await db.SaveChangesAsync(ct);
        // El recibo final y la siguiente asignación se confirman juntos, una sola vez.
        if (pendiente && sesion.TerminadaEn.HasValue && sesion.Tipo != TipoSesion.Practica)
            await recomendaciones.AlCompletar(sesion, ct);
        await transaccion.CommitAsync(ct);
        return resultado;
    }

    private static bool Duplicado(DbUpdateException ex, string indice) =>
        ex.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation } pg
        && pg.ConstraintName == indice;
}
