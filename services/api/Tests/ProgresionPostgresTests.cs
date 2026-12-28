using System.Net.Http.Json;
using Archivo.Application;
using Archivo.Application.Adaptacion;
using Archivo.Domain.Adaptacion;
using Archivo.Domain.Contenido;
using Archivo.Infrastructure;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Archivo.Tests;

public partial class RecorridoPostgresTests
{
    [ConPostgres]
    public Task RefuerzaTrasDosAciertos() => ProbarRuta(2, Regla.Refuerzo, 6, 1);

    [ConPostgres]
    public Task MantieneTrasTresAciertos() => ProbarRuta(3, Regla.Mantener, 5, 1);

    [ConPostgres]
    public Task AvanzaTrasCuatroAciertos() => ProbarRuta(4, Regla.Avanzar, 7, 2);

    private static Task ProbarRuta(int aciertos, Regla regla, int pregunta, int dificultad) =>
        EnEsquemaTemporal(async (fabrica, db, clave) =>
        {
            var catalogo = await CrearBancoAislado(db);
            await using var piloto = fabrica.WithWebHostBuilder(b =>
                b.ConfigureServices(s => s.AddSingleton(catalogo)));
            using var alumno = await Entrar(piloto, "alumno10", clave);
            await CompletarDiagnostico(alumno, Nivel.Literal);
            var vistos = new HashSet<Item>();
            for (var i = 0; i < 5; i++)
            {
                var asignada = await Recomendar(alumno);
                Assert.Equal(i == 0 ? "ApoyoInicial" : "PracticaAdicional", asignada.Regla);
                var abierta = await Confirmar(alumno, asignada.SesionId!.Value);
                var p = Assert.Single(abierta.Pendientes);
                Assert.True(vistos.Add(new(abierta.Lectura.Id, p.Id)));
                var envio = new EnvioDto(Guid.NewGuid(), p.Id, i < aciertos ? "A" : "B");
                (await alumno.PostAsJsonAsync($"/api/sesiones/{abierta.Id}/respuestas", envio)).EnsureSuccessStatusCode();
            }
            using var retorno = await Entrar(piloto, "alumno10", clave);
            var siguiente = await Recomendar(retorno);
            Assert.Equal(regla.ToString(), siguiente.Regla);
            Assert.Equal(dificultad, siguiente.Dificultad);
            var actividad = await Confirmar(retorno, siguiente.SesionId!.Value);
            Assert.Equal(pregunta, Assert.Single(actividad.Pendientes).Id);
            var actual = await db.Decisiones.AsNoTracking().SingleAsync(d => d.Vigente);
            var evidencia = Assert.Single(actual.Evidencia.Practica);
            Assert.Equal(5, evidencia.Respuestas.Length);
            Assert.Equal(2, evidencia.Lecturas);
            Assert.Equal(aciertos, evidencia.Aciertos);
            Assert.Equal(6, await db.Decisiones.CountAsync());
        });

    // Dos lecturas ficticias del esquema de prueba. Nunca se incorporan al catálogo de la aplicación.
    private static async Task<CatalogoPracticas> CrearBancoAislado(ArchivoDb db)
    {
        var nivel = new Objetivo(Habilidad.LocalizarDatos, 1);
        var fichas = new List<FichaPractica>();
        foreach (var id in new[] { 101, 102 })
        {
            var lectura = new Lectura
            {
                OrigenId = id, Version = $"prueba-{id}", Titulo = $"Prueba {id}",
                Tipo = "Prueba", Tipologia = "Descriptivo", Parrafos = ["Texto"], Referencia = "Prueba"
            };
            void Agregar(int numero, UsoActividad uso, int dificultad = 1)
            {
                lectura.Preguntas.Add(new Pregunta
                {
                    OrigenId = numero, Nivel = Nivel.Literal, Consigna = $"Pregunta {numero}",
                    Clave = "A", Justificacion = "Prueba",
                    Opciones = [new() { Codigo = "A", Texto = "Sí" }, new() { Codigo = "B", Texto = "No" }]
                });
                var actividad = new Actividad(new(id, numero), nivel with { Dificultad = dificultad },
                    uso, dificultad == 1 ? [] : [nivel]);
                fichas.Add(new(lectura.Version, actividad));
            }

            Agregar(1, id == 101 ? UsoActividad.Entrada : UsoActividad.Practica);
            if (id == 101)
            {
                Agregar(2, UsoActividad.Practica);
                Agregar(3, UsoActividad.Practica);
                Agregar(4, UsoActividad.Practica);
                Agregar(5, UsoActividad.Practica);
                Agregar(6, UsoActividad.Refuerzo);
                Agregar(7, UsoActividad.Practica, 2);
            }
            else
            {
                Agregar(2, UsoActividad.Practica);
            }
            db.Lecturas.Add(lectura);
        }
        await db.SaveChangesAsync();
        return new(fichas.ToArray());
    }
}
