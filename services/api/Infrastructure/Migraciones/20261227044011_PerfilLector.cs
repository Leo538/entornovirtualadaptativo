using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class PerfilLector : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropPrimaryKey(
                name: "PK_respuestas",
                table: "respuestas");

            migrationBuilder.AddColumn<int>(
                name: "Intento",
                table: "respuestas",
                type: "integer",
                nullable: false,
                defaultValue: 1);

            migrationBuilder.AddColumn<bool>(
                name: "UsoAyuda",
                table: "respuestas",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<DateTimeOffset>(
                name: "AyudaSolicitadaEn",
                table: "asignaciones",
                type: "timestamp with time zone",
                nullable: true);

            migrationBuilder.AddPrimaryKey(
                name: "PK_respuestas",
                table: "respuestas",
                columns: new[] { "SesionId", "PreguntaId", "Intento" });

            migrationBuilder.CreateTable(
                name: "perfil_lector",
                columns: table => new
                {
                    SesionId = table.Column<Guid>(type: "uuid", nullable: false),
                    Nivel = table.Column<string>(type: "text", nullable: false),
                    Respondidos = table.Column<int>(type: "integer", nullable: false),
                    Aciertos = table.Column<int>(type: "integer", nullable: false),
                    ConAyuda = table.Column<int>(type: "integer", nullable: false),
                    AciertosSinAyuda = table.Column<int>(type: "integer", nullable: false),
                    Reintentos = table.Column<int>(type: "integer", nullable: false),
                    AciertosEnReintento = table.Column<int>(type: "integer", nullable: false),
                    FaltaEvidencia = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_perfil_lector", x => new { x.SesionId, x.Nivel });
                    table.ForeignKey(
                        name: "FK_perfil_lector_sesiones_SesionId",
                        column: x => x.SesionId,
                        principalTable: "sesiones",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            // Si ya había diagnósticos en curso, sus respuestas eran primeros intentos sin ayuda.
            migrationBuilder.Sql("""
                INSERT INTO perfil_lector ("SesionId", "Nivel", "Respondidos", "Aciertos",
                    "ConAyuda", "AciertosSinAyuda", "Reintentos", "AciertosEnReintento", "FaltaEvidencia")
                SELECT s."Id", p."Nivel", count(r."EnvioId"), count(*) FILTER (WHERE r."Correcta"),
                       0, count(*) FILTER (WHERE r."Correcta"), 0, 0, count(r."EnvioId") < 2
                FROM sesiones s
                JOIN asignaciones a ON a."SesionId" = s."Id"
                JOIN preguntas p ON p."Id" = a."PreguntaId"
                LEFT JOIN respuestas r ON r."SesionId" = a."SesionId" AND r."PreguntaId" = a."PreguntaId"
                WHERE s."Tipo" = 'Diagnostico'
                GROUP BY s."Id", p."Nivel"
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "perfil_lector");

            migrationBuilder.DropPrimaryKey(
                name: "PK_respuestas",
                table: "respuestas");

            migrationBuilder.DropColumn(
                name: "Intento",
                table: "respuestas");

            migrationBuilder.DropColumn(
                name: "UsoAyuda",
                table: "respuestas");

            migrationBuilder.DropColumn(
                name: "AyudaSolicitadaEn",
                table: "asignaciones");

            migrationBuilder.AddPrimaryKey(
                name: "PK_respuestas",
                table: "respuestas",
                columns: new[] { "SesionId", "PreguntaId" });
        }
    }
}
