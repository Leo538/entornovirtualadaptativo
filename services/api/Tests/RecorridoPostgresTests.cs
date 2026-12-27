using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Archivo.Application;
using Archivo.Domain.Contenido;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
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

public class RecorridoPostgresTests
{
    private const string Inicio = "/api/lecturas/20/sesion";

    [ConPostgres]
    public async Task MigrarImportarReintentarYRetomarConOtroCliente()
    {
        var conexion = Environment.GetEnvironmentVariable("EVA_TEST_POSTGRES")!;
        var esquema = "prueba_" + Guid.NewGuid().ToString("N");
        await using var admin = new NpgsqlConnection(conexion);
        await admin.OpenAsync();
        await new NpgsqlCommand($"CREATE SCHEMA {esquema}", admin).ExecuteNonQueryAsync();
        try
        {
            var opciones = new NpgsqlConnectionStringBuilder(conexion) { SearchPath = esquema, Pooling = false };
            await Probar(opciones.ConnectionString);
        }
        finally
        {
            // Solo se elimina el esquema efímero creado al inicio de esta prueba.
            await new NpgsqlCommand($"DROP SCHEMA {esquema} CASCADE", admin).ExecuteNonQueryAsync();
        }
    }

    private static async Task Probar(string conexion)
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
        var ruta = Path.Combine(AppContext.BaseDirectory, "../../../../datos/LECTURAS_TIPOLOGIAS_TEXTUALES.json");
        var importador = scope.ServiceProvider.GetRequiredService<ImportarOtavalo>();
        for (int i = 0; i < 2; i++)
        {
            await using var fuente = File.OpenRead(ruta);
            await importador.Ejecutar(fuente, default);
        }
        db.ChangeTracker.Clear();
        var lectura = await db.Lecturas.Include(l => l.Preguntas).ThenInclude(p => p.Opciones).AsSplitQuery().SingleAsync();
        Assert.Equal(20, lectura.OrigenId);
        Assert.Equal(12, await db.Set<Pregunta>().CountAsync());
        Assert.Equal(48, await db.Set<Opcion>().CountAsync());
        using var original = JsonDocument.Parse(await File.ReadAllTextAsync(ruta));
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

    private static async Task<HttpClient> Entrar(WebApplicationFactory<Program> fabrica, string usuario, string clave)
    {
        var cliente = fabrica.CreateClient();
        var login = await cliente.PostAsJsonAsync("/api/acceso", new { usuario, clave });
        var datos = await login.EnsureSuccessStatusCode().Content.ReadFromJsonAsync<JsonElement>();
        cliente.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", datos.GetProperty("accessToken").GetString());
        return cliente;
    }
}
