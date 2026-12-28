using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Xunit;

namespace Archivo.Tests;

public class MotorRecomendacionTests
{
    private static readonly Objetivo Literal = new(Habilidad.LocalizarDatos, 1);
    private static readonly Objetivo Inferir = new(Habilidad.InferirSignificado, 1);
    private static readonly Objetivo Superior = new(Habilidad.LocalizarDatos, 2);
    private static readonly Actividad[] Banco =
    [
        new(new(10, 1), Literal, UsoActividad.Entrada),
        new(new(10, 2), Inferir, UsoActividad.Entrada),
        new(new(10, 3), Literal, UsoActividad.Refuerzo),
        new(new(10, 4), Superior, UsoActividad.Practica, Literal)
    ];
    private readonly MotorRecomendacion motor = new(new());

    [Fact]
    public void PriorizaResultadosBajosConEvidenciaYDesempataPorDimension()
    {
        var perfil = new Observacion[] { new(Nivel.Critico, 0, 0, true),
            new(Nivel.Inferencial, 2, 1, false), new(Nivel.Literal, 2, 1, false) };
        var inicial = motor.Inicial(perfil, Banco.Reverse());
        Assert.Equal(Regla.ApoyoInicial, inicial.Regla);
        Assert.Equal(Banco[0], inicial.Actividad);
        perfil[1] = new(Nivel.Inferencial, 2, 0, false);
        Assert.Equal(Banco[1], motor.Inicial(perfil, Banco).Actividad);
        perfil[1] = new(Nivel.Inferencial, 1, 0, true);
        perfil[2] = new(Nivel.Literal, 2, 2, false);
        var explorar = motor.Inicial(perfil, Banco);
        Assert.Equal(Regla.ExplorarDimension, explorar.Regla);
        Assert.Null(explorar.Actividad);
        Assert.Contains("No hay", explorar.Motivo);
    }

    [Theory]
    [InlineData(4, 4, 2, Regla.PracticaAdicional, 1)]
    [InlineData(5, 5, 1, Regla.PracticaAdicional, 1)]
    [InlineData(5, 2, 2, Regla.Refuerzo, 3)]
    [InlineData(5, 3, 2, Regla.Mantener, 1)]
    [InlineData(5, 4, 2, Regla.Avanzar, 4)]
    public void AplicaLimitesYSeleccionaUnaActividadElegible(int total, int aciertos, int lecturas,
        Regla regla, int pregunta)
    {
        var plan = motor.Siguiente(Literal, Respuestas(Literal, total, aciertos, lecturas), Banco);
        Assert.Equal(regla, plan.Regla);
        Assert.Equal(pregunta, plan.Actividad!.Item.Pregunta);
        Assert.Equal(aciertos, Assert.Single(plan.Evidencia.Practica).Aciertos);
    }

    [Fact]
    public void NoCuentaAyudasReintentosRepeticionesNiOtrasHabilidadesODificultades()
    {
        var primeras = Respuestas(Literal, 4, 4, 2).ToArray();
        var otra = primeras[0] with { Item = new(8, 8), UsoAyuda = true };
        IntentoPractica[] intentos = [.. primeras, primeras[1] with { Correcta = false, Fecha = DateTimeOffset.Now },
            otra, otra with { UsoAyuda = false, Fecha = DateTimeOffset.Now },
            otra with { Item = new(8, 1), Intento = 2, UsoAyuda = false },
            otra with { Item = new(8, 2), Objetivo = Inferir, UsoAyuda = false },
            otra with { Item = new(8, 3), Objetivo = Superior, UsoAyuda = false }];
        var plan = motor.Siguiente(Literal, intentos.Reverse(), Banco);
        Assert.Equal(Regla.PracticaAdicional, plan.Regla);
        Assert.Equal(primeras, Assert.Single(plan.Evidencia.Practica).Respuestas);
    }

    [Fact]
    public void ElAvanceRequiereContenidoYTodosLosPrerrequisitos()
    {
        var intentos = Respuestas(Literal, 5, 5, 2);
        Actividad[] candidatas = [new(new(12, 3), Superior, UsoActividad.Practica, Literal, Inferir)];
        var plan = motor.Siguiente(Literal, intentos, candidatas);
        Assert.Equal(Regla.AvancePendiente, plan.Regla);
        Assert.Contains("requisitos", plan.Motivo);
        Assert.Null(plan.Actividad);
        Assert.Equal(Literal, plan.Objetivo);
        Assert.Contains("nivel siguiente", motor.Siguiente(Literal, intentos, []).Motivo);
        var adicionales = Respuestas(Inferir, 5, 4, 2).Select(r => r with { Item = new(3 + r.Item.Lectura, r.Item.Pregunta) });
        Assert.Equal(Superior, motor.Siguiente(Literal, intentos.Concat(adicionales), candidatas).Objetivo);
    }

    [Fact]
    public void PrefiereOtraLecturaYNoRepiteUnItemYaVisto()
    {
        var vista = new Actividad(new(1, 1), Literal, UsoActividad.Practica);
        var misma = new Actividad(new(1, 2), Literal, UsoActividad.Practica);
        var respuesta = Respuestas(Literal, 1, 0, 1);
        Assert.Equal(Banco[0], motor.Siguiente(Literal, respuesta, [misma, .. Banco]).Actividad);
        Assert.Null(motor.Siguiente(Literal, respuesta, [vista]).Actividad);
    }

    [Fact]
    public void PermiteCambiarCriteriosSinAceptarUmbralesIncoherentes()
    {
        var piloto = new MotorRecomendacion(new(3, 1, 50, 65));
        Assert.Equal(Regla.Avanzar, piloto.Siguiente(Literal, Respuestas(Literal, 3, 2, 1), Banco).Regla);
        Assert.Throws<ArgumentException>(() => new MotorRecomendacion(new(5, 2, 80, 60)));
    }

    private static IEnumerable<IntentoPractica> Respuestas(Objetivo objetivo, int total, int aciertos, int lecturas) =>
        Enumerable.Range(0, total).Select(i => new IntentoPractica(new(1 + i % lecturas, i + 1), objetivo,
            Guid.NewGuid(), DateTimeOffset.UnixEpoch.AddMinutes(i), 1, false, i < aciertos));
}
