using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Archivo.Infrastructure.Migraciones
{
    /// <inheritdoc />
    public partial class EvidenciaTextual : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int[]>(
                name: "Fragmentos",
                table: "respuestas",
                type: "integer[]",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "Tarea",
                table: "asignaciones",
                type: "integer",
                nullable: false,
                defaultValue: 0);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "Fragmentos",
                table: "respuestas");

            migrationBuilder.DropColumn(
                name: "Tarea",
                table: "asignaciones");
        }
    }
}
