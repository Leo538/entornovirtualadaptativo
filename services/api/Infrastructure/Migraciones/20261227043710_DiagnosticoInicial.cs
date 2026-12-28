using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class DiagnosticoInicial : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_sesiones_EstudianteId_LecturaId",
                table: "sesiones");

            migrationBuilder.AddColumn<string>(
                name: "Tipo",
                table: "sesiones",
                type: "text",
                nullable: false,
                defaultValue: "Practica");

            migrationBuilder.CreateIndex(
                name: "IX_sesiones_EstudianteId",
                table: "sesiones",
                column: "EstudianteId",
                unique: true,
                filter: "\"Tipo\" = 'Diagnostico'");

            migrationBuilder.CreateIndex(
                name: "IX_sesiones_EstudianteId_LecturaId",
                table: "sesiones",
                columns: new[] { "EstudianteId", "LecturaId" },
                unique: true,
                filter: "\"Tipo\" = 'Practica'");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_sesiones_EstudianteId",
                table: "sesiones");

            migrationBuilder.DropIndex(
                name: "IX_sesiones_EstudianteId_LecturaId",
                table: "sesiones");

            migrationBuilder.DropColumn(
                name: "Tipo",
                table: "sesiones");

            migrationBuilder.CreateIndex(
                name: "IX_sesiones_EstudianteId_LecturaId",
                table: "sesiones",
                columns: new[] { "EstudianteId", "LecturaId" },
                unique: true);
        }
    }
}
