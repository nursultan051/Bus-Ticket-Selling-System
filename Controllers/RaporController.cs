using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

/// <summary>
/// Raporlar: vw_firma_gelir, vw_sefer_doluluk, fn_rapor_populer_guzergah, fn_rapor_gunluk_satis.
/// Firma yetkilisi yalnızca kendi firmasının verilerini görür.
/// </summary>
[Authorize(Roles = "Admin,Firma")]
public class RaporController : BaseController
{
    public RaporController(Db db) : base(db) { }

    public async Task<IActionResult> Index()
    {
        var p = new { firma = FirmaId };
        var vm = new RaporViewModel
        {
            FirmaGelirleri = (await _db.QueryAsync<FirmaGelir>(
                @"SELECT * FROM vw_firma_gelir
                   WHERE @firma::int IS NULL OR company_id = @firma
                   ORDER BY toplam_gelir DESC", p)).ToList(),
            Guzergahlar = (await _db.QueryAsync<PopulerGuzergah>(
                "SELECT * FROM fn_rapor_populer_guzergah(@firma::int)", p)).ToList(),
            GunlukSatislar = (await _db.QueryAsync<GunlukSatis>(
                "SELECT * FROM fn_rapor_gunluk_satis(@firma::int) LIMIT 30", p)).ToList(),
            Seferler = (await _db.QueryAsync<SeferSatir>(
                @"SELECT * FROM vw_sefer_doluluk
                   WHERE (@firma::int IS NULL OR company_id = @firma) AND status_id <> 4
                   ORDER BY doluluk_yuzde DESC NULLS LAST, departure_time
                   LIMIT 20", p)).ToList()
        };
        return View(vm);
    }
}
