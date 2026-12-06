using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace RecetasApi.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddArchivado : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "ArchivedAt",
                table: "Recetas",
                type: "TEXT",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsArchived",
                table: "Recetas",
                type: "INTEGER",
                nullable: false,
                defaultValue: false);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ArchivedAt",
                table: "Recetas");

            migrationBuilder.DropColumn(
                name: "IsArchived",
                table: "Recetas");
        }
    }
}
