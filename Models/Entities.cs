using System.ComponentModel.DataAnnotations;

namespace Bus_ticket_selling_system.Models;

// Not: Dapper eşlemesi için Program.cs'de MatchNamesWithUnderscores = true
// (company_name -> CompanyName gibi).

public class Firma
{
    public int CompanyId { get; set; }

    [Required(ErrorMessage = "Firma adı zorunlu.")]
    [StringLength(100)]
    [Display(Name = "Firma Adı")]
    public string CompanyName { get; set; } = "";

    [StringLength(20)]
    [Display(Name = "Telefon")]
    public string? Phone { get; set; }

    [EmailAddress(ErrorMessage = "Geçerli bir e-posta girin.")]
    [StringLength(100)]
    [Display(Name = "E-posta")]
    public string? Email { get; set; }

    public long OtobusSayisi { get; set; }
}

public class Sehir
{
    public int CityId { get; set; }

    [Required(ErrorMessage = "Şehir adı zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Şehir Adı")]
    public string CityName { get; set; } = "";

    public long TerminalSayisi { get; set; }
}

public class Terminal
{
    public int TerminalId { get; set; }

    [Required(ErrorMessage = "Terminal adı zorunlu.")]
    [StringLength(100)]
    [Display(Name = "Terminal Adı")]
    public string TerminalName { get; set; } = "";

    [StringLength(255)]
    [Display(Name = "Adres")]
    public string? Address { get; set; }

    [Required(ErrorMessage = "Şehir seçin.")]
    [Display(Name = "Şehir")]
    public int? CityId { get; set; }

    public string? CityName { get; set; }
}

public class Guzergah
{
    public int RouteId { get; set; }

    [Required(ErrorMessage = "Kalkış terminali seçin.")]
    [Display(Name = "Kalkış Terminali")]
    public int? OriginTerminalId { get; set; }

    [Required(ErrorMessage = "Varış terminali seçin.")]
    [Display(Name = "Varış Terminali")]
    public int? DestTerminalId { get; set; }

    [Required(ErrorMessage = "Mesafe zorunlu.")]
    [Range(1, 5000, ErrorMessage = "Mesafe 1-5000 km arası olmalı.")]
    [Display(Name = "Mesafe (km)")]
    public int? DistanceKm { get; set; }

    [Required(ErrorMessage = "Süre zorunlu.")]
    [Range(1, 3000, ErrorMessage = "Süre 1-3000 dakika arası olmalı.")]
    [Display(Name = "Süre (dakika)")]
    public int? DurationMin { get; set; }

    public string? Kalkis { get; set; }
    public string? Varis { get; set; }
    public string? KalkisTerminal { get; set; }
    public string? VarisTerminal { get; set; }
    public long SeferSayisi { get; set; }

    public string Ad => $"{Kalkis} ({KalkisTerminal}) → {Varis} ({VarisTerminal})";
}

public class Otobus
{
    public int BusId { get; set; }

    [Required(ErrorMessage = "Plaka zorunlu.")]
    [StringLength(15)]
    [RegularExpression(@"^\s*\d{2}\s*[A-Za-zÇĞİÖŞÜçğıöşü]{1,3}\s*\d{2,4}\s*$", ErrorMessage = "Plaka formatı: 34 ABC 123")]
    [Display(Name = "Plaka")]
    public string PlateNo { get; set; } = "";

    [Required(ErrorMessage = "Otobüs tipi seçin.")]
    [Display(Name = "Otobüs Tipi")]
    public string TypeName { get; set; } = "";

    [Display(Name = "Firma")]
    public int? CompanyId { get; set; }

    public string? CompanyName { get; set; }
    public long KoltukSayisi { get; set; }
    public long SeferSayisi { get; set; }
}

public class SeferForm
{
    public int TripId { get; set; }

    [Required(ErrorMessage = "Güzergah seçin.")]
    [Display(Name = "Güzergah")]
    public int? RouteId { get; set; }

    [Required(ErrorMessage = "Otobüs seçin.")]
    [Display(Name = "Otobüs")]
    public int? BusId { get; set; }

    [Required(ErrorMessage = "Kalkış zamanı zorunlu.")]
    [Display(Name = "Kalkış Zamanı")]
    [DataType(DataType.DateTime)]
    public DateTime? DepartureTime { get; set; }

    [Required(ErrorMessage = "Fiyat zorunlu.")]
    [Range(0, 100000, ErrorMessage = "Fiyat 0 veya daha büyük olmalı.")]
    [Display(Name = "Bilet Fiyatı (₺)")]
    public decimal? Price { get; set; }

    [StringLength(10)]
    [Display(Name = "Peron No")]
    public string? PlatformNo { get; set; }

    [Display(Name = "Durum")]
    public int StatusId { get; set; } = 1;
}

/// <summary>vw_sefer_doluluk satırı</summary>
public class SeferSatir
{
    public int TripId { get; set; }
    public string Kalkis { get; set; } = "";
    public string Varis { get; set; } = "";
    public DateTime DepartureTime { get; set; }
    public DateTime ArrivalTime { get; set; }
    public int CompanyId { get; set; }
    public string CompanyName { get; set; } = "";
    public string PlateNo { get; set; } = "";
    public decimal Price { get; set; }
    public int StatusId { get; set; }
    public string SeferDurumu { get; set; } = "";
    public long Kapasite { get; set; }
    public long Satilan { get; set; }
    public long Bos { get; set; }
    public decimal? DolulukYuzde { get; set; }
}

/// <summary>fn_sefer_ara sonucu</summary>
public class SeferAramaSonuc
{
    public int SeferId { get; set; }
    public string Firma { get; set; } = "";
    public string Plaka { get; set; } = "";
    public DateTime KalkisZamani { get; set; }
    public DateTime VarisZamani { get; set; }
    public decimal Fiyat { get; set; }
    public long BosKoltuk { get; set; }
}

public class SeferAramaViewModel
{
    [Display(Name = "Nereden")]
    public string? Kalkis { get; set; }

    [Display(Name = "Nereye")]
    public string? Varis { get; set; }

    [Display(Name = "Tarih")]
    [DataType(DataType.Date)]
    public DateTime? Tarih { get; set; }

    public List<string> Sehirler { get; set; } = new();
    public List<SeferAramaSonuc>? Sonuclar { get; set; }
}

/// <summary>fn_koltuk_durumu sonucu</summary>
public class KoltukDurum
{
    public int KoltukId { get; set; }
    public int KoltukNo { get; set; }
    public bool Dolu { get; set; }
}

public class KoltukSecimViewModel
{
    public SeferSatir Sefer { get; set; } = new();
    public string OtobusTipi { get; set; } = "";
    public List<KoltukDurum> Koltuklar { get; set; } = new();
    public BiletAlForm Form { get; set; } = new();
}

public class BiletAlForm
{
    public int TripId { get; set; }

    [Required(ErrorMessage = "Koltuk seçin.")]
    [Display(Name = "Koltuk No")]
    public int? SeatNo { get; set; }

    [Required(ErrorMessage = "TC kimlik no zorunlu.")]
    [RegularExpression(@"^\d{11}$", ErrorMessage = "TC kimlik no 11 haneli olmalı.")]
    [Display(Name = "TC Kimlik No")]
    public string TcNo { get; set; } = "";

    [Required(ErrorMessage = "Yolcu adı zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Yolcu Adı")]
    public string FirstName { get; set; } = "";

    [Required(ErrorMessage = "Yolcu soyadı zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Yolcu Soyadı")]
    public string LastName { get; set; } = "";
}

/// <summary>fn_kullanici_biletleri sonucu</summary>
public class BiletSatir
{
    public int BiletId { get; set; }
    public string Kalkis { get; set; } = "";
    public string Varis { get; set; } = "";
    public DateTime KalkisZamani { get; set; }
    public int KoltukNo { get; set; }
    public string Yolcu { get; set; } = "";
    public decimal Odenen { get; set; }
    public string Durum { get; set; } = "";
}

/// <summary>Bir seferin yolcu listesi</summary>
public class SeferYolcu
{
    public int TicketId { get; set; }
    public int SeatNo { get; set; }
    public string TcNo { get; set; } = "";
    public string Yolcu { get; set; } = "";
    public string AlanKullanici { get; set; } = "";
    public decimal PaidPrice { get; set; }
    public DateTime PurchaseDate { get; set; }
    public int StatusId { get; set; }
    public string StatusName { get; set; } = "";
}

public class Kullanici
{
    public int UserId { get; set; }

    [Required(ErrorMessage = "Rol seçin.")]
    [Display(Name = "Rol")]
    public int RoleId { get; set; } = 3;

    [Required(ErrorMessage = "Ad zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Ad")]
    public string FirstName { get; set; } = "";

    [Required(ErrorMessage = "Soyad zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Soyad")]
    public string LastName { get; set; } = "";

    [Required(ErrorMessage = "E-posta zorunlu.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta girin.")]
    [StringLength(100)]
    [Display(Name = "E-posta")]
    public string Email { get; set; } = "";

    [StringLength(20)]
    [Display(Name = "Telefon")]
    public string? Phone { get; set; }

    [Display(Name = "Firma")]
    public int? CompanyId { get; set; }

    [StringLength(100, MinimumLength = 6, ErrorMessage = "Şifre en az 6 karakter olmalı.")]
    [DataType(DataType.Password)]
    [Display(Name = "Şifre")]
    public string? Password { get; set; }

    public string? RoleName { get; set; }
    public string? CompanyName { get; set; }
}

public class ProfilViewModel
{
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Ad zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Ad")]
    public string FirstName { get; set; } = "";

    [Required(ErrorMessage = "Soyad zorunlu.")]
    [StringLength(50)]
    [Display(Name = "Soyad")]
    public string LastName { get; set; } = "";

    [StringLength(20)]
    [Display(Name = "Telefon")]
    public string? Phone { get; set; }
}

public class SifreDegistirViewModel
{
    [Required(ErrorMessage = "Mevcut şifre zorunlu.")]
    [DataType(DataType.Password)]
    [Display(Name = "Mevcut Şifre")]
    public string EskiSifre { get; set; } = "";

    [Required(ErrorMessage = "Yeni şifre zorunlu.")]
    [StringLength(100, MinimumLength = 6, ErrorMessage = "Şifre en az 6 karakter olmalı.")]
    [DataType(DataType.Password)]
    [Display(Name = "Yeni Şifre")]
    public string YeniSifre { get; set; } = "";

    [Compare(nameof(YeniSifre), ErrorMessage = "Şifreler aynı değil.")]
    [DataType(DataType.Password)]
    [Display(Name = "Yeni Şifre (tekrar)")]
    public string YeniSifreTekrar { get; set; } = "";
}

// ---- Raporlar ----
public class FirmaGelir
{
    public int CompanyId { get; set; }
    public string CompanyName { get; set; } = "";
    public long SeferSayisi { get; set; }
    public long BiletSayisi { get; set; }
    public decimal ToplamGelir { get; set; }
}

public class PopulerGuzergah
{
    public string Kalkis { get; set; } = "";
    public string Varis { get; set; } = "";
    public long SeferSayisi { get; set; }
    public long BiletSayisi { get; set; }
    public decimal Gelir { get; set; }
}

public class GunlukSatis
{
    public DateTime Gun { get; set; }
    public long Satis { get; set; }
    public long Iptal { get; set; }
    public decimal Ciro { get; set; }
}

public class RaporViewModel
{
    public List<FirmaGelir> FirmaGelirleri { get; set; } = new();
    public List<PopulerGuzergah> Guzergahlar { get; set; } = new();
    public List<GunlukSatis> GunlukSatislar { get; set; } = new();
    public List<SeferSatir> Seferler { get; set; } = new();
}
