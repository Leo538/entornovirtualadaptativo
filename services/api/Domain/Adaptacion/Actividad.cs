using Archivo.Domain.Contenido;

namespace Archivo.Domain.Adaptacion;

public enum Habilidad { LocalizarDatos, InferirSignificado, EvaluarFuncion }
public enum UsoActividad { Entrada, Practica, Refuerzo }

public readonly record struct Item(int Lectura, int Pregunta);
public readonly record struct Objetivo(Habilidad Habilidad, int Dificultad)
{
    public Nivel Dimension => Habilidad switch
    {
        Habilidad.LocalizarDatos => Nivel.Literal,
        Habilidad.InferirSignificado => Nivel.Inferencial,
        Habilidad.EvaluarFuncion => Nivel.Critico,
        _ => throw new ArgumentOutOfRangeException(nameof(Habilidad))
    };
}

public sealed record Actividad(Item Item, Objetivo Objetivo, UsoActividad Uso, params Objetivo[] Prerrequisitos);

public enum Regla
{
    ApoyoInicial, ExplorarDimension, Entrada, PracticaAdicional, Refuerzo, Mantener, Avanzar, AvancePendiente, CasoIntegrado
}

public sealed record Plan(Objetivo Objetivo, Actividad? Actividad, Regla Regla, string Motivo, Evidencia Evidencia);
