using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Xunit;

namespace Archivo.Tests;

public class SesionTests
{
    private static Sesion Nueva(TipoSesion tipo = TipoSesion.Practica)
    {
        var lectura = new Lectura
        {
            OrigenId = 20, Version = "prueba", Titulo = "Título", Tipologia = "Descriptivo",
            Tipo = "Texto", Parrafos = ["Uno"], Referencia = "Referencia"
        };
        foreach (var ronda in new[] { 2, 1, 0 })
        foreach (var nivel in Enum.GetValues<Nivel>().Reverse())
            lectura.Preguntas.Add(new Pregunta
            {
                OrigenId = (int)nivel + ronda * 3, Nivel = nivel, Consigna = "¿Cuál?", Justificacion = "Razón",
                Clave = "A", Opciones = [new() { Codigo = "A", Texto = "Sí" }, new() { Codigo = "B", Texto = "No" }]
            });
        return Sesion.Iniciar("estudiante", lectura, tipo);
    }

    [Fact]
    public void LaPrimeraPracticaSoloRecogeUnaObservacion()
    {
        var sesion = Sesion.Iniciar("nuevo", Nueva().Lectura, TipoSesion.Diagnostico, entradaBreve: true);
        var item = Assert.Single(sesion.Asignaciones);
        sesion.FinalizarLectura();
        var envio = Guid.NewGuid();
        var respuesta = sesion.Responder(envio, item.Pregunta.OrigenId, "B");
        Assert.Same(respuesta, sesion.Responder(envio, item.Pregunta.OrigenId, "B"));
        Assert.Equal(FaseSesion.Completado, sesion.Fase);
        Assert.Equal(1, sesion.Perfil.Sum(d => d.Respondidos));
        Assert.All(sesion.Perfil, d => Assert.True(d.FaltaEvidencia));
    }

    [Fact]
    public void OrdenaPorNivelYRechazaOpcionesAjenas()
    {
        var sesion = Nueva();
        Assert.Equal([Nivel.Literal, Nivel.Inferencial, Nivel.Critico], sesion.Asignaciones.Select(a => a.Pregunta.Nivel));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 2, "A"));
        Assert.Throws<RespuestaInvalida>(() => sesion.Responder(Guid.NewGuid(), 1, "Z"));
        Assert.Throws<RespuestaInvalida>(() => sesion.Responder(Guid.Empty, 1, "A"));
        Assert.All(sesion.Asignaciones, a => Assert.Empty(a.Intentos));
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

    [Fact]
    public void SoloLaConfirmacionHabilitaElDiagnosticoYNoCambiaAlReenviarla()
    {
        var sesion = Nueva(TipoSesion.Diagnostico);
        Assert.Equal(FaseSesion.Lectura, sesion.Fase);
        Assert.Throws<ConflictoDeSesion>(() => sesion.PedirAyuda(4));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 4, "A"));
        Assert.All(sesion.Perfil, d => Assert.Equal(0, d.Respondidos));
        sesion.FinalizarLectura();
        var instante = sesion.LecturaFinalizadaEn;
        Assert.NotNull(instante);
        Assert.Equal(FaseSesion.Actividades, sesion.Fase);
        foreach (var id in new[] { 4, 5, 6, 7, 8, 9 })
            sesion.Responder(Guid.NewGuid(), id, "A");
        sesion.FinalizarLectura();
        Assert.Equal(instante, sesion.LecturaFinalizadaEn);
        Assert.Equal(FaseSesion.Completado, sesion.Fase);
        Assert.Throws<ConflictoDeSesion>(() => Nueva().FinalizarLectura());
    }

    [Fact]
    public void ElPerfilDistingueAyudasCorreccionesYReenviosSinInflarAciertos()
    {
        var sesion = Nueva(TipoSesion.Diagnostico);
        sesion.FinalizarLectura();
        Assert.Equal([4, 5, 6, 7, 8, 9], sesion.Asignaciones.Select(a => a.Pregunta.OrigenId));
        Assert.All(sesion.Perfil, d => Assert.True(d.FaltaEvidencia));
        var literal = sesion.Perfil.Single(d => d.Nivel == Nivel.Literal);
        Assert.Throws<ConflictoDeSesion>(() => sesion.PedirAyuda(5));
        var ayuda = sesion.PedirAyuda(4).AyudaSolicitadaEn;
        Assert.NotNull(ayuda);
        Assert.Equal(ayuda, sesion.PedirAyuda(4).AyudaSolicitadaEn);
        var primero = sesion.Responder(Guid.NewGuid(), 4, "B");
        Assert.True(primero.UsoAyuda);
        Assert.Throws<ConflictoDeSesion>(() => sesion.PedirAyuda(4));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(primero.EnvioId, 4, "B", 2));
        var segundo = sesion.Responder(Guid.NewGuid(), 4, "A", 2);
        Assert.Same(segundo, sesion.Responder(segundo.EnvioId, 4, "A", 2));
        Assert.Same(primero, sesion.Responder(primero.EnvioId, 4, "B"));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 4, "A", 2));
        Assert.Equal((1, 0, 1, 1, 1), (literal.Respondidos, literal.Aciertos, literal.ConAyuda,
            literal.Reintentos, literal.AciertosEnReintento));
        foreach (var id in new[] { 5, 6, 7, 8, 9 })
            sesion.Responder(Guid.NewGuid(), id, "A");
        Assert.NotNull(sesion.TerminadaEn);
        Assert.Equal((2, 1, 1), (literal.Respondidos, literal.Aciertos, literal.AciertosSinAyuda));
        Assert.True(literal.FaltaEvidencia);
        Assert.All(sesion.Perfil.Where(d => d != literal), d => Assert.False(d.FaltaEvidencia));
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 9, "A", 2));
    }

    [Fact]
    public void LaPracticaNoGeneraPerfilYLaCorreccionSoloValeParaElUltimoError()
    {
        var practica = Nueva();
        Assert.Throws<ConflictoDeSesion>(() => practica.PedirAyuda(1));
        practica.Responder(Guid.NewGuid(), 1, "B");
        Assert.Throws<ConflictoDeSesion>(() => practica.Responder(Guid.NewGuid(), 1, "A", 2));
        Assert.Empty(practica.Perfil);
        var sesion = Nueva(TipoSesion.Diagnostico);
        sesion.FinalizarLectura();
        sesion.Responder(Guid.NewGuid(), 4, "B");
        sesion.Responder(Guid.NewGuid(), 5, "B");
        Assert.Throws<ConflictoDeSesion>(() => sesion.Responder(Guid.NewGuid(), 4, "A", 2));
        Assert.Throws<RespuestaInvalida>(() => sesion.Responder(Guid.NewGuid(), 5, "A", 3));
    }
}
