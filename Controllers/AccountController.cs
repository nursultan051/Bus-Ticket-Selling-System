using System.Security.Claims;
using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

public class AccountController : Controller
{
    private readonly Db _db;

    public AccountController(Db db)
    {
        _db = db;
    }

    // veritabanındaki role_id -> uygulamadaki rol adı
    private static string RolAdi(int rolId) => rolId switch
    {
        1 => "Admin",
        2 => "Firma",
        _ => "Yolcu"
    };

    [HttpGet]
    public IActionResult Login(string? returnUrl = null)
    {
        if (User.Identity?.IsAuthenticated == true)
            return RedirectToAction("Index", "Home");

        ViewBag.ReturnUrl = returnUrl;
        return View(new LoginViewModel());
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Login(LoginViewModel m, string? returnUrl = null)
    {
        ViewBag.ReturnUrl = returnUrl;
        if (!ModelState.IsValid) return View(m);

        KullaniciBilgi? u;
        try
        {
            // PostgreSQL fonksiyonu: e-posta + şifre doğruysa 1 satır döner
            u = await _db.QueryFirstOrDefaultAsync<KullaniciBilgi>(
                @"SELECT kullanici_id AS KullaniciId, rol_id AS RolId, ad AS Ad,
                         soyad AS Soyad, firma_id AS FirmaId
                    FROM fn_giris_kontrol(@Email, @Sifre)",
                new { m.Email, m.Sifre });
        }
        catch (Exception ex)
        {
            ModelState.AddModelError("", Db.HataMesaji(ex));
            return View(m);
        }

        if (u == null)
        {
            ModelState.AddModelError("", "E-posta veya şifre hatalı.");
            return View(m);
        }

        var claims = new List<Claim>
        {
            new Claim(ClaimTypes.NameIdentifier, u.KullaniciId.ToString()),
            new Claim(ClaimTypes.Name, $"{u.Ad} {u.Soyad}"),
            new Claim(ClaimTypes.Role, RolAdi(u.RolId))
        };
        if (u.FirmaId.HasValue)
            claims.Add(new Claim("FirmaId", u.FirmaId.Value.ToString()));

        var kimlik = new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme);
        await HttpContext.SignInAsync(
            CookieAuthenticationDefaults.AuthenticationScheme,
            new ClaimsPrincipal(kimlik));

        if (!string.IsNullOrEmpty(returnUrl) && Url.IsLocalUrl(returnUrl))
            return Redirect(returnUrl);

        return RedirectToAction("Index", "Home");
    }

    [HttpGet]
    public IActionResult Register()
    {
        if (User.Identity?.IsAuthenticated == true)
            return RedirectToAction("Index", "Home");
        return View(new RegisterViewModel());
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Register(RegisterViewModel m)
    {
        if (!ModelState.IsValid) return View(m);

        try
        {
            // Stored procedure: yeni yolcu (rol 3) kaydı, şifre veritabanında bcrypt ile saklanır
            await _db.ExecuteScalarAsync<int>(
                "CALL sp_yolcu_kayit(@ad, @soyad, @email, @tel, @sifre, NULL::int)",
                new { ad = m.Ad, soyad = m.Soyad, email = m.Email, tel = m.Telefon, sifre = m.Sifre });
        }
        catch (Exception ex)
        {
            ModelState.AddModelError("", Db.HataMesaji(ex));
            return View(m);
        }

        TempData["Basari"] = "Kayıt tamamlandı. Şimdi giriş yapabilirsiniz.";
        return RedirectToAction(nameof(Login));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Logout()
    {
        await HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        return RedirectToAction("Index", "Home");
    }

    [AllowAnonymous]
    public IActionResult Denied() => View();

    private int KullaniciId =>
        int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;

    [Authorize]
    public async Task<IActionResult> Profil()
    {
        var m = await _db.QueryFirstOrDefaultAsync<ProfilViewModel>(
            "SELECT email, first_name, last_name, phone FROM users WHERE user_id = @id", new { id = KullaniciId });
        if (m == null) return NotFound();
        ViewBag.Sifre = new SifreDegistirViewModel();
        return View(m);
    }

    [Authorize]
    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Profil(ProfilViewModel m)
    {
        m.Email = await _db.ExecuteScalarAsync<string>(
            "SELECT email FROM users WHERE user_id = @id", new { id = KullaniciId }) ?? "";
        if (ModelState.IsValid)
        {
            try
            {
                await _db.ExecuteAsync("CALL sp_profil_guncelle(@id, @FirstName, @LastName, @Phone)",
                    new { id = KullaniciId, m.FirstName, m.LastName, m.Phone });

                // menüde görünen adı güncellemek için oturum yenilenir
                var kimlik = (ClaimsIdentity)User.Identity!;
                var eski = kimlik.FindFirst(ClaimTypes.Name);
                if (eski != null) kimlik.RemoveClaim(eski);
                kimlik.AddClaim(new Claim(ClaimTypes.Name, $"{m.FirstName} {m.LastName}"));
                await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, new ClaimsPrincipal(kimlik));

                TempData["Basari"] = "Profil bilgileriniz güncellendi.";
                return RedirectToAction(nameof(Profil));
            }
            catch (Exception ex)
            {
                ModelState.AddModelError("", Db.HataMesaji(ex));
            }
        }
        ViewBag.Sifre = new SifreDegistirViewModel();
        return View(m);
    }

    [Authorize]
    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> SifreDegistir(SifreDegistirViewModel s)
    {
        if (!ModelState.IsValid)
        {
            TempData["Hata"] = string.Join(" ", ModelState.Values.SelectMany(v => v.Errors).Select(e => e.ErrorMessage));
            return RedirectToAction(nameof(Profil));
        }
        try
        {
            await _db.ExecuteAsync("CALL sp_sifre_degistir(@id, @EskiSifre, @YeniSifre)",
                new { id = KullaniciId, s.EskiSifre, s.YeniSifre });
            TempData["Basari"] = "Şifreniz değiştirildi.";
        }
        catch (Exception ex)
        {
            TempData["Hata"] = Db.HataMesaji(ex);
        }
        return RedirectToAction(nameof(Profil));
    }
}
