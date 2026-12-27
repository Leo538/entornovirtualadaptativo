using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Xunit;

namespace Archivo.Tests;

public class SesionTests
{
    private static Sesion Nueva()
    {
        var lectura = new Lectura
        {
            OrigenId = 20, Version = "prueba", Titulo = "Título", Tipologia = "Descriptivo",
            Tipo = "Texto", Parrafos = ["Uno"], Referencia = "Referencia"
        };
        foreach (var nivel in Enum.GetValues<Nivel>().Reverse())
            lectura.Preguntas.Add(new Pregunta
            {
                OrigenId = (int)nivel, Nivel = nivel, Consigna = "¿Cuál?", Justificacion = "Razón",
                Clave = "A", Opciones = [new() { Codigo = "A", Texto = "Sí" }, new() { Codigo = "B", Texto = "No" }]
            });
        return Sesion.Iniciar("estudiante", lectura);
    }

    [Fact]
    public void OrdenaPorNivelYRechazaOpcionesAjenas()
    {
        var sesion = Nueva();
        Assert.Equal([Nivel.Literal, Nivel.Inferencial, Nivel.Critico], sesion.Asignaciones.Select(a => a.Pregunta.Nivel));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 2, "A"));
        Assert.Throws<RespuestaInvalida>(() => sesion.Responder(Guid.NewGuid(), 1, "Z"));
        Assert.Throws<RespuestaInvalida>(() => sesion.Responder(Guid.Empty, 1, "A"));
        Assert.All(sesion.Asignaciones, a => Assert.Null(a.Respuesta));
    }

    [Fact]
    public void ConservaElReciboOriginalInclusoAlTerminar()
    {
        var sesion = Nueva();
        var id = Guid.NewGuid();
        var primera = sesion.Responder(id, 1, "B");
        Assert.False(primera.Correcta);
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(id, 1, "A"));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 1, "A"));
        Assert.True(sesion.Responder(Guid.NewGuid(), 2, "A").Correcta);
        Assert.Null(sesion.TerminadaEn);
        sesion.Responder(Guid.NewGuid(), 3, "A");
        Assert.NotNull(sesion.TerminadaEn);
        Assert.Same(primera, sesion.Responder(id, 1, "B"));
    }
}
