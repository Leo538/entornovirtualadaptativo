using Archivo.Application.Adaptacion;
using Archivo.Domain.Evaluacion;

namespace Archivo.Application;

public sealed class Recorrido(IContenidos contenidos, ISesiones sesiones)
{
    public async Task<LecturaDto?> Lectura(int origenId, CancellationToken ct) =>
        await contenidos.Buscar(origenId, ct) is { } lectura ? LecturaDto.De(lectura) : null;

    public async Task<SesionDto?> IniciarORetomar(string estudiante, int origenId, CancellationToken ct)
    {
        // Los otros bancos se abren únicamente con la sesión que asignó el motor.
        if (origenId != CatalogoPracticas.LecturaInicial)
            return null;
        var activa = await sesiones.Activa(estudiante, origenId, ct);
        if (activa != null)
            return SesionDto.De(activa);
        var lectura = await contenidos.Buscar(origenId, ct);
        if (lectura == null)
            return null;
        return SesionDto.De(await sesiones.ObtenerOCrear(estudiante, lectura, TipoSesion.Practica, ct));
    }

    public async Task<SesionDto?> IniciarDiagnostico(string estudiante, CancellationToken ct, bool entradaBreve = false)
    {
        var previa = await sesiones.Diagnostico(estudiante, ct);
        if (previa != null)
            return SesionDto.De(previa);

        var lectura = await contenidos.Buscar(CatalogoPracticas.LecturaInicial, ct);
        return lectura == null ? null :
            SesionDto.De(await sesiones.ObtenerOCrear(estudiante, lectura, TipoSesion.Diagnostico, ct, entradaBreve));
    }

    public async Task<SesionDto?> Diagnostico(string estudiante, CancellationToken ct) =>
        await sesiones.Diagnostico(estudiante, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<SesionDto?> FinalizarLectura(string estudiante, Guid id, CancellationToken ct) =>
        await sesiones.FinalizarLectura(estudiante, id, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<PerfilLectorDto?> PerfilLector(string estudiante, CancellationToken ct) =>
        await sesiones.Diagnostico(estudiante, ct) is { } sesion ? PerfilLectorDto.De(sesion) : null;

    public async Task<AyudaDto?> PedirAyuda(string estudiante, Guid id, int preguntaId, CancellationToken ct) =>
        await sesiones.PedirAyuda(estudiante, id, preguntaId, ct) is { } actual ? AyudaDto.De(actual) : null;

    public async Task<SesionDto?> Activa(string estudiante, int origenId, CancellationToken ct) =>
        await sesiones.Activa(estudiante, origenId, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<SesionDto?> Consultar(string estudiante, Guid id, CancellationToken ct) =>
        await sesiones.Buscar(estudiante, id, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<ResultadoDto?> Responder(string estudiante, Guid id, EnvioDto envio, CancellationToken ct) =>
        await sesiones.Responder(estudiante, id, envio, ct) is { } respuesta
            ? ResultadoDto.De(envio.PreguntaId, respuesta) : null;
}
