using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

[Authorize(Roles = "Admin")]
public class SehirController : BaseController
{
    public SehirController(Db db) : base(db) { }

    public async Task<IActionResult> Index()
    {
        var liste = await _db.QueryAsync<Sehir>(
            @"SELECT c.city_id, c.city_name,
                     (SELECT count(*) FROM terminal t WHERE t.city_id = c.city_id) AS terminal_sayisi
                FROM city c ORDER BY c.city_name");
        return View(liste);
    }

    public IActionResult Create() => View("Form", new Sehir());

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Sehir m)
    {
        if (!ModelState.IsValid) return View("Form", m);
        try
        {
            await _db.ExecuteAsync("CALL sp_sehir_ekle(@CityName, NULL::int)", m);
            Basari("Şehir eklendi.");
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
        var m = await _db.QueryFirstOrDefaultAsync<Sehir>(
            "SELECT city_id, city_name FROM city WHERE city_id = @id", new { id });
        return m == null ? NotFound() : View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Sehir m)
    {
        m.CityId = id;
        if (!ModelState.IsValid) return View("Form", m);
        try
        {
            await _db.ExecuteAsync("CALL sp_sehir_guncelle(@CityId, @CityName)", m);
            Basari("Şehir güncellendi.");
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
            await _db.ExecuteAsync("CALL sp_sehir_sil(@id)", new { id });
            Basari("Şehir silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
