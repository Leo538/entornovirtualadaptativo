using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;

namespace Archivo.Application.Adaptacion;

public sealed class AsignarPractica(MotorRecomendacion motor, CatalogoPracticas catalogo)
{
    public Decision Resolver(Sesion diagnostico, Objetivo? anterior, IEnumerable<IntentoPractica> historial,
        IReadOnlyList<Lectura> lecturas)
    {
        var disponibles = catalogo.Disponibles(lecturas);
        var plan = anterior.HasValue
            ? motor.Siguiente(anterior.Value, historial, disponibles)
            : motor.Inicial(diagnostico.Perfil.Select(Observacion.De).ToArray(), disponibles);
        Sesion? practica = null;
        if (plan.Actividad is { } elegida)
        {
            var lectura = lecturas.Single(l => l.OrigenId == elegida.Item.Lectura);
            practica = Sesion.Recomendar(diagnostico.EstudianteId, lectura, elegida.Item.Pregunta);
        }
        return Decision.Crear(diagnostico, plan, practica);
    }
}
