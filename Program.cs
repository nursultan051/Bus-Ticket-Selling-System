using Bus_ticket_selling_system.Data;
using Microsoft.AspNetCore.Authentication.Cookies;

// Dapper: company_name -> CompanyName gibi alt çizgili kolonları eşle
Dapper.DefaultTypeMap.MatchNamesWithUnderscores = true;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllersWithViews();

// Türkçe karakterler HTML'de &#x15E; gibi kodlanmadan yazılsın
builder.Services.AddWebEncoders(o =>
    o.TextEncoderSettings = new System.Text.Encodings.Web.TextEncoderSettings(System.Text.Unicode.UnicodeRanges.All));

// Veritabanı yardımcı sınıfı (appsettings.json -> ConnectionStrings:Default)
builder.Services.AddSingleton<Db>();

// Çerez (cookie) ile giriş sistemi
builder.Services
    .AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
    .AddCookie(o =>
    {
        o.LoginPath = "/Account/Login";
        o.AccessDeniedPath = "/Account/Denied";
        o.ExpireTimeSpan = TimeSpan.FromHours(8);
    });

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Home/Error");
    app.UseHsts();
}

app.UseHttpsRedirection();

// Türkçe tarih/para biçimi (ondalık ayırıcı virgül: 750,50)
app.UseRequestLocalization(new RequestLocalizationOptions
{
    DefaultRequestCulture = new Microsoft.AspNetCore.Localization.RequestCulture("tr-TR"),
    SupportedCultures = [new System.Globalization.CultureInfo("tr-TR")],
    SupportedUICultures = [new System.Globalization.CultureInfo("tr-TR")]
});

app.UseRouting();

app.UseAuthentication();   // önce kimlik
app.UseAuthorization();    // sonra yetki

app.MapStaticAssets();
app.MapControllerRoute(
        name: "default",
        pattern: "{controller=Home}/{action=Index}/{id?}")
    .WithStaticAssets();

app.Run();
