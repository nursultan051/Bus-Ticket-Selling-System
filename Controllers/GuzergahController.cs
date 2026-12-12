using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

[Authorize(Roles = "Admin")]
public class GuzergahController : BaseController
{
    public GuzergahController(Db db) : base(db) { }

    public async Task<IActionResult> Index()
    {
        var liste = await _db.QueryAsync<Guzergah>(
            @"SELECT r.route_id, r.origin_terminal_id, r.dest_terminal_id, r.distance_km, r.duration_min,
                     oc.city_name AS kalkis, ot.terminal_name AS kalkis_terminal,
                     dc.city_name AS varis,  dt.terminal_name AS varis_terminal,
                     (SELECT count(*) FROM trip t WHERE t.route_id = r.route_id) AS sefer_sayisi
                FROM route r
                JOIN terminal ot ON ot.terminal_id = r.origin_terminal_id
                JOIN city oc     ON oc.city_id     = ot.city_id
                JOIN terminal dt ON dt.terminal_id = r.dest_terminal_id
                JOIN city dc     ON dc.city_id     = dt.city_id
               ORDER BY oc.city_name, dc.city_name");
        return View(liste);
    }

    public async Task<IActionResult> Create()
    {
        ViewBag.Terminaller = await TerminalListesi();
        return View("Form", new Guzergah());
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Guzergah m)
    {
        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    "CALL sp_guzergah_ekle(@OriginTerminalId, @DestTerminalId, @DistanceKm, @DurationMin, NULL::int)", m);
                Basari("Güzergah eklendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        ViewBag.Terminaller = await TerminalListesi();
        return View("Form", m);
    }

    public async Task<IActionResult> Edit(int id)
    {
        var m = await _db.QueryFirstOrDefaultAsync<Guzergah>(
            "SELECT route_id, origin_terminal_id, dest_terminal_id, distance_km, duration_min FROM route WHERE route_id = @id",
            new { id });
        if (m == null) return NotFound();
        ViewBag.Terminaller = await TerminalListesi();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Guzergah m)
    {
        m.RouteId = id;
        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    "CALL sp_guzergah_guncelle(@RouteId, @OriginTerminalId, @DestTerminalId, @DistanceKm, @DurationMin)", m);
                Basari("Güzergah güncellendi.");
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        ViewBag.Terminaller = await TerminalListesi();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(int id)
    {
        try
        {
            await _db.ExecuteAsync("CALL sp_guzergah_sil(@id)", new { id });
            Basari("Güzergah silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
