using Yukum.Application.Offers;
using Yukum.Domain.Listings;

namespace Yukum.UnitTests;

// Taşımacı teslimden sonra işi ne zaman kendisi bitirebilir? (72 saat sınırı)
public class DeliveryApprovalTests
{
    private static readonly DateTime Delivered = new(2026, 12, 22, 9, 0, 0, DateTimeKind.Utc);

    [Theory]
    [InlineData(0, false)]
    [InlineData(71.99, false)]
    [InlineData(72, true)]
    [InlineData(100, true)]
    public void Carrier_waits_72_hours(double hours, bool expected) =>
        Assert.Equal(expected, DeliveryApproval.CarrierCanComplete(
            new Offer { Status = OfferStatus.Accepted, Stage = JobStage.Delivered, DeliveredAt = Delivered }, Delivered.AddHours(hours)));

    [Theory]
    [InlineData(OfferStatus.Accepted, JobStage.InTransit)]
    [InlineData(OfferStatus.Completed, JobStage.Delivered)]
    public void Only_an_open_delivered_job_counts(OfferStatus status, JobStage stage) =>
        Assert.False(DeliveryApproval.CarrierCanComplete(new Offer { Status = status, Stage = stage, DeliveredAt = Delivered }, Delivered.AddDays(30)));

    [Fact]
    public void Missing_delivery_time_is_not_enough() =>
        Assert.False(DeliveryApproval.CarrierCanComplete(new Offer { Status = OfferStatus.Accepted, Stage = JobStage.Delivered }, Delivered));
}
