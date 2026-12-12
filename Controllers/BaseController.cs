using System.Security.Claims;
using Bus_ticket_selling_system.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace Bus_ticket_selling_system.Controllers;

/// <summary>
/// Ortak yardımcılar: giriş yapan kullanıcı bilgisi, mesajlar ve açılır liste kaynakları.
/// </summary>
public abstract class BaseController : Controller
{
    protected readonly Db _db;

    protected BaseController(Db db)
    {
        _db = db;
    }

    protected int KullaniciId =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;

    /// <summary>Firma yetkilisi ise kendi firma id'si, değilse null (Admin her şeyi görür).</summary>
    protected int? FirmaId =>
        User.IsInRole("Firma") && int.TryParse(User.FindFirstValue("FirmaId"), out var id) ? id : null;

    protected void Basari(string mesaj) => TempData["Basari"] = mesaj;
    protected void Hata(string mesaj) => TempData["Hata"] = mesaj;

    // ---- Açılır listeler ----
    protected async Task<SelectList> FirmaListesi(int? secili = null)
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            "SELECT company_id, company_name FROM bus_company ORDER BY company_name");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad", secili);
    }

    protected async Task<SelectList> SehirListesi(int? secili = null)
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            "SELECT city_id, city_name FROM city ORDER BY city_name");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad", secili);
    }

    protected async Task<SelectList> TerminalListesi()
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            @"SELECT t.terminal_id, c.city_name || ' - ' || t.terminal_name
                FROM terminal t JOIN city c ON c.city_id = t.city_id
               ORDER BY c.city_name, t.terminal_name");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad");
    }

    protected async Task<SelectList> OtobusTipiListesi()
    {
        var liste = await _db.QueryAsync<string>("SELECT type_name FROM bus_type ORDER BY bus_type_id");
        return new SelectList(liste);
    }

    protected async Task<SelectList> GuzergahListesi()
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            @"SELECT r.route_id,
                     oc.city_name || ' → ' || dc.city_name || ' (' || r.duration_min || ' dk)'
                FROM route r
                JOIN terminal ot ON ot.terminal_id = r.origin_terminal_id
                JOIN city oc     ON oc.city_id     = ot.city_id
                JOIN terminal dt ON dt.terminal_id = r.dest_terminal_id
                JOIN city dc     ON dc.city_id     = dt.city_id
               ORDER BY oc.city_name, dc.city_name");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad");
    }

    /// <summary>Firma yetkilisine yalnızca kendi otobüsleri listelenir.</summary>
    protected async Task<SelectList> OtobusListesi()
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            @"SELECT b.bus_id, b.plate_no || ' - ' || bt.type_name || ' (' || bc.company_name || ')'
                FROM bus b
                JOIN bus_type bt    ON bt.bus_type_id = b.bus_type_id
                JOIN bus_company bc ON bc.company_id  = b.company_id
               WHERE @firma::int IS NULL OR b.company_id = @firma
               ORDER BY bc.company_name, b.plate_no",
            new { firma = FirmaId });
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad");
    }

    protected async Task<SelectList> SeferDurumListesi()
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>(
            "SELECT status_id, status_name FROM trip_status ORDER BY status_id");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad");
    }
}
