using System.Security.Claims;
using Archivo.Application;
using Archivo.Application.Adaptacion;
using Archivo.Domain.Evaluacion;

namespace Archivo.Api;

internal static class Endpoints
{
    public static void MapearRecorrido(this RouteGroupBuilder api)
    {
        api.MapGet("/yo", (ClaimsPrincipal usuario) => new { id = Estudiante(usuario) });
        api.MapPost("/recomendacion", async (ClaimsPrincipal usuario, IRecomendaciones servicio, CancellationToken ct) =>
        {
            var decision = await servicio.ObtenerOCrear(Estudiante(usuario), ct);
            return Encontrado(decision == null ? null : RecomendacionDto.De(decision));
        }).Produces<RecomendacionDto>().Produces(404);

        // Ambas entradas recuperan la misma sesión si el alumno ya tenía progreso.
        api.MapPost("/primera-practica", async (ClaimsPrincipal usuario, Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.IniciarDiagnostico(Estudiante(usuario), ct, entradaBreve: true)))
            .Produces<SesionDto>().Produces(404);
        api.MapPost("/diagnostico", async (ClaimsPrincipal usuario, Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.IniciarDiagnostico(Estudiante(usuario), ct))).Produces<SesionDto>().Produces(404);

        api.MapGet("/diagnostico", async (ClaimsPrincipal usuario, Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.Diagnostico(Estudiante(usuario), ct))).Produces<SesionDto>().Produces(404);

        api.MapPut("/sesiones/{id:guid}/lectura-finalizada", (Guid id, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Modificar(() => servicio.FinalizarLectura(Estudiante(usuario), id, ct)))
            .Produces<SesionDto>().Produces(404).ProducesProblem(409);

        api.MapGet("/perfil-lector", async (ClaimsPrincipal usuario, Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.PerfilLector(Estudiante(usuario), ct))).Produces<PerfilLectorDto>().Produces(404);

        api.MapPost("/sesiones/{id:guid}/ayudas", (Guid id, SolicitudAyuda datos, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Modificar(() => servicio.PedirAyuda(Estudiante(usuario), id, datos.PreguntaId, ct)))
            .Produces<AyudaDto>().Produces(404).ProducesProblem(409);

        api.MapGet("/lecturas/{origenId:int}", async (int origenId, Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.Lectura(origenId, ct))).Produces<LecturaDto>().Produces(404);

        api.MapPost("/lecturas/{origenId:int}/sesion", async (int origenId, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.IniciarORetomar(Estudiante(usuario), origenId, ct)))
            .Produces<SesionDto>().Produces(404);

        api.MapGet("/lecturas/{origenId:int}/sesion", async (int origenId, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.Activa(Estudiante(usuario), origenId, ct)))
            .Produces<SesionDto>().Produces(404);

        api.MapGet("/sesiones/{id:guid}", async (Guid id, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Encontrado(await servicio.Consultar(Estudiante(usuario), id, ct))).Produces<SesionDto>().Produces(404);

        api.MapPost("/sesiones/{id:guid}/respuestas", (Guid id, EnvioDto envio, ClaimsPrincipal usuario,
            Recorrido servicio, CancellationToken ct) =>
            Modificar(() => servicio.Responder(Estudiante(usuario), id, envio, ct)))
            .Produces<ResultadoDto>().ProducesProblem(400).Produces(404).ProducesProblem(409);
    }

    private static string Estudiante(ClaimsPrincipal usuario) =>
        usuario.FindFirstValue(ClaimTypes.NameIdentifier) ?? throw new InvalidOperationException("Falta identidad.");

    private static IResult Encontrado<T>(T? resultado) where T : class =>
        resultado == null ? Results.NotFound() : Results.Ok(resultado);

    private static async Task<IResult> Modificar<T>(Func<Task<T?>> operacion) where T : class
    {
        try
        {
            return Encontrado(await operacion());
        }
        catch (ConflictoDeSesion ex)
        {
            return Results.Problem(statusCode: 409, detail: ex.Message);
        }
        catch (RespuestaInvalida ex)
        {
            return Results.Problem(statusCode: 400, detail: ex.Message);
        }
    }
}
