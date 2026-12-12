using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

[Authorize(Roles = "Admin")]
public class TerminalController : BaseController
{
    public TerminalController(Db db) : base(db) { }

    public async Task<IActionResult> Index()
    {
        var liste = await _db.QueryAsync<Terminal>(
            @"SELECT t.terminal_id, t.terminal_name, t.address, t.city_id, c.city_name
                FROM terminal t JOIN city c ON c.city_id = t.city_id
               ORDER BY c.city_name, t.terminal_name");
        return View(liste);
    }

    public async Task<IActionResult> Create()
    {
        ViewBag.Sehirler = await SehirListesi();
        return View("Form", new Terminal());
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Terminal m)
    {
        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync("CALL sp_terminal_ekle(@TerminalName, @Address, @CityId, NULL::int)", m);
                Basari("Terminal eklendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        ViewBag.Sehirler = await SehirListesi();
        return View("Form", m);
    }

    public async Task<IActionResult> Edit(int id)
    {
        var m = await _db.QueryFirstOrDefaultAsync<Terminal>(
            "SELECT terminal_id, terminal_name, address, city_id FROM terminal WHERE terminal_id = @id", new { id });
        if (m == null) return NotFound();
        ViewBag.Sehirler = await SehirListesi();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Terminal m)
    {
        m.TerminalId = id;
        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync("CALL sp_terminal_guncelle(@TerminalId, @TerminalName, @Address, @CityId)", m);
                Basari("Terminal güncellendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        ViewBag.Sehirler = await SehirListesi();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(int id)
    {
        try
        {
            await _db.ExecuteAsync("CALL sp_terminal_sil(@id)", new { id });
            Basari("Terminal silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
