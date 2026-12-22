using Yukum.Domain.Listings;

namespace Yukum.Application.Offers;

// TESLİM ONAYI KURALI (22 Aralık) — TEK YERDE
// NEDEN: Taşımacı hem "Teslim ettim" hem "İşi Bitir" diyebiliyordu; yani yükü götürmeden işi tek başına kapatabilirdi. İleride ödeme de
//   "iş bitti"ye bağlanacağı için bu, parayı kendi kendine serbest bırakmak olurdu.
// KURAL: teslimden sonra işi Yük Veren bitirir (= "teslim aldım" onayı). Yük Veren hiç yanıt vermezse Taşımacı sonsuza dek takılmasın
//   (açık iş varken hesap da silinemez) diye 72 saat sonra Taşımacı da bitirebilir.
// KULLANAN: CompleteOfferHandler (kuralı uygular) · GetMyOffersHandler (CarrierOfferDto.CanComplete → iOS menüsü)
/// <summary>Teslim edilen işi kimin, ne zaman bitirebileceği.</summary>
public static class DeliveryApproval
{
    /// <summary>Yük Veren'in onay süresi; dolunca Taşımacı da işi bitirebilir.</summary>
    public static readonly TimeSpan Window = TimeSpan.FromHours(72);

    /// <summary>Taşımacı bu işi şu an bitirebilir mi? Kabul edilmiş + teslim edilmiş + onay süresi dolmuş olmalı.</summary>
    public static bool CarrierCanComplete(Offer offer, DateTime utcNow) =>
        offer.Status == OfferStatus.Accepted && offer.Stage == JobStage.Delivered
        && offer.DeliveredAt is { } deliveredAt && utcNow >= deliveredAt + Window;
}
