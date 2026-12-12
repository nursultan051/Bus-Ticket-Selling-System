using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace Bus_ticket_selling_system.Controllers;

[Authorize(Roles = "Admin")]
public class KullaniciController : BaseController
{
    public KullaniciController(Db db) : base(db) { }

    public async Task<IActionResult> Index(int? rol, string? q)
    {
        ViewBag.Rol = rol;
        ViewBag.Q = q;
        ViewBag.Roller = await RolListesi();
        var liste = await _db.QueryAsync<Kullanici>(
            @"SELECT u.user_id, u.role_id, u.first_name, u.last_name, u.email, u.phone, u.company_id,
                     r.role_name, bc.company_name
                FROM users u
                JOIN role r ON r.role_id = u.role_id
                LEFT JOIN bus_company bc ON bc.company_id = u.company_id
               WHERE (@rol::int IS NULL OR u.role_id = @rol)
                 AND (@q::text IS NULL OR u.first_name || ' ' || u.last_name || ' ' || u.email ILIKE '%' || @q || '%')
               ORDER BY u.role_id, u.first_name, u.last_name",
            new { rol, q = string.IsNullOrWhiteSpace(q) ? null : q.Trim() });
        return View(liste);
    }

    private async Task<SelectList> RolListesi()
    {
        var liste = await _db.QueryAsync<(int Id, string Ad)>("SELECT role_id, role_name FROM role ORDER BY role_id");
        return new SelectList(liste.Select(x => new { x.Id, x.Ad }), "Id", "Ad");
    }

    private async Task ListeleriDoldur()
    {
        ViewBag.Roller = await RolListesi();
        ViewBag.Firmalar = await FirmaListesi();
    }

    public async Task<IActionResult> Create()
    {
        await ListeleriDoldur();
        return View("Form", new Kullanici());
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(Kullanici m)
    {
        if (string.IsNullOrEmpty(m.Password))
            ModelState.AddModelError(nameof(m.Password), "Şifre zorunlu.");
        if (m.RoleId == 2 && m.CompanyId == null)
            ModelState.AddModelError(nameof(m.CompanyId), "Firma yetkilisi için firma seçin.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    "CALL sp_kullanici_ekle(@RoleId, @FirstName, @LastName, @Email, @Phone, @Password, @CompanyId, NULL::int)", m);
                Basari("Kullanıcı eklendi.");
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
        var m = await _db.QueryFirstOrDefaultAsync<Kullanici>(
            "SELECT user_id, role_id, first_name, last_name, email, phone, company_id FROM users WHERE user_id = @id",
            new { id });
        if (m == null) return NotFound();
        await ListeleriDoldur();
        return View("Form", m);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, Kullanici m)
    {
        m.UserId = id;
        if (m.RoleId == 2 && m.CompanyId == null)
            ModelState.AddModelError(nameof(m.CompanyId), "Firma yetkilisi için firma seçin.");

        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync(
                    @"CALL sp_kullanici_guncelle(@UserId, @RoleId, @FirstName, @LastName, @Email,
                                                 @Phone, @CompanyId, @Password)", m);
                Basari("Kullanıcı güncellendi.");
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
        if (id == KullaniciId)
        {
            Hata("Kendi hesabınızı silemezsiniz.");
            return RedirectToAction(nameof(Index));
        }
        try
        {
            await _db.ExecuteAsync("CALL sp_kullanici_sil(@id)", new { id });
            Basari("Kullanıcı silindi.");
        }
        catch (Exception ex)
        {
            Hata(Db.HataMesaji(ex));
        }
        return RedirectToAction(nameof(Index));
    }
}
