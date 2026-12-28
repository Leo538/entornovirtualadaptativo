using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Archivo.Application;
using Archivo.Domain.Contenido;
using Archivo.Domain.Evaluacion;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Xunit;

namespace Archivo.Tests;

public sealed class ConPostgresAttribute : FactAttribute
{
    public ConPostgresAttribute()
    {
        if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable("EVA_TEST_POSTGRES")))
            Skip = "Configura EVA_TEST_POSTGRES para ejecutar la prueba de integración.";
    }
}

public partial class RecorridoPostgresTests
{
    private static readonly string RutaCatalogo =
        Path.Combine(AppContext.BaseDirectory, "../../../../datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json");

    private const string Inicio = "/api/lecturas/20/sesion";

    [ConPostgres]
    public Task MigrarImportarReintentarYRetomarConOtroCliente() => EnEsquemaTemporal(VerificarPractica);

    [ConPostgres]
    public Task DiagnosticoIndependienteConservaAsignacionesYRespuestas() => EnEsquemaTemporal(VerificarDiagnostico);

    [ConPostgres]
    public Task PerfilProvisionalAisladoYCorreccionIdempotente() => EnEsquemaTemporal(VerificarPerfil);

    [ConPostgres]
    public Task MigracionConservaDiagnosticosVaciosParcialesYCompletos() => EnEsquemaTemporal(VerificarMigracion);

    private static async Task EnEsquemaTemporal(Func<WebApplicationFactory<Program>, ArchivoDb, string, Task> verificar)
    {
        var conexion = Environment.GetEnvironmentVariable("EVA_TEST_POSTGRES")!;
        var esquema = "prueba_" + Guid.NewGuid().ToString("N");
        await using var admin = new NpgsqlConnection(conexion);
        await admin.OpenAsync();
        await new NpgsqlCommand($"CREATE SCHEMA {esquema}", admin).ExecuteNonQueryAsync();
        try
        {
            var opciones = new NpgsqlConnectionStringBuilder(conexion) { SearchPath = esquema, Pooling = false };
            await Preparar(opciones.ConnectionString, verificar);
        }
        finally
        {
            // Solo se elimina el esquema efímero creado al inicio de esta prueba.
            await new NpgsqlCommand($"DROP SCHEMA {esquema} CASCADE", admin).ExecuteNonQueryAsync();
        }
    }

    private static async Task Preparar(string conexion, Func<WebApplicationFactory<Program>, ArchivoDb, string, Task> verificar)
    {
        var clave = Guid.NewGuid().ToString("N");
        await using var fabrica = new WebApplicationFactory<Program>().WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Development");
            builder.UseSetting("ConnectionStrings:Archivo", conexion);
            builder.UseSetting("Desarrollo:alumno10", clave);
            builder.UseSetting("Desarrollo:alumno11", clave);
        });
        await using var scope = fabrica.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<ArchivoDb>();
        await db.Database.MigrateAsync();
        Assert.Empty(await db.Lecturas.ToListAsync());
        var importador = scope.ServiceProvider.GetRequiredService<ImportarCatalogo>();
        for (int i = 0; i < 2; i++)
        {
            await using var fuente = File.OpenRead(RutaCatalogo);
            await importador.Ejecutar(fuente, [20], default);
        }
        db.ChangeTracker.Clear();
        var lectura = await db.Lecturas.Include(l => l.Preguntas).ThenInclude(p => p.Opciones).AsSplitQuery().SingleAsync();
        Assert.Equal(20, lectura.OrigenId);
        Assert.Equal(12, await db.Set<Pregunta>().CountAsync());
        Assert.Equal(48, await db.Set<Opcion>().CountAsync());
        using var original = JsonDocument.Parse(await File.ReadAllTextAsync(RutaCatalogo));
        var ficha = original.RootElement.GetProperty("readings").EnumerateArray()
            .Single(l => l.GetProperty("id").GetInt32() == 20);
        Assert.Equal(ficha.GetProperty("title").GetString(), lectura.Titulo);
        Assert.Equal(ficha.GetProperty("typology").GetString(), lectura.Tipologia);
        Assert.Equal(ficha.GetProperty("text").Deserialize<string[]>(), lectura.Parrafos.Append(lectura.Referencia));
        foreach (var dato in ficha.GetProperty("activites").EnumerateArray())
        {
            var pregunta = lectura.Preguntas.Single(p => p.OrigenId.ToString() == dato.GetProperty("question_id").GetString());
            Assert.Equal(dato.GetProperty("question").GetString(), pregunta.Consigna);
            Assert.Equal(dato.GetProperty("correct_answer").GetString(), pregunta.Clave);
            Assert.Equal(dato.GetProperty("justification").GetString(), pregunta.Justificacion);
            Assert.Equal(dato.GetProperty("comprehension_level").GetString(), pregunta.Nivel.ToString());
            Assert.Equal(dato.GetProperty("answers").Deserialize<string[]>(), pregunta.Opciones.OrderBy(o => o.Codigo).Select(o => o.Texto));
        }

        await verificar(fabrica, db, clave);
    }

    private static async Task VerificarPractica(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        var lectura = await db.Lecturas.Include(l => l.Preguntas).SingleAsync();
        using var anonimo = fabrica.CreateClient();
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonimo.GetAsync(Inicio)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonimo.PostAsJsonAsync("/api/acceso",
            new { usuario = "alumno10", clave = "incorrecta" })).StatusCode);

        using var primero = await Entrar(fabrica, "alumno10", clave);
        var documento = await primero.GetFromJsonAsync<LecturaDto>("/api/lecturas/20");
        Assert.Equal(lectura.Version, documento!.Version);
        var inicios = await Task.WhenAll(primero.PostAsync(Inicio, null), primero.PostAsync(Inicio, null));
        var cuerpo = await inicios[0].EnsureSuccessStatusCode().Content.ReadAsStringAsync();
        Assert.DoesNotContain("justificacion", cuerpo);
        Assert.DoesNotContain("correcta", cuerpo);
        Assert.DoesNotContain("clave", cuerpo);
        var sesion = JsonSerializer.Deserialize<SesionDto>(cuerpo, JsonSerializerOptions.Web)!;
        Assert.Equal(sesion.Id, (await inicios[1].EnsureSuccessStatusCode().Content.ReadFromJsonAsync<SesionDto>())!.Id);
        Assert.Equal(new[] { "Literal", "Inferencial", "Crítico" }, sesion.Pendientes.Select(p => p.Nivel));
        var url = $"/api/sesiones/{sesion.Id}";
        var respuestas = url + "/respuestas";
        var envio = new EnvioDto(Guid.NewGuid(), sesion.Pendientes[0].Id, "B");

        using var segundo = await Entrar(fabrica, "alumno11", clave);
        Assert.Equal(HttpStatusCode.NotFound, (await segundo.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await segundo.PostAsJsonAsync(respuestas, envio)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await segundo.GetAsync(Inicio)).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await primero.PostAsJsonAsync(respuestas, envio with { Codigo = "Z" })).StatusCode);
        var recibos = await Task.WhenAll(primero.PostAsJsonAsync(respuestas, envio), primero.PostAsJsonAsync(respuestas, envio));
        var recibo = await recibos[0].EnsureSuccessStatusCode().Content.ReadFromJsonAsync<ResultadoDto>();
        Assert.Equal(recibo, await recibos[1].EnsureSuccessStatusCode().Content.ReadFromJsonAsync<ResultadoDto>());
        Assert.True(recibo!.Correcta);
        Assert.Equal(lectura.Preguntas.Single(p => p.OrigenId == envio.PreguntaId).Justificacion, recibo.Justificacion);
        Assert.Equal(1, await db.Respuestas.CountAsync());
        Assert.Equal(HttpStatusCode.Conflict, (await primero.PostAsJsonAsync(respuestas, envio with { Codigo = "A" })).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await primero.PostAsJsonAsync(respuestas, envio with { EnvioId = Guid.NewGuid() })).StatusCode);
        primero.Dispose();

        using var otraEntrada = await Entrar(fabrica, "alumno10@test.com", clave);
        var activa = (await otraEntrada.GetFromJsonAsync<SesionDto>(Inicio))!;
        Assert.Equal(sesion.Id, activa.Id);
        Assert.Equal(sesion.Pendientes.Skip(1).Select(p => p.Id), activa.Pendientes.Select(p => p.Id));
        Assert.Equal(recibo, Assert.Single(activa.Respuestas));
        var independiente = (await (await segundo.PostAsync(Inicio, null)).Content.ReadFromJsonAsync<SesionDto>())!;
        Assert.NotEqual(sesion.Id, independiente.Id);
        Assert.Empty(independiente.Respuestas);
        foreach (var pendiente in activa.Pendientes)
            (await otraEntrada.PostAsJsonAsync(respuestas, new EnvioDto(Guid.NewGuid(), pendiente.Id, "A"))).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, (await otraEntrada.GetAsync(Inicio)).StatusCode);
        var completada = (await (await otraEntrada.PostAsync(Inicio, null)).Content.ReadFromJsonAsync<SesionDto>())!;
        Assert.Empty(completada.Pendientes);
        Assert.Equal(3, completada.Respuestas.Length);
        Assert.Equal(3, await db.Respuestas.CountAsync());
        Assert.Equal(6, await db.Set<Archivo.Domain.Evaluacion.Asignacion>().CountAsync());
    }

    private static async Task VerificarDiagnostico(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        const string ruta = "/api/diagnostico";
        using var anonimo = fabrica.CreateClient();
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonimo.PostAsync(ruta, null)).StatusCode);
        using var alumno = await Entrar(fabrica, "alumno10", clave);
        Assert.Equal(HttpStatusCode.NotFound, (await alumno.GetAsync(ruta)).StatusCode);
        var aperturas = await Task.WhenAll(Iniciar(alumno, ruta), Iniciar(alumno, ruta));
        var diagnostico = aperturas[0];
        Assert.Equal(diagnostico.Id, aperturas[1].Id);
        Assert.Equal("Diagnostico", diagnostico.Tipo);
        Assert.Equal("Lectura", diagnostico.Fase);
        Assert.Empty(diagnostico.Pendientes);
        Assert.Empty((await alumno.GetFromJsonAsync<SesionDto>($"/api/sesiones/{diagnostico.Id}"))!.Pendientes);
        Assert.Equal(HttpStatusCode.NotFound, (await alumno.GetAsync(Inicio)).StatusCode);

        var practica = await Iniciar(alumno, Inicio);
        Assert.Equal("Practica", practica.Tipo);
        Assert.Equal([1, 5, 9], practica.Pendientes.Select(p => p.Id));
        Assert.NotEqual(diagnostico.Id, practica.Id);
        var respuestas = $"/api/sesiones/{diagnostico.Id}/respuestas";
        var envio = new EnvioDto(Guid.NewGuid(), 2, "D");
        using var otro = await Entrar(fabrica, "alumno11", clave);
        Assert.Equal(HttpStatusCode.NotFound, (await otro.PostAsJsonAsync(respuestas, envio)).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await alumno.PostAsJsonAsync(respuestas, envio)).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await alumno.PostAsJsonAsync(
            $"/api/sesiones/{diagnostico.Id}/ayudas", new SolicitudAyuda(2))).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await otro.PutAsync(FinLectura(diagnostico.Id), null)).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await alumno.PutAsync(FinLectura(practica.Id), null)).StatusCode);
        var confirmaciones = await Task.WhenAll(Confirmar(alumno, diagnostico.Id), Confirmar(alumno, diagnostico.Id));
        diagnostico = confirmaciones[0];
        Assert.All(confirmaciones, d => Assert.Equal("Actividades", d.Fase));
        Assert.Equal([2, 6, 10, 3, 7, 11], diagnostico.Pendientes.Select(p => p.Id));
        Assert.Equal("Actividades", (await alumno.GetFromJsonAsync<SesionDto>(ruta))!.Fase);
        (await alumno.PostAsJsonAsync(respuestas, envio)).EnsureSuccessStatusCode();
        using var regreso = await Entrar(fabrica, "alumno10", clave);
        var retomada = await Iniciar(regreso, ruta);
        Assert.Equal(diagnostico.Id, retomada.Id);
        Assert.Equal(diagnostico.Pendientes.Skip(1).Select(p => p.Id), retomada.Pendientes.Select(p => p.Id));
        Assert.Equal(envio.EnvioId, Assert.Single(retomada.Respuestas).EnvioId);
        Assert.Empty((await regreso.GetFromJsonAsync<SesionDto>(Inicio))!.Respuestas);
        Assert.Empty((await Iniciar(otro, ruta)).Respuestas);
        Assert.Equal(3, await db.Sesiones.CountAsync());

        foreach (var p in retomada.Pendientes)
            (await regreso.PostAsJsonAsync(respuestas, new EnvioDto(Guid.NewGuid(), p.Id, "A"))).EnsureSuccessStatusCode();
        var resultado = await Iniciar(regreso, ruta);
        Assert.Equal(diagnostico.Id, resultado.Id);
        Assert.Empty(resultado.Pendientes);
        Assert.Equal(6, resultado.Respuestas.Length);
        Assert.Equal("Completado", resultado.Fase);
        Assert.Equal("Lectura", (await otro.GetFromJsonAsync<SesionDto>(ruta))!.Fase);
        Assert.Equal("Completado", (await Confirmar(regreso, resultado.Id)).Fase);
    }

    private static async Task VerificarPerfil(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        const string perfil = "/api/perfil-lector";
        const string ruta = "/api/diagnostico";
        using var primero = await Entrar(fabrica, "alumno10", clave);
        using var segundo = await Entrar(fabrica, "alumno11", clave);
        Assert.Equal(HttpStatusCode.NotFound, (await primero.GetAsync(perfil)).StatusCode);
        var sesion = await Iniciar(primero, ruta);
        Assert.False(sesion.Perfil!.Completado);
        Assert.Equal(3, sesion.Perfil.Dimensiones.Length);
        Assert.All(sesion.Perfil.Dimensiones, d => Assert.True(d.FaltaEvidencia && d.Respondidos == 0));
        await Confirmar(primero, sesion.Id);
        var ayudas = $"/api/sesiones/{sesion.Id}/ayudas";
        var respuestas = $"/api/sesiones/{sesion.Id}/respuestas";
        var ayuda = new SolicitudAyuda(2);
        Assert.Equal(HttpStatusCode.NotFound, (await segundo.PostAsJsonAsync(ayudas, ayuda)).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await primero.PostAsJsonAsync(ayudas, new SolicitudAyuda(6))).StatusCode);
        var pista = await (await primero.PostAsJsonAsync(ayudas, ayuda)).Content.ReadFromJsonAsync<AyudaDto>();
        Assert.NotNull(pista);
        (await primero.PostAsJsonAsync(ayudas, ayuda)).EnsureSuccessStatusCode();
        using var regreso = await Entrar(fabrica, "alumno10", clave);
        Assert.Equal(pista.Texto, (await Iniciar(regreso, ruta)).Pendientes[0].Ayuda);

        var envio = new EnvioDto(Guid.NewGuid(), 2, "A");
        var recibo = await (await regreso.PostAsJsonAsync(respuestas, envio)).Content.ReadFromJsonAsync<ResultadoDto>();
        Assert.True(recibo!.UsoAyuda);
        Assert.False(recibo.Correcta);
        var correccion = new EnvioDto(Guid.NewGuid(), 2, "D", 2);
        var copias = await Task.WhenAll(regreso.PostAsJsonAsync(respuestas, correccion),
            regreso.PostAsJsonAsync(respuestas, correccion));
        foreach (var copia in copias)
        {
            var resultado = await copia.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<ResultadoDto>();
            Assert.True(resultado is { Correcta: true, Intento: 2, UsoAyuda: true });
        }
        var parcial = (await primero.GetFromJsonAsync<PerfilLectorDto>(perfil))!;
        Assert.Equal(new DimensionDto("Literal", 1, 0, 1, 0, 1, 1, true), parcial.Dimensiones[0]);
        var otra = await Iniciar(segundo, ruta);
        await Confirmar(segundo, otra.Id);
        var urlOtra = $"/api/sesiones/{otra.Id}/respuestas";
        (await segundo.PostAsJsonAsync(urlOtra, new { envioId = Guid.NewGuid(), preguntaId = 2, codigo = "D" }))
            .EnsureSuccessStatusCode();
        var independiente = (await segundo.GetFromJsonAsync<PerfilLectorDto>(perfil))!;
        Assert.Equal(new DimensionDto("Literal", 1, 1, 0, 1, 0, 0, true), independiente.Dimensiones[0]);

        var pendientes = (await Iniciar(regreso, ruta)).Pendientes;
        Assert.Equal([6, 10, 3, 7, 11], pendientes.Select(p => p.Id));
        foreach (var p in pendientes)
            (await regreso.PostAsJsonAsync(respuestas, new EnvioDto(Guid.NewGuid(), p.Id, "A"))).EnsureSuccessStatusCode();
        var completa = (await regreso.GetFromJsonAsync<PerfilLectorDto>(perfil))!;
        Assert.True(completa.Completado);
        Assert.Equal([true, false, false], completa.Dimensiones.Select(d => d.FaltaEvidencia));
        Assert.Equal(6, completa.Dimensiones.Sum(d => d.Respondidos));
        Assert.Equal(1, completa.Dimensiones.Sum(d => d.Reintentos));
        var practica = await Iniciar(regreso, Inicio);
        Assert.Null(practica.Perfil);
        (await regreso.PostAsJsonAsync($"/api/sesiones/{practica.Id}/respuestas",
            new EnvioDto(Guid.NewGuid(), 1, "B"))).EnsureSuccessStatusCode();
        Assert.Equal(completa.Dimensiones, (await Iniciar(regreso, ruta)).Perfil!.Dimensiones);
        Assert.Equal(6, await db.Set<Archivo.Domain.Evaluacion.PerfilDimension>().CountAsync());
        Assert.Equal(9, await db.Respuestas.CountAsync());
    }

    private static async Task VerificarMigracion(WebApplicationFactory<Program> fabrica, ArchivoDb db, string clave)
    {
        var lectura = await db.Lecturas.Include(l => l.Preguntas).ThenInclude(p => p.Opciones)
            .AsSplitQuery().SingleAsync();
        var vacia = Sesion.Iniciar("sin-respuestas", lectura, TipoSesion.Diagnostico);
        var parcial = Sesion.Iniciar("alumno10", lectura, TipoSesion.Diagnostico);
        var completa = Sesion.Iniciar("alumno11", lectura, TipoSesion.Diagnostico);
        var practica = Sesion.Iniciar("alumno10", lectura);
        practica.Responder(Guid.NewGuid(), 1, "A");
        parcial.FinalizarLectura();
        var envio = new EnvioDto(Guid.NewGuid(), 2, "D");
        parcial.Responder(envio.EnvioId, envio.PreguntaId, envio.Codigo);
        completa.FinalizarLectura();
        foreach (var a in completa.Asignaciones)
            completa.Responder(Guid.NewGuid(), a.Pregunta.OrigenId, a.Pregunta.Clave);
        db.Sesiones.AddRange(vacia, parcial, completa, practica);
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();

        // Reproducir el esquema anterior solo dentro del esquema efímero de esta prueba.
        await db.GetService<IMigrator>().MigrateAsync("20261227044011_PerfilLector");
        await db.Database.MigrateAsync();
        Assert.Null((await db.Sesiones.SingleAsync(s => s.Id == vacia.Id)).LecturaFinalizadaEn);
        Assert.Null((await db.Sesiones.SingleAsync(s => s.Id == practica.Id)).LecturaFinalizadaEn);

        using var alumno = await Entrar(fabrica, "alumno10", clave);
        var avance = await Iniciar(alumno, "/api/diagnostico");
        Assert.Equal(parcial.Id, avance.Id);
        Assert.Equal("Actividades", avance.Fase);
        Assert.Equal(6, avance.Pendientes[0].Id);
        Assert.Equal(envio.EnvioId, Assert.Single(avance.Respuestas).EnvioId);
        (await alumno.PostAsJsonAsync($"/api/sesiones/{avance.Id}/respuestas", envio)).EnsureSuccessStatusCode();
        Assert.Equal(8, await db.Respuestas.CountAsync());

        using var otro = await Entrar(fabrica, "alumno11", clave);
        var resumen = await Iniciar(otro, "/api/diagnostico");
        Assert.Equal(completa.Id, resumen.Id);
        Assert.Equal("Completado", resumen.Fase);
        Assert.All(resumen.Perfil!.Dimensiones, d => Assert.Equal(2, d.Aciertos));
    }

    private static string FinLectura(Guid id) => $"/api/sesiones/{id}/lectura-finalizada";

    private static async Task<SesionDto> Confirmar(HttpClient cliente, Guid id)
    {
        using var respuesta = await cliente.PutAsync(FinLectura(id), null);
        return (await respuesta.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<SesionDto>())!;
    }

    private static async Task<SesionDto> Iniciar(HttpClient cliente, string ruta)
    {
        using var respuesta = await cliente.PostAsync(ruta, null);
        return (await respuesta.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<SesionDto>())!;
    }

    private static async Task<HttpClient> Entrar(WebApplicationFactory<Program> fabrica, string usuario, string clave)
    {
        var cliente = fabrica.CreateClient();
        var login = await cliente.PostAsJsonAsync("/api/acceso", new { usuario, clave });
        var datos = await login.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<JsonElement>();
        cliente.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", datos.GetProperty("accessToken").GetString());
        return cliente;
    }
}
