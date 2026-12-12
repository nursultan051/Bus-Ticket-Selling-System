using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

/// <summary>Sefer yönetimi. Firma yetkilisi yalnızca kendi otobüslerinin seferlerini görür.</summary>
[Authorize(Roles = "Admin,Firma")]
public class SeferController : BaseController
{
    public SeferController(Db db) : base(db) { }

    public async Task<IActionResult> Index(int? durum, bool gecmis = false)
    {
        ViewBag.Durum = durum;
        ViewBag.Gecmis = gecmis;
        ViewBag.Durumlar = await SeferDurumListesi();
        var liste = await _db.QueryAsync<SeferSatir>(
            @"SELECT * FROM vw_sefer_doluluk
               WHERE (@firma::int IS NULL OR company_id = @firma)
                 AND (@durum::int IS NULL OR status_id = @durum)
                 AND (@gecmis OR departure_time >= CURRENT_DATE)
               ORDER BY departure_time",
            new { firma = FirmaId, durum, gecmis });
        return View(liste);
    }

    /// <summary>Sefer bu kullanıcıya ait mi (firma kontrolü)?</summary>
    private async Task<bool> Erisebilir(int tripId)
    {
        var firma = await _db.QueryFirstOrDefaultAsync<int?>(
            "SELECT b.company_id FROM trip t JOIN bus b ON b.bus_id = t.bus_id WHERE t.trip_id = @tripId",
            new { tripId });
        return firma != null && (!FirmaId.HasValue || firma == FirmaId);
    }

    private async Task<bool> OtobusErisebilir(int? busId)
    {
        if (busId == null) return false;
        var firma = await _db.QueryFirstOrDefaultAsync<int?>(
            "SELECT company_id FROM bus WHERE bus_id = @busId", new { busId });
        return firma != null && (!FirmaId.HasValue || firma == FirmaId);
    }

    private async Task ListeleriDoldur()
    {
        ViewBag.Guzergahlar = await GuzergahListesi();
        ViewBag.Otobusler = await OtobusListesi();
        ViewBag.Durumlar = await SeferDurumListesi();
    }

    public async Task<IActionResult> Create()
    {
        await ListeleriDoldur();
        var yarin = DateTime.Today.AddDays(1).AddHours(9);
        return View("Form", new SeferForm { DepartureTime = yarin });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(SeferForm m)
    {
        if (!await OtobusErisebilir(m.BusId))
            ModelState.AddModelError(nameof(m.BusId), "Geçerli bir otobüs seçin.");
        if (m.DepartureTime.HasValue && m.DepartureTime <= DateTime.Now)
            ModelState.AddModelError(nameof(m.DepartureTime), "Kalkış zamanı ileri bir tarih olmalı.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    "CALL sp_sefer_ekle(@RouteId, @BusId, @DepartureTime, @Price, @PlatformNo, NULL::int)", m);
                Basari("Sefer eklendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        await ListeleriDoldur();
        return View("Form", m);
    }

    public async Task<IActionResult> Edit(int id)
    {
        if (!await Erisebilir(id)) return NotFound();
        var m = await _db.QueryFirstOrDefaultAsync<SeferForm>(
            "SELECT trip_id, route_id, bus_id, departure_time, price, platform_no, status_id FROM trip WHERE trip_id = @id",
            new { id });
        if (m == null) return NotFound();
        await ListeleriDoldur();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, SeferForm m)
    {
        if (!await Erisebilir(id)) return NotFound();
        m.TripId = id;
        if (!await OtobusErisebilir(m.BusId))
            ModelState.AddModelError(nameof(m.BusId), "Geçerli bir otobüs seçin.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    "CALL sp_sefer_guncelle(@TripId, @RouteId, @BusId, @DepartureTime, @Price, @PlatformNo, @StatusId)", m);
                Basari("Sefer güncellendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        await ListeleriDoldur();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Iptal(int id)
    {
        if (!await Erisebilir(id)) return NotFound();
        try
        {
            await _db.ExecuteAsync("CALL sp_sefer_iptal(@id)", new { id });
            Basari("Sefer iptal edildi. Satılmış biletler trigger ile otomatik iptal edildi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(int id)
    {
        if (!await Erisebilir(id)) return NotFound();
        try
        {
            await _db.ExecuteAsync("CALL sp_sefer_sil(@id)", new { id });
            Basari("Sefer silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }

    /// <summary>Seferin yolcu listesi</summary>
    public async Task<IActionResult> Yolcular(int id)
    {
        if (!await Erisebilir(id)) return NotFound();
        ViewBag.Sefer = await _db.QueryFirstOrDefaultAsync<SeferSatir>(
            "SELECT * FROM vw_sefer_doluluk WHERE trip_id = @id", new { id });
        var liste = await _db.QueryAsync<SeferYolcu>(
            @"SELECT k.ticket_id, s.seat_no, p.tc_no,
                     p.first_name || ' ' || p.last_name AS yolcu,
                     u.first_name || ' ' || u.last_name AS alan_kullanici,
                     k.paid_price, k.purchase_date, k.status_id, ts.status_name
                FROM ticket k
                JOIN seat s           ON s.seat_id      = k.seat_id
                JOIN passenger p      ON p.passenger_id = k.passenger_id
                JOIN users u          ON u.user_id      = k.user_id
                JOIN ticket_status ts ON ts.status_id   = k.status_id
               WHERE k.trip_id = @id
               ORDER BY s.seat_no, k.purchase_date",
            new { id });
        return View(liste);
    }

    /// <summary>Yetkili tarafından bilet iptali (sahiplik kontrolü yapılmaz: p_user_id = NULL)</summary>
    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> BiletIptal(int id, int ticketId)
    {
        if (!await Erisebilir(id)) return NotFound();
        var biletBuSeferde = await _db.ExecuteScalarAsync<bool>(
            "SELECT EXISTS (SELECT 1 FROM ticket WHERE ticket_id = @ticketId AND trip_id = @id)", new { ticketId, id });
        if (!biletBuSeferde) return NotFound();
        try
        {
            await _db.ExecuteAsync("CALL sp_bilet_iptal(@ticketId, NULL::int)", new { ticketId });
            Basari($"{ticketId} numaralı bilet iptal edildi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Yolcular), new { id });
    }
}
