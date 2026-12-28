using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class MotorAdaptativo : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "decisiones_adaptativas",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    DiagnosticoId = table.Column<Guid>(type: "uuid", nullable: false),
                    SesionId = table.Column<Guid>(type: "uuid", nullable: true),
                    Habilidad = table.Column<string>(type: "text", nullable: false),
                    Dificultad = table.Column<int>(type: "integer", nullable: false),
                    Regla = table.Column<string>(type: "text", nullable: false),
                    Motivo = table.Column<string>(type: "text", nullable: false),
                    Evidencia = table.Column<string>(type: "jsonb", nullable: false),
                    CreadaEn = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false),
                    Vigente = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_decisiones_adaptativas", x => x.Id);
                    table.ForeignKey(
                        name: "FK_decisiones_adaptativas_sesiones_DiagnosticoId",
                        column: x => x.DiagnosticoId,
                        principalTable: "sesiones",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_decisiones_adaptativas_sesiones_SesionId",
                        column: x => x.SesionId,
                        principalTable: "sesiones",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_decisiones_adaptativas_DiagnosticoId",
                table: "decisiones_adaptativas",
                column: "DiagnosticoId",
                unique: true,
                filter: "\"Vigente\"");

            migrationBuilder.CreateIndex(
                name: "IX_decisiones_adaptativas_SesionId",
                table: "decisiones_adaptativas",
                column: "SesionId",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "decisiones_adaptativas");
        }
    }
}
