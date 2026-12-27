using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class Inicial : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "lecturas",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    OrigenId = table.Column<int>(type: "integer", nullable: false),
                    Version = table.Column<string>(type: "text", nullable: false),
                    ImportadaEn = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    Titulo = table.Column<string>(type: "text", nullable: false),
                    Tipologia = table.Column<string>(type: "text", nullable: false),
                    Tipo = table.Column<string>(type: "text", nullable: false),
                    Parrafos = table.Column<string[]>(type: "text[]", nullable: false),
                    Referencia = table.Column<string>(type: "text", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_lecturas", x => x.Id);
                });

            migrationBuilder.CreateTable(
                name: "preguntas",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    LecturaId = table.Column<Guid>(type: "uuid", nullable: false),
                    OrigenId = table.Column<int>(type: "integer", nullable: false),
                    Nivel = table.Column<string>(type: "text", nullable: false),
                    Consigna = table.Column<string>(type: "text", nullable: false),
                    Clave = table.Column<string>(type: "text", nullable: false),
                    Justificacion = table.Column<string>(type: "text", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_preguntas", x => x.Id);
                    table.ForeignKey(
                        name: "FK_preguntas_lecturas_LecturaId",
                        column: x => x.LecturaId,
                        principalTable: "lecturas",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "sesiones",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    EstudianteId = table.Column<string>(type: "text", nullable: false),
                    LecturaId = table.Column<Guid>(type: "uuid", nullable: false),
                    IniciadaEn = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    TerminadaEn = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_sesiones", x => x.Id);
                    table.ForeignKey(
                        name: "FK_sesiones_lecturas_LecturaId",
                        column: x => x.LecturaId,
                        principalTable: "lecturas",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "opciones",
                columns: table => new
                {
                    PreguntaId = table.Column<Guid>(type: "uuid", nullable: false),
                    Codigo = table.Column<string>(type: "text", nullable: false),
                    Texto = table.Column<string>(type: "text", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_opciones", x => new { x.PreguntaId, x.Codigo });
                    table.ForeignKey(
                        name: "FK_opciones_preguntas_PreguntaId",
                        column: x => x.PreguntaId,
                        principalTable: "preguntas",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "asignaciones",
                columns: table => new
                {
                    SesionId = table.Column<Guid>(type: "uuid", nullable: false),
                    PreguntaId = table.Column<Guid>(type: "uuid", nullable: false),
                    Orden = table.Column<int>(type: "integer", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_asignaciones", x => new { x.SesionId, x.PreguntaId });
                    table.ForeignKey(
                        name: "FK_asignaciones_preguntas_PreguntaId",
                        column: x => x.PreguntaId,
                        principalTable: "preguntas",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_asignaciones_sesiones_SesionId",
                        column: x => x.SesionId,
                        principalTable: "sesiones",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateTable(
                name: "respuestas",
                columns: table => new
                {
                    SesionId = table.Column<Guid>(type: "uuid", nullable: false),
                    PreguntaId = table.Column<Guid>(type: "uuid", nullable: false),
                    EnvioId = table.Column<Guid>(type: "uuid", nullable: false),
                    Codigo = table.Column<string>(type: "text", nullable: false),
                    Correcta = table.Column<bool>(type: "boolean", nullable: false),
                    Justificacion = table.Column<string>(type: "text", nullable: false),
                    RespondidaEn = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_respuestas", x => new { x.SesionId, x.PreguntaId });
                    table.ForeignKey(
                        name: "FK_respuestas_asignaciones_SesionId_PreguntaId",
                        columns: x => new { x.SesionId, x.PreguntaId },
                        principalTable: "asignaciones",
                        principalColumns: new[] { "SesionId", "PreguntaId" },
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_respuestas_opciones_PreguntaId_Codigo",
                        columns: x => new { x.PreguntaId, x.Codigo },
                        principalTable: "opciones",
                        principalColumns: new[] { "PreguntaId", "Codigo" },
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_asignaciones_PreguntaId",
                table: "asignaciones",
                column: "PreguntaId");

            migrationBuilder.CreateIndex(
                name: "IX_asignaciones_SesionId_Orden",
                table: "asignaciones",
                columns: new[] { "SesionId", "Orden" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_lecturas_OrigenId_Version",
                table: "lecturas",
                columns: new[] { "OrigenId", "Version" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_preguntas_LecturaId_OrigenId",
                table: "preguntas",
                columns: new[] { "LecturaId", "OrigenId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_respuestas_PreguntaId_Codigo",
                table: "respuestas",
                columns: new[] { "PreguntaId", "Codigo" });

            migrationBuilder.CreateIndex(
                name: "IX_respuestas_SesionId_EnvioId",
                table: "respuestas",
                columns: new[] { "SesionId", "EnvioId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_sesiones_EstudianteId_LecturaId",
                table: "sesiones",
                columns: new[] { "EstudianteId", "LecturaId" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_sesiones_LecturaId",
                table: "sesiones",
                column: "LecturaId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "respuestas");

            migrationBuilder.DropTable(
                name: "asignaciones");

            migrationBuilder.DropTable(
                name: "opciones");

            migrationBuilder.DropTable(
                name: "sesiones");

            migrationBuilder.DropTable(
                name: "preguntas");

            migrationBuilder.DropTable(
                name: "lecturas");
        }
    }
}
