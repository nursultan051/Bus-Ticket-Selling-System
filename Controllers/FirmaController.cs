using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

[Authorize(Roles = "Admin")]
public class FirmaController : BaseController
{
    public FirmaController(Db db) : base(db) { }

    public async Task<IActionResult> Index(string? q)
    {
        ViewBag.Q = q;
        var liste = await _db.QueryAsync<Firma>(
            @"SELECT bc.company_id, bc.company_name, bc.phone, bc.email,
                     (SELECT count(*) FROM bus b WHERE b.company_id = bc.company_id) AS otobus_sayisi
                FROM bus_company bc
               WHERE @q::text IS NULL OR bc.company_name ILIKE '%' || @q || '%'
               ORDER BY bc.company_name",
            new { q = string.IsNullOrWhiteSpace(q) ? null : q.Trim() });
        return View(liste);
    }

    public IActionResult Create() => View("Form", new Firma());

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Firma m)
    {
        if (!ModelState.IsValid) return View("Form", m);
        try
        {
            await _db.ExecuteAsync("CALL sp_firma_ekle(@CompanyName, @Phone, @Email, NULL::int)", m);
            Basari("Firma eklendi.");
            return RedirectToAction(nameof(Index));
        }
        catch (Exception ex)
        {
            ModelState.AddModelError("", Db.HataMesaji(ex));
            return View("Form", m);
        }
    }

    public async Task<IActionResult> Edit(int id)
    {
        var m = await _db.QueryFirstOrDefaultAsync<Firma>(
            "SELECT company_id, company_name, phone, email FROM bus_company WHERE company_id = @id", new { id });
        return m == null ? NotFound() : View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Firma m)
    {
        m.CompanyId = id;
        if (!ModelState.IsValid) return View("Form", m);
        try
        {
            await _db.ExecuteAsync("CALL sp_firma_guncelle(@CompanyId, @CompanyName, @Phone, @Email)", m);
            Basari("Firma güncellendi.");
            return RedirectToAction(nameof(Index));
        }
        catch (Exception ex)
        {
            ModelState.AddModelError("", Db.HataMesaji(ex));
            return View("Form", m);
        }
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(int id)
    {
        try
        {
            await _db.ExecuteAsync("CALL sp_firma_sil(@id)", new { id });
            Basari("Firma silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
