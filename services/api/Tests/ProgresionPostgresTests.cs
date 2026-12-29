using System.Net;
using System.Net.Http.Json;
using Archivo.Application;
using Archivo.Application.Adaptacion;
using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Archivo.Tests;

public partial class RecorridoPostgresTests
{
    [ConPostgres]
    public Task DosPistasDejanTresValidasYLaSiguienteLecturaSeConserva() =>
        EnEsquemaTemporal(async (fabrica, db, clave) =>
        {
            await ImportarPiloto(fabrica, db);
            using var alumno = await Entrar(fabrica, "alumno10", clave);
            await CompletarDiagnostico(alumno, Nivel.Literal);
            foreach (var (codigo, pista) in new[] { ("C", false), ("C", true), ("A", false), ("C", false), ("C", true) })
            {
                var actual = await Recomendar(alumno);
                var sesion = await Confirmar(alumno, actual.SesionId!.Value);
                var pregunta = Assert.Single(sesion.Pendientes);
                var ruta = $"/api/sesiones/{sesion.Id}";
                if (pista)
                    (await alumno.PostAsJsonAsync(ruta + "/ayudas", new SolicitudAyuda(pregunta.Id))).EnsureSuccessStatusCode();
                var envio = new EnvioDto(Guid.NewGuid(), pregunta.Id, codigo);
                (await alumno.PostAsJsonAsync(ruta + "/respuestas", envio)).EnsureSuccessStatusCode();
            }
            var proxima = await Recomendar(alumno);
            Assert.Equal(new ProgresoDto(3, 1, 3, 5, 2), proxima.Progreso);
            Assert.Equal("Los colores en la física", proxima.Titulo);
            Assert.Equal("lecturas", proxima.Destino);
            using var regreso = await Entrar(fabrica, "alumno10", clave);
            Assert.Equal(proxima, await Recomendar(regreso));
        });

    [ConPostgres]
    public Task LasTresHabilidadesTienenEntradasRefuerzosYAvancesReales() =>
        EnEsquemaTemporal(async (fabrica, db, _) =>
        {
            await ImportarPiloto(fabrica, db);
            var lecturas = await db.Lecturas.Include(l => l.Preguntas).AsNoTracking().ToListAsync();
            var banco = CatalogoPracticas.Piloto.Disponibles(lecturas).ToArray();
            Assert.Equal(34, banco.Length);
            Assert.Distinct(banco.Select(a => a.Item));
            var motor = new MotorRecomendacion(new());
            foreach (var dimension in Enum.GetValues<Nivel>())
            {
                var inicio = motor.Inicial([new(dimension, 2, 0, false)], banco);
                Assert.Equal(dimension, inicio.Objetivo.Dimension);
                Assert.Equal(20, inicio.Actividad!.Item.Lectura);
                var historial = new List<IntentoPractica>();
                var plan = inicio;
                for (int i = 0; i < 5; i++)
                {
                    historial.Add(new(plan.Actividad!.Item, inicio.Objetivo, Guid.NewGuid(),
                        DateTimeOffset.UnixEpoch.AddMinutes(i), 1, false, true));
                    plan = motor.Siguiente(inicio.Objetivo, historial, banco);
                }
                Assert.Equal(2, plan.Actividad!.Objetivo.Dificultad);
                Assert.Contains(inicio.Objetivo, plan.Actividad.Prerrequisitos);
                historial[0] = historial[0] with { Correcta = false };
                historial[1] = historial[1] with { Correcta = false };
                var mantener = motor.Siguiente(inicio.Objetivo, historial, banco);
                Assert.Equal(inicio.Objetivo, mantener.Actividad!.Objetivo);
                Assert.Equal(UsoActividad.Practica, mantener.Actividad.Uso);
                historial[2] = historial[2] with { Correcta = false };
                var refuerzo = motor.Siguiente(inicio.Objetivo, historial, banco);
                Assert.Equal(UsoActividad.Refuerzo, refuerzo.Actividad!.Uso);
            }
        });

    [ConPostgres]
    public Task RefuerzaTrasDosAciertos() => ProbarRuta(Nivel.Literal, 2, Regla.Refuerzo, UsoActividad.Refuerzo, 1);

    [ConPostgres]
    public Task MantieneTrasTresAciertos() => ProbarRuta(Nivel.Inferencial, 3, Regla.Mantener, UsoActividad.Practica, 1);

    [ConPostgres]
    public Task AvanzaTrasCuatroAciertos() => ProbarRuta(Nivel.Critico, 4, Regla.Avanzar, UsoActividad.Practica, 2);

    private static Task ProbarRuta(Nivel dimension, int aciertos, Regla regla, UsoActividad uso, int dificultad) =>
        EnEsquemaTemporal(async (fabrica, db, clave) =>
        {
            using var alumno = await Entrar(fabrica, "alumno10", clave);
            await CompletarDiagnostico(alumno, dimension);
            var primera = await Recomendar(alumno);
            Assert.Equal("ApoyoInicial", primera.Regla);
            var vistos = new HashSet<Item>();
            for (var i = 0; i < 5; i++)
            {
                var asignada = await Recomendar(alumno);
                Assert.Equal(i == 0 ? "ApoyoInicial" : "PracticaAdicional", asignada.Regla);
                Assert.Equal(primera.Habilidad, asignada.Habilidad);
                var abierta = await Confirmar(alumno, asignada.SesionId!.Value);
                var p = Assert.Single(abierta.Pendientes);
                Assert.True(vistos.Add(new(abierta.Lectura.Id, p.Id)));
                var correcta = await db.Lecturas.Where(l => l.Version == abierta.Lectura.Version)
                    .SelectMany(l => l.Preguntas).Where(pregunta => pregunta.OrigenId == p.Id)
                    .Select(pregunta => pregunta.Clave).SingleAsync();
                var codigo = i < aciertos ? correcta : p.Opciones.First(o => o.Codigo != correcta).Codigo;
                var envio = new EnvioDto(Guid.NewGuid(), p.Id, codigo);
                (await alumno.PostAsJsonAsync($"/api/sesiones/{abierta.Id}/respuestas", envio)).EnsureSuccessStatusCode();

                if (i == 0)
                {
                    // El esquema tenía solo Otavalo. Incorporar el piloto debe reactivar la ruta.
                    var espera = await Recomendar(alumno);
                    Assert.Equal("SinContenido", espera.Estado);
                    Assert.Equal(1, espera.Progreso.Validas);
                    Assert.Null(espera.Destino);
                    await ImportarPiloto(fabrica, db);
                    Assert.Equal(HttpStatusCode.NotFound,
                        (await alumno.PostAsync("/api/lecturas/3/sesion", null)).StatusCode);
                }
            }
            using var retorno = await Entrar(fabrica, "alumno10", clave);
            var siguiente = await Recomendar(retorno);
            Assert.Equal(regla.ToString(), siguiente.Regla);
            Assert.Equal(dificultad, siguiente.Dificultad);
            var actividad = await Confirmar(retorno, siguiente.SesionId!.Value);
            var item = new Item(actividad.Lectura.Id, actividad.Pendientes.First().Id);
            Assert.DoesNotContain(item, vistos);
            var lecturas = await db.Lecturas.Include(l => l.Preguntas).AsNoTracking().ToListAsync();
            var ficha = CatalogoPracticas.Piloto.Disponibles(lecturas).Single(a => a.Item == item);
            Assert.Equal(uso, ficha.Uso);
            Assert.Equal(dimension, ficha.Objetivo.Dimension);
            var actual = await db.Decisiones.AsNoTracking().SingleAsync(d => d.Vigente);
            var evidencia = Assert.Single(actual.Evidencia.Practica);
            Assert.Equal(5, evidencia.Respuestas.Length);
            Assert.Equal(5, evidencia.Lecturas);
            Assert.Equal(aciertos, evidencia.Aciertos);
            Assert.Equal(7, await db.Decisiones.CountAsync());
            if (dificultad == 2)
            {
                var claveNivel = lecturas.Single(l => l.OrigenId == item.Lectura).Preguntas.Single(p => p.OrigenId == item.Pregunta).Clave;
                (await alumno.PostAsJsonAsync($"/api/sesiones/{actividad.Id}/respuestas",
                    new EnvioDto(Guid.NewGuid(), item.Pregunta, claveNivel))).EnsureSuccessStatusCode();
                var caso = await Recomendar(retorno);
                Assert.Equal("casos_integrados", caso.Destino);
                var expediente = await Confirmar(retorno, caso.SesionId!.Value);
                var url = $"/api/sesiones/{expediente.Id}";
                foreach (var paso in new[]{new EnvioDto(Guid.NewGuid(), 1, "B"), new EnvioDto(Guid.NewGuid(), 2, "A")})
                    (await alumno.PostAsJsonAsync(url + "/respuestas", paso)).EnsureSuccessStatusCode();
                Assert.Equal("Conclusion", Assert.Single((await retorno.GetFromJsonAsync<SesionDto>(url))!.Pendientes).Tarea);
                var cierre = new EnvioDto(Guid.NewGuid(), 3, "C", Fragmentos: [2, 4]);
                Assert.Equal(HttpStatusCode.BadRequest, (await alumno.PostAsJsonAsync(url + "/respuestas",
                    cierre with { Fragmentos = [1, 2] })).StatusCode);
                for (int i = 0; i < 2; i++)
                    (await retorno.PostAsJsonAsync(url + "/respuestas", cierre)).EnsureSuccessStatusCode();
                Assert.Equal(3, await db.Respuestas.CountAsync(r => r.SesionId == expediente.Id));
                Assert.NotEqual(caso.Id, (await Recomendar(alumno)).Id);
            }
            if (uso != UsoActividad.Refuerzo) return;

            Assert.Equal("Guiada", actividad.Pendientes[0].Tarea);
            var ruta = $"/api/sesiones/{actividad.Id}";
            var pista = await alumno.PostAsJsonAsync(ruta + "/ayudas", new SolicitudAyuda(2));
            pista.EnsureSuccessStatusCode();
            var envioGuiado = new EnvioDto(Guid.NewGuid(), 2, "B", Fragmentos: [1]);
            foreach (var cliente in new[] { alumno, retorno })
                (await cliente.PostAsJsonAsync(ruta + "/respuestas", envioGuiado)).EnsureSuccessStatusCode();
            var reanudada = (await retorno.GetFromJsonAsync<SesionDto>(ruta))!;
            Assert.Equal("Transferencia", Assert.Single(reanudada.Pendientes).Tarea);
            Assert.True(Assert.Single(reanudada.Respuestas).UsoAyuda);
            Assert.Equal(HttpStatusCode.Conflict, (await retorno.PostAsJsonAsync(ruta + "/ayudas", new SolicitudAyuda(1))).StatusCode);
            (await retorno.PostAsJsonAsync(ruta + "/respuestas", new EnvioDto(Guid.NewGuid(), 1, "A"))).EnsureSuccessStatusCode();
            var final = await db.Decisiones.AsNoTracking().SingleAsync(d => d.Vigente);
            var muestra = Assert.Single(final.Evidencia.Practica);
            Assert.Equal(6, muestra.Respuestas.Length);
            Assert.DoesNotContain(muestra.Respuestas, r => r.EnvioId == envioGuiado.EnvioId);
            Assert.Equal(new[] { 1 }, (await db.Respuestas.SingleAsync(r => r.EnvioId == envioGuiado.EnvioId)).Fragmentos);
        });

    private static async Task ImportarPiloto(WebApplicationFactory<Program> fabrica, ArchivoDb db)
    {
        await using var scope = fabrica.Services.CreateAsyncScope();
        var importador = scope.ServiceProvider.GetRequiredService<ImportarCatalogo>();
        var origenes = CatalogoPracticas.Piloto.Origenes;
        for (int i = 0; i < 2; i++)
        {
            await using var fuente = File.OpenRead(RutaCatalogo);
            await importador.Ejecutar(fuente, origenes, default);
        }
        Assert.Equal(origenes.Length + 1, await db.Lecturas.CountAsync());
        Assert.Equal(origenes.Length * 12 + 3, await db.Set<Pregunta>().CountAsync());
        Assert.Equal(origenes.Length * 48 + 9, await db.Set<Opcion>().CountAsync());
    }
}
