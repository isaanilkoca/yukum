using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Yukum.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class OfferDeliveredAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "DeliveredAt",
                table: "Offers",
                type: "datetime2",
                nullable: true);

            // Bu sütundan önce teslim edilmiş işler (Stage 3 = Delivered): teslim anı bilinmiyor → son değişiklik zamanı yazılır, yoksa Taşımacı hiç bitiremezdi
            migrationBuilder.Sql("UPDATE Offers SET DeliveredAt = COALESCE(UpdatedAt, CreatedAt) WHERE Stage = 3 AND DeliveredAt IS NULL;");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "DeliveredAt",
                table: "Offers");
        }
    }
}
