namespace Archivo.Application;

public sealed class Recorrido(IContenidos contenidos, ISesiones sesiones)
{
    public async Task<LecturaDto?> Lectura(int origenId, CancellationToken ct) =>
        await contenidos.Buscar(origenId, ct) is { } lectura ? LecturaDto.De(lectura) : null;

    public async Task<SesionDto?> IniciarORetomar(string estudiante, int origenId, CancellationToken ct)
    {
        var activa = await sesiones.Activa(estudiante, origenId, ct);
        if (activa != null)
            return SesionDto.De(activa);
        var lectura = await contenidos.Buscar(origenId, ct);
        if (lectura == null)
            return null;
        return SesionDto.De(await sesiones.ObtenerOCrear(estudiante, lectura, ct));
    }

    public async Task<SesionDto?> Activa(string estudiante, int origenId, CancellationToken ct) =>
        await sesiones.Activa(estudiante, origenId, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<SesionDto?> Consultar(string estudiante, Guid id, CancellationToken ct) =>
        await sesiones.Buscar(estudiante, id, ct) is { } sesion ? SesionDto.De(sesion) : null;

    public async Task<ResultadoDto?> Responder(string estudiante, Guid id, EnvioDto envio, CancellationToken ct) =>
        await sesiones.Responder(estudiante, id, envio, ct) is { } respuesta
            ? ResultadoDto.De(envio.PreguntaId, respuesta) : null;
}
