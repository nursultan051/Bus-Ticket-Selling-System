using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

/// <summary>Admin tüm otobüsleri, firma yetkilisi yalnızca kendi firmasının otobüslerini yönetir.</summary>
[Authorize(Roles = "Admin,Firma")]
public class OtobusController : BaseController
{
    public OtobusController(Db db) : base(db) { }

    private const string ListeSql =
        @"SELECT b.bus_id, b.plate_no, bt.type_name, b.company_id, bc.company_name,
                 (SELECT count(*) FROM seat s WHERE s.bus_id = b.bus_id) AS koltuk_sayisi,
                 (SELECT count(*) FROM trip t WHERE t.bus_id = b.bus_id) AS sefer_sayisi
            FROM bus b
            JOIN bus_type bt    ON bt.bus_type_id = b.bus_type_id
            JOIN bus_company bc ON bc.company_id  = b.company_id";

    public async Task<IActionResult> Index()
    {
        var liste = await _db.QueryAsync<Otobus>(
            ListeSql + " WHERE @firma::int IS NULL OR b.company_id = @firma ORDER BY bc.company_name, b.plate_no",
            new { firma = FirmaId });
        return View(liste);
    }

    private async Task<Otobus?> Getir(int id)
    {
        var m = await _db.QueryFirstOrDefaultAsync<Otobus>(ListeSql + " WHERE b.bus_id = @id", new { id });
        // firma yetkilisi başka firmanın otobüsüne erişemez
        if (m != null && FirmaId.HasValue && m.CompanyId != FirmaId) return null;
        return m;
    }

    private async Task ListeleriDoldur()
    {
        ViewBag.Tipler = await OtobusTipiListesi();
        ViewBag.Firmalar = await FirmaListesi();
    }

    public async Task<IActionResult> Create()
    {
        await ListeleriDoldur();
        return View("Form", new Otobus { TypeName = "2+1", CompanyId = FirmaId });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Otobus m)
    {
        if (FirmaId.HasValue) m.CompanyId = FirmaId;
        if (m.CompanyId == null) ModelState.AddModelError(nameof(m.CompanyId), "Firma seçin.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync("CALL sp_otobus_ekle(@PlateNo, @TypeName, @CompanyId, NULL::int)", m);
                Basari("Otobüs eklendi, koltukları otomatik oluşturuldu.");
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
        var m = await Getir(id);
        if (m == null) return NotFound();
        await ListeleriDoldur();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Otobus m)
    {
        if (await Getir(id) == null) return NotFound();
        m.BusId = id;
        if (FirmaId.HasValue) m.CompanyId = FirmaId;
        if (m.CompanyId == null) ModelState.AddModelError(nameof(m.CompanyId), "Firma seçin.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync("CALL sp_otobus_guncelle(@BusId, @PlateNo, @TypeName, @CompanyId)", m);
                Basari("Otobüs güncellendi.");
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
    public async Task<IActionResult> Delete(int id)
    {
        if (await Getir(id) == null) return NotFound();
        try
        {
            await _db.ExecuteAsync("CALL sp_otobus_sil(@id)", new { id });
            Basari("Otobüs silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
