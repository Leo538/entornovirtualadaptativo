using Archivo.Domain.Contenido;

namespace Archivo.Domain.Adaptacion;

public sealed class MotorRecomendacion
{
    private readonly CriteriosPiloto criterios;

    public MotorRecomendacion(CriteriosPiloto criterios)
    {
        criterios.Validar();
        this.criterios = criterios;
    }

    public Plan Inicial(Observacion[] perfil, IEnumerable<Actividad> disponibles)
    {
        // Un resultado bajo comprobado tiene prioridad. Una dimensión sin datos no equivale a un cero.
        int Prioridad(Observacion d) => d.FaltaEvidencia ? 1 : d.Porcentaje < criterios.UmbralMantener ? 0 : 2;
        var elegida = perfil.OrderBy(Prioridad)
            .ThenBy(d => d.FaltaEvidencia ? d.SinAyuda : d.Porcentaje)
            .ThenBy(d => d.Dimension).First();
        var (regla, motivo) = Prioridad(elegida) switch
        {
            0 => (Regla.ApoyoInicial, "Empezaremos por la dimensión con menos aciertos sin ayuda."),
            1 => (Regla.ExplorarDimension, "Faltan respuestas sin ayuda para conocer tu punto de partida."),
            _ => (Regla.Entrada, "Empezaremos por la dimensión con mayor margen de práctica.")
        };
        var habilidad = elegida.Dimension switch
        {
            Nivel.Literal => Habilidad.LocalizarDatos,
            Nivel.Inferencial => Habilidad.InferirSignificado,
            Nivel.Critico => Habilidad.EvaluarFuncion,
            _ => throw new ArgumentOutOfRangeException(nameof(perfil))
        };
        var objetivo = new Objetivo(habilidad, 1);
        var actividad = disponibles.Where(a => a.Uso == UsoActividad.Entrada && a.Objetivo == objetivo
                && a.Prerrequisitos.Length == 0)
            .OrderBy(a => a.Item.Lectura).ThenBy(a => a.Item.Pregunta).FirstOrDefault();
        if (actividad == null)
            motivo += " No hay una actividad de entrada disponible para esta habilidad.";
        return new(objetivo, actividad, regla, motivo, new(criterios, perfil, []));
    }

    public Plan Siguiente(Objetivo actual, IEnumerable<IntentoPractica> historial,
        IEnumerable<Actividad> disponibles)
    {
        // Se deduplica por origen antes de excluir ayudas, incluso si cambió la versión del texto.
        var primeros = historial.Where(r => r.Intento == 1).OrderBy(r => r.Fecha).ThenBy(r => r.EnvioId)
            .DistinctBy(r => r.Item).ToArray();
        var muestras = new Dictionary<Objetivo, Muestra>();
        Muestra Medir(Objetivo objetivo)
        {
            if (!muestras.TryGetValue(objetivo, out var muestra))
            {
                muestra = new(objetivo, primeros.Where(r => r.Objetivo == objetivo && !r.UsoAyuda).ToArray());
                muestras.Add(objetivo, muestra);
            }
            return muestra;
        }

        var baseActual = Medir(actual);
        var (regla, motivo) = Evaluar(baseActual);
        var destino = regla == Regla.Avanzar ? actual with { Dificultad = actual.Dificultad + 1 } : actual;
        var vistos = primeros.Select(r => r.Item).ToHashSet();
        var lecturas = baseActual.Respuestas.Select(r => r.Item.Lectura).ToHashSet();
        var candidatas = disponibles.Where(a => a.Objetivo == destino && !vistos.Contains(a.Item)
                && (a.Uso == UsoActividad.Refuerzo) == (regla == Regla.Refuerzo))
            .OrderBy(a => lecturas.Contains(a.Item.Lectura))
            .ThenBy(a => a.Item.Lectura).ThenBy(a => a.Item.Pregunta).ToArray();
        var actividad = candidatas.FirstOrDefault(a => a.Prerrequisitos.All(p => criterios.Cumplido(Medir(p))));
        if (actividad == null)
            motivo += candidatas.Length > 0
                ? " Aún faltan requisitos para las actividades disponibles."
                : regla == Regla.Avanzar ? " No hay actividades disponibles del nivel siguiente."
                : regla == Regla.Refuerzo ? " No hay más actividades de refuerzo para esta habilidad."
                : " No hay más actividades disponibles para esta habilidad en tu nivel.";
        if (actividad == null && regla == Regla.Avanzar)
            return new(actual, null, Regla.AvancePendiente, motivo, new(criterios, [], muestras.Values.ToArray()));
        return new(destino, actividad, regla, motivo, new(criterios, [], muestras.Values.ToArray()));
    }

    private (Regla, string) Evaluar(Muestra muestra)
    {
        if (!criterios.Suficiente(muestra))
            return (Regla.PracticaAdicional, "Hace falta más práctica con preguntas y lecturas distintas.");
        if (muestra.Porcentaje < criterios.UmbralMantener)
            return (Regla.Refuerzo, "Conviene reforzar esta habilidad antes de subir la dificultad.");
        if (muestra.Porcentaje < criterios.UmbralAvanzar)
            return (Regla.Mantener, "Continúa practicando esta habilidad en el mismo nivel.");
        return (Regla.Avanzar, "Alcanzaste el umbral para buscar una práctica de mayor dificultad.");
    }
}
