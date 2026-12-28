using Archivo.Application.Adaptacion;
using Archivo.Domain.Adaptacion;
using Archivo.Domain.Evaluacion;
using Microsoft.EntityFrameworkCore;

namespace Archivo.Infrastructure;

public sealed class Recomendaciones(ArchivoDb db, AsignarPractica asignar, CatalogoPracticas catalogo)
    : IRecomendaciones
{
    public async Task<Decision?> ObtenerOCrear(string estudiante, CancellationToken ct)
    {
        await using var transaccion = await db.Database.BeginTransactionAsync(ct);
        var diagnostico = await BloquearDiagnostico(estudiante, ct);
        if (diagnostico == null)
            return null;

        // También cubre diagnósticos finalizados antes de instalar el motor.
        var decision = await db.Decisiones.Include(d => d.Practica!).ThenInclude(p => p.Lectura)
            .SingleOrDefaultAsync(d => d.DiagnosticoId == diagnostico.Id && d.Vigente, ct);
        // Una asignación pendiente es estable. Solo una espera por contenido admite otra búsqueda.
        if (decision?.SesionId == null)
            decision = await Guardar(diagnostico, decision, ct);
        await transaccion.CommitAsync(ct);
        return decision;
    }

    // El repositorio mantiene el bloqueo de la sesión recién completada hasta confirmar la transacción.
    internal async Task AlCompletar(Sesion sesion, CancellationToken ct)
    {
        if (sesion.Tipo == TipoSesion.Diagnostico)
        {
            await Guardar(sesion, null, ct);
            return;
        }

        var diagnostico = await BloquearDiagnostico(sesion.EstudianteId, ct)
            ?? throw new InvalidOperationException("Falta el diagnóstico de la práctica asignada.");
        var previa = await db.Decisiones.SingleAsync(d => d.DiagnosticoId == diagnostico.Id &&
            d.Vigente && d.SesionId == sesion.Id, ct);
        await Guardar(diagnostico, previa, ct);
    }

    private Task<Sesion?> BloquearDiagnostico(string estudiante, CancellationToken ct) =>
        db.Sesiones.FromSql($"""
            SELECT * FROM sesiones WHERE "EstudianteId" = {estudiante}
            AND "Tipo" = 'Diagnostico' AND "TerminadaEn" IS NOT NULL FOR UPDATE
            """).Include(s => s.Perfil).AsSplitQuery().SingleOrDefaultAsync(ct);

    private async Task<Decision> Guardar(Sesion diagnostico, Decision? previa, CancellationToken ct)
    {
        var anterior = previa?.ObjetivoDePractica();
        var versiones = catalogo.Versiones;
        var lecturas = await db.Lecturas.Where(l => versiones.Contains(l.Version))
            .Include(l => l.Preguntas).ToListAsync(ct);
        var historial = anterior.HasValue ? await Historial(diagnostico.EstudianteId, ct) : [];
        var decision = asignar.Resolver(diagnostico, anterior, historial, lecturas);
        if (anterior is { Dificultad: 2 } objetivo &&
            historial.Any(r => r.Objetivo == objetivo && r.Correcta && !r.UsoAyuda) &&
            !await db.Decisiones.AnyAsync(d => d.DiagnosticoId == diagnostico.Id && d.Regla == Regla.CasoIntegrado, ct))
        {
            var caso = await db.Lecturas.Include(l => l.Preguntas).Where(l => l.OrigenId == CasoClima.Id)
                .OrderByDescending(l => l.ImportadaEn).FirstOrDefaultAsync(ct);
            if (caso != null)
            {
                var plan = new Plan(objetivo, null, Regla.CasoIntegrado,
                    "Ya aplicaste la estrategia sin ayuda en el nivel 2. Ahora compara dos fuentes.", decision.Evidencia);
                decision = Decision.Crear(diagnostico, plan, Sesion.AbrirCaso(diagnostico.EstudianteId, caso));
            }
        }
        if (previa != null)
        {
            if (previa.SesionId == null && decision.SesionId == null)
                return previa;
            previa.Archivar();
            await db.SaveChangesAsync(ct);
        }
        db.Decisiones.Add(decision);
        await db.SaveChangesAsync(ct);
        return decision;
    }

    private async Task<List<IntentoPractica>> Historial(string estudiante, CancellationToken ct)
    {
        var filas = await (
            from s in db.Sesiones
            where s.EstudianteId == estudiante && s.Tipo != TipoSesion.Diagnostico && s.Lectura.OrigenId != CasoClima.Id
            from a in s.Asignaciones
            from r in a.Intentos
            where r.Intento == 1
            join d in db.Decisiones on s.Id equals d.SesionId into decisiones
            from d in decisiones.DefaultIfEmpty()
            select new
            {
                Item = new Item(s.Lectura.OrigenId, a.Pregunta.OrigenId),
                s.Lectura.Version, s.Tipo,
                Habilidad = (Habilidad?)d.Habilidad, Dificultad = (int?)d.Dificultad,
                r.EnvioId, r.RespondidaEn, r.Intento, Asistida = r.UsoAyuda || a.Tarea == Tarea.Guiada, r.Correcta
            }).ToListAsync(ct);

        var historial = new List<IntentoPractica>();
        foreach (var fila in filas)
        {
            var objetivo = fila.Tipo == TipoSesion.Practica
                ? CatalogoPracticas.ClasificarPracticaLibre(fila.Version, fila.Item)
                : new Objetivo(fila.Habilidad!.Value, fila.Dificultad!.Value);
            if (objetivo.HasValue)
                historial.Add(new(fila.Item, objetivo.Value, fila.EnvioId, fila.RespondidaEn,
                    fila.Intento, fila.Asistida, fila.Correcta));
        }
        return historial;
    }
}
