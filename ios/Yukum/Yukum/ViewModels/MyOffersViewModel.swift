//
//  MyOffersViewModel.swift
//  Yukum
//

import Foundation
import Observation // Observation [SWIFT]: @Observable özelliğini veren kütüphane

// ┌─ BAĞLANTI HARİTASI: MyOffersViewModel ───────────────────────────────────────────
// │ EKRAN     : Views/MyOffersView (@State private var viewModel) — Taşımacı'nın "Tekliflerim"i; Views/HomeView sağ üst kutu ikonu açar
// │ SERVİS    : Models/Services/Protocols/OfferServicing → OfferService.myOffers / markSeen / hide
// │ MODEL     : CarrierOffer | sohbet için ChatContext
// │ AKIŞ      : View .task → loadAndMarkSeen() → myOffers → offers → pending/history bölümleri | Sil → hide() → load()
// └──────────────────────────────────────────────────────────────────────

// BU SINIF: "Tekliflerim" (Taşımacı) ekranının durumu ve mantığı: teklif listesi, Bekleyenler/Geçmiş bölümleri, silme ve sohbet kuralları, "görüldü" işaretleme
// BAĞLANTI: Views/MyOffersView.swift kullanır | servis: Models/Services/OfferService.swift (OfferServicing sözleşmesi) | sohbet bilgisi: ViewModels/ChatContext.swift
// ⮕ KULLANIM [MyOffersViewModel]: kullanır: MyOffersView › viewModel, MyOffersViewModelTests (test)
@Observable // @Observable [SWIFT]: sınıfı gözlemlenebilir yapar: değişkenleri değişince onları okuyan ekranlar kendiliğinden yenilenir
final class MyOffersViewModel {
    // ⮕ KULLANIM [service]: okur: MyOffersViewModel › load(), MyOffersViewModel › loadAndMarkSeen(), MyOffersViewModel › hide()
    private let service: OfferServicing

    // ⮕ ZİNCİR: Views/MyOffersView: pendingOffers/historyOffers bundan türer | DOLDURAN: load() ← OfferService.myOffers() | MODEL: [CarrierOffer]
    // ⮕ KULLANIM [offers]: okur: MyOffersViewModel › pendingOffers, MyOffersViewModel › historyOffers, MyOffersView › body, MyOffersViewModelTests (test) | YAZAR: MyOffersViewModel › load()
    var offers: [CarrierOffer] = []
    // ⮕ ZİNCİR: Views/MyOffersView: if let errorMessage → kırmızı yazı | load()/hide() catch'leri
    // ⮕ KULLANIM [errorMessage]: YAZAR: MyOffersViewModel › load(), MyOffersViewModel › hide() | okur: MyOffersViewModelTests (test)
    var errorMessage: String?
    // ⮕ ZİNCİR: Views/MyOffersView: .navigationDestination(item: $viewModel.chat) { ChatView(context:) } — dolunca sohbet açılır, nil olunca kapanır | DOLDURAN: openChat(_:)
    // ⮕ KULLANIM [chat]: YAZAR: MyOffersViewModel › openChat() | bağlar(okur+yazar): MyOffersView › body | okur: MyOffersViewModelTests (test)
    var chat: ChatContext? // dolunca ekran sohbeti açar (.navigationDestination(item:)), nil olunca kapanır | NEDEN değişken: List satırında NavigationLink düğmeleri bozar

    // İki bölüm: BEKLEYENLER (karar bekleyen) ve GEÇMİŞ (kabul/red/tamamlanan/iptal) | ana sayfada yalnız dokunulmamış ilanlar kalır, gerisi burada
    // ⮕ ZİNCİR: Views/MyOffersView: Section("Bekleyenler") { ForEach(viewModel.pendingOffers) }
    // ⮕ KULLANIM [pendingOffers]: okur: MyOffersView › body, MyOffersViewModelTests (test)
    var pendingOffers: [CarrierOffer] { offers.filter { $0.status == "Pending" } }
    // ⮕ ZİNCİR: Views/MyOffersView: Section("Geçmiş") { ForEach(viewModel.historyOffers) } — kabul/red/tamamlanan/iptal
    // ⮕ KULLANIM [historyOffers]: okur: MyOffersView › body, MyOffersViewModelTests (test)
    var historyOffers: [CarrierOffer] { offers.filter { $0.status != "Pending" } }

    // ─── KAPSAM (15 Kasım, kullanıcı: "kabul edilen / işlemde olan işler eski tekliflerde değil, DEVAM EDEN İŞLER'de olsun") ───
    // pending: bekleyen teklifler (Tekliflerim) | active: kabul edilmiş, bitmemiş işler (Devam Eden İşler) | history: sonuçlananlar (Geçmiş)
    func offers(in scope: OfferScope) -> [CarrierOffer] { offers.filter { scope.contains(status: $0.status) } }

    init(service: OfferServicing = OfferService()) { self.service = service }

    // KURAL: yalnız BİTMİŞ teklif silinebilir (reddedilen, tamamlanan, iptal edilen) | bekleyen: karar yok | kabul edilen: AKTİF İŞ (API de 409 verir)
    // ⮕ ZİNCİR: Views/MyOffersView: .swipeActions { if viewModel.canHide(offer) { "Sil" } } — yalnız reddedilen/tamamlanan/iptal
    // ⮕ KULLANIM [canHide]: çağırır: MyOffersView › offerRow(), MyOffersViewModelTests (test)
    func canHide(_ offer: CarrierOffer) -> Bool { ["Rejected", "Completed", "Cancelled", "Withdrawn"].contains(offer.status) } // .contains [SWIFT]: içinde var mı diye bakar
    // KURAL: reddedilen teklifte sohbet yok | bekleyen, kabul, tamamlanan, iptalde düğme çıkar (kapalı olanlarda yalnız eski mesajlar okunur/silinir)
    // ⮕ ZİNCİR: Views/MyOffersView: if viewModel.canChat(offer) { "Sohbet" düğmesi } — reddedilende yok
    // ⮕ KULLANIM [canChat]: çağırır: MyOffersView › offerRow(), MyOffersViewModelTests (test)
    func canChat(_ offer: CarrierOffer) -> Bool { !["Rejected", "Withdrawn"].contains(offer.status) } // ! [SWIFT]: tersi | dizide yoksa true

    // ⮕ ZİNCİR: Views/MyOffersView: .refreshable ve hide() sonrası | OfferService.myOffers()
    // ⮕ KULLANIM [load]: çağırır: MyOffersViewModel › loadAndMarkSeen(), MyOffersViewModel › hide(), MyOffersView › body, MyOffersViewModelTests (test)
    func load() async { // async [SWIFT]: bu fonksiyon beklemeli iş yapar (ekranı dondurmaz)
        errorMessage = nil
        do { offers = try await service.myOffers() } // await [SWIFT]: cevap gelene kadar bekle (başka işler çalışmaya devam eder)
        catch { if let message = error.userMessage { errorMessage = message } }
    }

    // loadAndMarkSeen: ekran açılınca | ÖNCE listeyi çek ("Yeni" rozetleri çizilsin), SONRA "görüldü" yap (rozet söner)
    // ⮕ ZİNCİR: Views/MyOffersView: .task | önce load() ("Yeni" rozetleri çizilsin), sonra OfferService.markSeen() (HomeView rozeti söner)
    // ⮕ KULLANIM [loadAndMarkSeen]: çağırır: MyOffersView › body, MyOffersViewModelTests (test)
    func loadAndMarkSeen() async {
        await load()
        try? await service.markSeen() // try?: hata olursa sessiz geç, kritik değil | try? [SWIFT]: hata olursa çökme, nil ver
    }

    // ⮕ ZİNCİR: Views/MyOffersView: Button("Sil") { Task { await viewModel.hide(offer) } } | OfferService.hide(offerId:) sonra load()
    // ⮕ KULLANIM [hide]: çağırır: MyOffersViewModel › hide(), MyOffersView › offerRow(), MyOffersViewModelTests (test)
    func hide(_ offer: CarrierOffer) async {
        errorMessage = nil
        do {
            try await service.hide(offerId: offer.id)
            await load() // silindi, liste yenilenir
        } catch {
            if let message = error.userMessage { errorMessage = message } // örn. "Kabul edilmiş teklif aktif iştir; önce "İşi bitir" denmeli."
        }
    }

    // KURAL: yalnız KARAR BEKLEYEN teklif geri çekilir | kabul edilmişte iş başlamıştır, sunucu 409 verir
    // ZİNCİR: Views/MyOffersView .swipeActions → if viewModel.canWithdraw(offer) { "Geri çek" }
    func canWithdraw(_ offer: CarrierOffer) -> Bool { offer.status == "Pending" }

    // withdraw: önce servise "geri çek" der, başarılıysa listeyi yeniler (teklif Geçmiş bölümüne düşer)
    // ZİNCİR: Views/MyOffersView "Geri çek" ← bu fonksiyon → OfferService.withdraw → POST /api/v1/offers/{id}/withdraw → load()
    // errorMessage: sunucu Türkçe mesaj verirse ekranda kırmızı görünür (hide ile aynı kalıp) | do/catch [SWIFT]: hata olursa catch'e düşer
    func withdraw(_ offer: CarrierOffer) async {
        errorMessage = nil
        do {
            try await service.withdraw(offerId: offer.id)
            await load()
        } catch {
            if let message = error.userMessage { errorMessage = message }
        }
    }

    // waitsForApproval: Taşımacı teslim etti, Yük Veren'in onayı bekleniyor (22 Aralık) | Views/MyOffersView bilgi yazısını bununla gösterir
    func waitsForApproval(_ offer: CarrierOffer) -> Bool {
        offer.status == "Accepted" && offer.stage == "Delivered" && offer.canComplete != true // != true: nil de "henüz bitiremez" sayılır
    }

    // ─── KARŞILIKLI İPTAL (15 Kasım) ─── kurallar sunucuda (backend CancelRequestHandlers); burada yalnız ne zaman düğme çıkacağı
    // canRequestCancel: kabul edilmiş, teslim edilmemiş ve açık talebi olmayan iş
    func canRequestCancel(_ offer: CarrierOffer) -> Bool {
        offer.status == "Accepted" && offer.stage != "Delivered" && offer.cancelRequest == nil
    }
    // Her işlem aynı kalıp: servise söyle → başarılıysa listeyi yenile → hata varsa Türkçe mesaj | -> Bool: ekran animasyonu yalnız başarıda oynatsın
    func requestCancel(_ offer: CarrierOffer, reason: String, note: String?) async -> Bool {
        await run { try await self.service.requestCancel(offerId: offer.id, reason: reason, note: note, reopenListing: nil) }
    }
    func approveCancel(_ offer: CarrierOffer) async -> Bool {
        await run { try await self.service.approveCancel(offerId: offer.id, reopenListing: nil) }
    }
    func rejectCancel(_ offer: CarrierOffer) async -> Bool { await run { try await self.service.rejectCancel(offerId: offer.id) } }
    func withdrawCancel(_ offer: CarrierOffer) async -> Bool { await run { try await self.service.withdrawCancel(offerId: offer.id) } }

    private func run(_ work: @escaping () async throws -> Void) async -> Bool {
        errorMessage = nil
        do { try await work(); await load(); return true }
        catch { if let message = error.userMessage { errorMessage = message }; return false }
    }

    // ─── İş aşaması (yalnız KABUL EDİLMİŞ işte) ───
    // stage: API'nin aşama yazısını JobStage'e çevirir | ?? .notStarted: bilinmeyen yazıda güvenli varsayılan
    func stage(_ offer: CarrierOffer) -> JobStage { JobStage(rawValue: offer.stage) ?? .notStarted }

    // KURAL: yalnız kabul edilmiş işte ve teslim edilmediyse düğme çıkar | sunucu da aynısını denetler (409)
    // ZİNCİR: Views/MyOffersView offerRow: if viewModel.canAdvance(offer) { stage(offer).advanceTitle düğmesi }
    func canAdvance(_ offer: CarrierOffer) -> Bool { offer.status == "Accepted" && stage(offer).advanceTitle != nil }

    // advance: aşamayı bir ilerletir, sonra listeyi yeniler (yeni aşama satırda görünür)
    // ZİNCİR: MyOffersView düğmesi → bu fonksiyon → OfferService.advance → POST /api/v1/offers/{id}/advance → load()
    func advance(_ offer: CarrierOffer) async {
        errorMessage = nil
        do {
            try await service.advance(offerId: offer.id)
            await load()
        } catch {
            if let message = error.userMessage { errorMessage = message }
        }
    }

    // ─── Tutar değiştirme ───
    // editingOffer: tutarı değiştirilen teklif | dolunca View'daki alert açılır, nil olunca kapanır (chat değişkeniyle aynı kalıp)
    // editAmountText: alert'teki TextField'ın yazısı | TextField String ile çalışır, göndermeden önce Int'e çevrilir
    var editingOffer: CarrierOffer?
    var editAmountText = ""

    // KURAL: tutar yalnız karar bekleyen teklifte değişir | sunucu da bekleyen olmayana 409 verir
    func canEditAmount(_ offer: CarrierOffer) -> Bool { offer.status == "Pending" }

    // startEditing: alert'i açar | kutu eski tutarla dolu başlar (kullanıcı sadece düzeltir)
    // ZİNCİR: Views/MyOffersView .swipeActions "Tutarı değiştir" → bu fonksiyon → editingOffer dolar → .alert görünür
    func startEditing(_ offer: CarrierOffer) {
        editAmountText = String(Int(offer.amount)) // Double 48000.0 → Int 48000 → "48000" | String(...) [SWIFT]: sayıdan yazı
        editingOffer = offer
    }

    // saveAmount: yeni tutarı sunucuya gönderir | YENİ UÇ YOK: aynı ilana tekrar teklif = tutar güncelleme (sunucu kuralı)
    // ZİNCİR: alert "Kaydet" → saveAmount(offer) → OfferService.create(listingId:) → POST /api/v1/listings/{listingId}/offers → load()
    // offer parametre olarak GELİR: alert kapanırken editingOffer nil olur, async iş başlarken kaybolmasın diye
    // Doğrulama ListingDetailViewModel ile aynı: sayı olmalı, > 0, en çok maxAmount | guard let [SWIFT]: nil ise erken çık
    func saveAmount(_ offer: CarrierOffer) async {
        guard let amount = Int(editAmountText.trimmingCharacters(in: .whitespaces)), amount > 0 else {
            errorMessage = "Geçerli bir tutar gir."
            return
        }
        guard amount <= ListingDetailViewModel.maxAmount else {
            errorMessage = "Teklif tutarı en fazla 100.000.000 ₺ olabilir."
            return
        }
        errorMessage = nil
        do {
            // note: eski notu aynen yolluyoruz, yoksa sunucu notu siler
            _ = try await service.create(listingId: offer.listingId, CreateOfferRequest(amount: amount, note: offer.note))
            await load()
        } catch {
            if let message = error.userMessage { errorMessage = message } // örn. "Bu ilan artık teklif almıyor."
        }
    }

    // ⮕ ZİNCİR: Views/MyOffersView: Button("Sohbet") { viewModel.openChat(offer) } | chat = ChatContext.forCarrier(offer)
    // ⮕ KULLANIM [openChat]: çağırır: MyOffersView › offerRow(), MyOffersViewModelTests (test)
    func openChat(_ offer: CarrierOffer) { chat = ChatContext.forCarrier(offer) }
}

// Teklif listelerinin kapsamı (iki rol, 15 Kasım) | ⮕ KULLANIM [OfferScope]: MyOffersView (Taşımacı), OldOffersView (Yük Veren), ProfileView
//   Kabul edilmiş iş teslim edilip TAMAMLANANA kadar "Devam Eden"; tamamlanınca, reddedilince, iptal/geri çekilince "Geçmiş".
enum OfferScope {
    case pending, active, history
    func contains(status: String) -> Bool {
        switch self {
        case .pending: status == "Pending"
        case .active: status == "Accepted"
        case .history: !["Pending", "Accepted"].contains(status)
        }
    }
}
