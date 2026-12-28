using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class FaseLectura : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "LecturaFinalizadaEn",
                table: "sesiones",
                type: "timestamp with time zone",
                nullable: true);

            // La primera respuesta sirve como referencia en diagnósticos previos a esta fase.
            // Una sesión creada automáticamente y sin respuestas sigue esperando la lectura.
            migrationBuilder.Sql("""
                UPDATE sesiones AS s
                SET "LecturaFinalizadaEn" = anteriores.primera
                FROM (
                    SELECT "SesionId", MIN("RespondidaEn") AS primera
                    FROM respuestas GROUP BY "SesionId"
                ) AS anteriores
                WHERE s."Id" = anteriores."SesionId" AND s."Tipo" = 'Diagnostico'
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "LecturaFinalizadaEn",
                table: "sesiones");
        }
    }
}
