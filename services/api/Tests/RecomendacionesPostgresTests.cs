using System.Net;
using System.Net.Http.Json;
using Archivo.Application;
using Archivo.Application.Adaptacion;
using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Archivo.Tests;

public partial class RecorridoPostgresTests
{
    private const string RutaRecomendacion = "/api/recomendacion";

    [ConPostgres]
    public Task RecomiendaSegunElPerfilYConservaLaAsignacion() => EnEsquemaTemporal(VerificarAsignacion);

    [ConPostgres]
    public Task RecuperaDiagnosticoAnteriorYExcluyeLasAyudas() => EnEsquemaTemporal(VerificarAnterior);

    private static async Task VerificarAsignacion(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        using var anonimo = fabrica.CreateClient();
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonimo.PostAsync(RutaRecomendacion, null)).StatusCode);
        using var uno = await Entrar(fabrica, "alumno10", clave);
        using var dos = await Entrar(fabrica, "alumno11", clave);
        Assert.Equal(HttpStatusCode.NotFound, (await uno.PostAsync(RutaRecomendacion, null)).StatusCode);
        await CompletarDiagnostico(uno, Nivel.Literal);
        await CompletarDiagnostico(dos, Nivel.Inferencial);
        Assert.Equal(2, await db.Decisiones.CountAsync());

        var literal = await Recomendar(uno);
        var inferencial = await Recomendar(dos);
        Assert.Equal("Pendiente", literal.Estado);
        Assert.Equal("LocalizarDatos", literal.Habilidad);
        Assert.Equal("InferirSignificado", inferencial.Habilidad);
        Assert.Equal("Descriptivo", inferencial.Tipologia);
        Assert.Equal("Otavalo, una joya para visitar", literal.Titulo);
        Assert.NotEqual(literal.Id, inferencial.Id);
        Assert.Equal("Lectura", literal.Fase);
        var ruta = $"/api/sesiones/{literal.SesionId}";
        Assert.Equal(HttpStatusCode.NotFound, (await dos.GetAsync(ruta)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await dos.PutAsync(ruta + "/lectura-finalizada", null)).StatusCode);
        var envio = new EnvioDto(Guid.NewGuid(), 4, "A");
        Assert.Equal(HttpStatusCode.Conflict, (await uno.PostAsJsonAsync(ruta + "/respuestas", envio)).StatusCode);
        var libre = await Iniciar(uno, Inicio);
        Assert.Equal([1, 5, 9], libre.Pendientes.Select(p => p.Id));
        Assert.NotEqual(literal.SesionId, libre.Id);
        (await uno.PostAsJsonAsync($"/api/sesiones/{libre.Id}/respuestas",
            new EnvioDto(Guid.NewGuid(), 1, "A"))).EnsureSuccessStatusCode();

        var abierta = await Confirmar(uno, literal.SesionId!.Value);
        Assert.Equal(4, Assert.Single(abierta.Pendientes).Id);
        Assert.Equal(8, Assert.Single((await Confirmar(dos, inferencial.SesionId!.Value)).Pendientes).Id);
        using var vuelta = await Entrar(fabrica, "alumno10", clave);
        Assert.Equal(literal with { Fase = "Actividades" }, await Recomendar(vuelta));
        Assert.Equal(HttpStatusCode.NotFound, (await dos.PostAsJsonAsync(ruta + "/respuestas", envio)).StatusCode);
        var recibos = await Task.WhenAll(uno.PostAsJsonAsync(ruta + "/respuestas", envio),
            vuelta.PostAsJsonAsync(ruta + "/respuestas", envio));
        Assert.All(recibos, r => r.EnsureSuccessStatusCode());
        var fin = await Recomendar(vuelta);
        Assert.Equal("SinContenido", fin.Estado);
        Assert.Null(fin.SesionId);
        Assert.Equal("PracticaAdicional", fin.Regla);
        Assert.Contains("No hay", fin.Motivo);
        Assert.Equal(fin, await Recomendar(uno));
        Assert.Equal(3, await db.Decisiones.CountAsync());
        var guardada = await db.Decisiones.AsNoTracking().SingleAsync(d => d.Id == fin.Id);
        var muestra = Assert.Single(guardada.Evidencia.Practica);
        Assert.Equal([1, 4], muestra.Respuestas.Select(r => r.Item.Pregunta));
        Assert.Equal(1, muestra.Lecturas);
        Assert.Equal(envio.EnvioId, muestra.Respuestas.Last().EnvioId);
        Assert.Equal(1, await db.Respuestas.CountAsync(r => r.SesionId == literal.SesionId));
        Assert.Equal(inferencial.Id, (await Recomendar(dos)).Id);
        Assert.Equal(6, (await Iniciar(uno, "/api/diagnostico")).Respuestas.Length);
    }

    private static async Task VerificarAnterior(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        var lectura = await db.Lecturas.Include(l => l.Preguntas).ThenInclude(p => p.Opciones)
            .AsSplitQuery().SingleAsync();
        var diagnostico = Sesion.Iniciar("alumno10", lectura, TipoSesion.Diagnostico);
        diagnostico.FinalizarLectura();
        diagnostico.PedirAyuda(2);
        foreach (var a in diagnostico.Asignaciones)
            diagnostico.Responder(Guid.NewGuid(), a.Pregunta.OrigenId, a.Pregunta.Clave);
        db.Sesiones.Add(diagnostico);
        await db.SaveChangesAsync();
        using var cliente = await Entrar(fabrica, "alumno10", clave);
        var aperturas = await Task.WhenAll(Recomendar(cliente), Recomendar(cliente));
        Assert.Equal(aperturas[0], aperturas[1]);
        Assert.Equal("ExplorarDimension", aperturas[0].Regla);
        var sesion = await Confirmar(cliente, aperturas[0].SesionId!.Value);
        Assert.Equal(4, Assert.Single(sesion.Pendientes).Id);
        var ruta = $"/api/sesiones/{sesion.Id}";
        (await cliente.PostAsJsonAsync(ruta + "/ayudas", new SolicitudAyuda(4))).EnsureSuccessStatusCode();
        (await cliente.PostAsJsonAsync(ruta + "/respuestas", new EnvioDto(Guid.NewGuid(), 4, "B")))
            .EnsureSuccessStatusCode();
        var actual = await db.Decisiones.AsNoTracking().SingleAsync(d => d.Vigente);
        Assert.Empty(Assert.Single(actual.Evidencia.Practica).Respuestas);
        Assert.Equal(2, await db.Decisiones.CountAsync());
        Assert.True((await db.Respuestas.SingleAsync(r => r.SesionId == sesion.Id)).UsoAyuda);
    }

    private static async Task CompletarDiagnostico(HttpClient cliente, Nivel apoyo)
    {
        var sesion = await Iniciar(cliente, "/api/diagnostico");
        Assert.Equal(HttpStatusCode.NotFound, (await cliente.PostAsync(RutaRecomendacion, null)).StatusCode);
        var abierta = await Confirmar(cliente, sesion.Id);
        var claves = new Dictionary<int, string> { [2] = "D", [6] = "B", [10] = "D", [3] = "C", [7] = "D", [11] = "A" };
        foreach (var p in abierta.Pendientes)
        {
            var codigo = claves[p.Id];
            if (p.Nivel == (apoyo == Nivel.Critico ? "Crítico" : apoyo.ToString()))
                codigo = codigo == "A" ? "B" : "A";
            var envio = new EnvioDto(Guid.NewGuid(), p.Id, codigo);
            (await cliente.PostAsJsonAsync($"/api/sesiones/{sesion.Id}/respuestas", envio)).EnsureSuccessStatusCode();
        }
    }

    private static async Task<RecomendacionDto> Recomendar(HttpClient cliente)
    {
        using var respuesta = await cliente.PostAsync(RutaRecomendacion, null);
        return (await respuesta.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<RecomendacionDto>())!;
    }
}
