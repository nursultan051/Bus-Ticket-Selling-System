using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

/// <summary>Yolcu akışı: sefer arama → koltuk seçimi → bilet alma → biletlerim → iptal.</summary>
public class BiletController : BaseController
{
    public BiletController(Db db) : base(db) { }

    private async Task<List<string>> Sehirler() =>
        (await _db.QueryAsync<string>("SELECT city_name FROM city ORDER BY city_name")).ToList();

    /// <summary>Sefer arama (giriş gerekmez) — fn_sefer_ara</summary>
    public async Task<IActionResult> Ara(SeferAramaViewModel m)
    {
        m.Sehirler = await Sehirler();
        if (!string.IsNullOrEmpty(m.Kalkis) && !string.IsNullOrEmpty(m.Varis))
        {
            if (m.Kalkis == m.Varis)
            {
                ModelState.AddModelError("", "Kalkış ve varış şehri aynı olamaz.");
            }
            else
            {
                try
                {
                    m.Sonuclar = (await _db.QueryAsync<SeferAramaSonuc>(
                        "SELECT * FROM fn_sefer_ara(@Kalkis, @Varis, @Tarih::date)",
                        new { m.Kalkis, m.Varis, Tarih = m.Tarih?.Date })).ToList();
                }
                catch (Exception ex)
                {
                    ModelState.AddModelError("", Db.HataMesaji(ex));
                }
            }
        }
        return View(m);
    }

    private async Task<KoltukSecimViewModel?> KoltukModeli(int tripId)
    {
        var sefer = await _db.QueryFirstOrDefaultAsync<SeferSatir>(
            "SELECT * FROM vw_sefer_doluluk WHERE trip_id = @tripId", new { tripId });
        if (sefer == null) return null;

        return new KoltukSecimViewModel
        {
            Sefer = sefer,
            OtobusTipi = await _db.ExecuteScalarAsync<string>(
                @"SELECT bt.type_name FROM trip t JOIN bus b ON b.bus_id = t.bus_id
                    JOIN bus_type bt ON bt.bus_type_id = b.bus_type_id WHERE t.trip_id = @tripId",
                new { tripId }) ?? "",
            Koltuklar = (await _db.QueryAsync<KoltukDurum>(
                "SELECT * FROM fn_koltuk_durumu(@tripId)", new { tripId })).ToList(),
            Form = new BiletAlForm { TripId = tripId }
        };
    }

    /// <summary>Koltuk seçim ekranı — fn_koltuk_durumu</summary>
    public async Task<IActionResult> Koltuk(int id)
    {
        var vm = await KoltukModeli(id);
        if (vm == null) return NotFound();

        // giriş yapmış kullanıcının adı yolcu alanlarına önceden yazılır
        if (User.Identity?.IsAuthenticated == true)
        {
            var u = await _db.QueryFirstOrDefaultAsync<(string Ad, string Soyad)>(
                "SELECT first_name, last_name FROM users WHERE user_id = @id", new { id = KullaniciId });
            vm.Form.FirstName = u.Ad ?? "";
            vm.Form.LastName = u.Soyad ?? "";
        }
        return View(vm);
    }

    /// <summary>Bilet satın alma — sp_bilet_al (trigger'lar: trg_bilet_kontrol, trg_bilet_log)</summary>
    [Authorize]
    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Satinal([Bind(Prefix = "Form")] BiletAlForm f)
    {
        if (ModelState.IsValid)
        {
            try
            {
                var ticketId = await _db.ExecuteScalarAsync<int>(
                    "CALL sp_bilet_al(@uid, @TripId, @SeatNo, @TcNo, @FirstName, @LastName, NULL::int)",
                    new { uid = KullaniciId, f.TripId, f.SeatNo, f.TcNo, FirstName = f.FirstName.Trim(), LastName = f.LastName.Trim() });
                Basari($"Biletiniz alındı. Bilet no: {ticketId}, koltuk: {f.SeatNo}. İyi yolculuklar!");
                return RedirectToAction(nameof(Biletlerim));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }

        var vm = await KoltukModeli(f.TripId);
        if (vm == null) return NotFound();
        vm.Form = f;
        return View("Koltuk", vm);
    }

    /// <summary>Kullanıcının biletleri — fn_kullanici_biletleri</summary>
    [Authorize]
    public async Task<IActionResult> Biletlerim()
    {
        var liste = await _db.QueryAsync<BiletSatir>(
            "SELECT * FROM fn_kullanici_biletleri(@id)", new { id = KullaniciId });
        return View(liste);
    }

    /// <summary>Kullanıcının kendi biletini iptali — sp_bilet_iptal (sahiplik kontrolü SP içinde)</summary>
    [Authorize]
    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Iptal(int id)
    {
        try
        {
            await _db.ExecuteAsync("CALL sp_bilet_iptal(@id, @uid)", new { id, uid = KullaniciId });
            Basari($"{id} numaralı bilet iptal edildi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Biletlerim));
    }
}
