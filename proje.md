# Otobüs Bileti Satış Sistemi — Proje Dokümanı

> BMT-311 Şube 2 (Salı) dönem projesi. Kaynak: `docs/2026 Proje duyuru metni Şube2.docx.docx (1).pdf`
> Bu doküman projenin **gerçek** durumunu anlatır (veritabanı `otobus` ve uygulama koduyla birebir uyumlu).

---

## 1. Proje Özeti

Otobüs firmalarının otobüs ve seferlerini tanımladığı, yolcuların sefer arayıp **koltuk seçerek bilet satın aldığı** ve iptal edebildiği web uygulaması. Admin; firma, şehir, terminal, güzergah ve kullanıcıları yönetir, rapor alır.

- **Dil / Platform:** C#, ASP.NET Core MVC (.NET 9)
- **Veritabanı:** PostgreSQL (veritabanı: `otobus`, eklenti: `pgcrypto`)
- **Veri erişimi:** Dapper + Npgsql (`Data/Db.cs`)
- **Kimlik doğrulama:** Cookie Authentication + rol tabanlı yetki; şifreler bcrypt (`crypt` / `gen_salt('bf')`)

---

## 2. Hocanın Zorunlu İsterleri (Checklist)

| # | İster (PDF) | Projede nasıl karşılanıyor | Durum |
|---|---|---|---|
| 1 | Oracle DB veya PostgreSQL | PostgreSQL | ✅ |
| 2 | Java veya C# | C# / ASP.NET Core MVC | ✅ |
| 3 | En az 3 nesne için CRUD | **7 nesne:** Firma, Şehir, Terminal, Güzergah, Otobüs, Sefer, Kullanıcı (+ Bilet al/iptal) | ✅ |
| 4 | Web veya masaüstü | Web | ✅ |
| 5 | **Stored Procedure** | Tüm ekleme/güncelleme/silme işlemleri `sp_*` prosedürleriyle (§6) | ✅ |
| 6 | **Trigger** | 7 trigger (§7) | ✅ |
| 7 | **Normalizasyon** | 3NF tasarım (§5) | ✅ |
| 8 | Kullanıcı giriş paneli | `/Account/Login`, `/Account/Register` (`fn_giris_kontrol`, `sp_yolcu_kayit`) | ✅ |
| 9 | En az 2 kullanıcı tipi | 3 rol: Admin, Firma Yetkilisi, Yolcu | ✅ |
| 10 | Sorgulara arayüzden erişim | Rol bazlı menü; arama, listeleme, filtre ve rapor sayfaları (§8) | ✅ |
| 11 | Grup en fazla 2 kişi | — | ☐ |

---

## 3. Kullanıcı Rolleri

| role_id | Rol | Uygulamadaki ad | Yetkiler |
|---|---|---|---|
| 1 | Admin | `Admin` | Tüm CRUD ekranları, tüm seferler/biletler, tüm raporlar |
| 2 | Firma Yetkilisi | `Firma` | Yalnızca **kendi firmasının** otobüs ve seferleri, yolcu listeleri, bilet iptali, firma raporları (`FirmaId` claim'i ile sınırlı) |
| 3 | Yolcu | `Yolcu` | Kayıt, sefer arama, koltuk seçip bilet alma, biletlerim, bilet iptali, profil/şifre |

Sefer arama ve koltuk planı giriş yapmadan görülebilir; satın almak için giriş gerekir.

---

## 4. İşlevler

- **Sefer arama:** kalkış/varış şehri + (isteğe bağlı) tarih → `fn_sefer_ara`
- **Koltuk seçimi:** görsel koltuk planı (2+1 / 2+2 / VIP), dolu koltuklar kırmızı → `fn_koltuk_durumu`
- **Bilet alma:** TC, ad, soyad → `sp_bilet_al` (satır kilidi, dolu koltuk / geçmiş sefer kontrolü)
- **Bilet iptali:** kalkıştan en geç 1 saat önce → `sp_bilet_iptal`
- **Sefer iptali:** `sp_sefer_iptal` → trigger tüm biletleri iptal eder
- **Sefer tamamlandı:** durum "Tamamlandı" yapılınca trigger aktif biletleri "Kullanıldı" yapar
- **Otobüs ekleme:** koltuklar trigger ile otomatik oluşur
- **Raporlar:** firma gelirleri, popüler güzergahlar, günlük satış/iptal, sefer doluluk oranları

---

## 5. Veritabanı Tasarımı (3NF)

| Tablo | Açıklama | Önemli kısıtlar |
|---|---|---|
| `role` | Roller (1 Admin, 2 Firma Yetkilisi, 3 Yolcu) | `role_name` UNIQUE |
| `users` | Kullanıcılar | `email` UNIQUE, FK `role_id`, FK `company_id` (yalnız firma yetkilisi) |
| `bus_company` | Otobüs firmaları | `company_name` UNIQUE |
| `bus_type` | Otobüs tipleri (2+1, 2+2, VIP) | `type_name` UNIQUE |
| `bus` | Otobüsler | `plate_no` UNIQUE, FK tip ve firma |
| `seat` | Otobüs koltukları | UNIQUE(`bus_id`, `seat_no`), ON DELETE CASCADE |
| `city` | Şehirler | `city_name` UNIQUE |
| `terminal` | Otogarlar | FK `city_id` |
| `route` | Güzergah (terminal → terminal) | CHECK kalkış ≠ varış, UNIQUE(kalkış, varış), mesafe/süre > 0 |
| `trip_status` | Planlandı / Yolda / Tamamlandı / İptal | |
| `trip` | Seferler | CHECK varış > kalkış, fiyat ≥ 0, FK güzergah/otobüs/durum |
| `passenger` | Yolcu kişi bilgisi | `tc_no` UNIQUE + CHECK 11 hane |
| `ticket_status` | Aktif / İptal / Kullanıldı | |
| `ticket` | Biletler | Kısmi UNIQUE(`trip_id`, `seat_id`) WHERE status ≠ İptal; `paid_price` ≥ 0 |
| `ticket_log` | Bilet satış/durum değişikliği günlüğü | Trigger ile dolar |

**Görünümler (view):** `vw_sefer_doluluk` (sefer + kapasite + satılan + doluluk %), `vw_firma_gelir`.

**Normalizasyon:**
- **1NF:** Tüm alanlar atomik; koltuklar ayrı `seat` satırları, her bilet tek koltuk.
- **2NF:** Tüm tablolarda tek kolonlu yapay PK → kısmi bağımlılık yok.
- **3NF:** Geçişli bağımlılık yok: şehir adı yalnız `city`'de, firma bilgisi `bus_company`'de, durum adları ayrı sözlük tablolarında (`trip_status`, `ticket_status`, `bus_type`, `role`). Sefer firmaya otobüs üzerinden bağlıdır (trip → bus → company). Yolcu kişi bilgisi (`passenger`) satın alan hesaptan (`users`) ayrıdır.
- `ticket.paid_price` bilinçli tutulur: sefer fiyatı değişse de satış anındaki tutar korunur.

---

## 6. Stored Procedure ve Fonksiyonlar

| Nesne | Ekle | Güncelle | Sil / İptal |
|---|---|---|---|
| Firma | `sp_firma_ekle` | `sp_firma_guncelle` | `sp_firma_sil` |
| Şehir | `sp_sehir_ekle` | `sp_sehir_guncelle` | `sp_sehir_sil` |
| Terminal | `sp_terminal_ekle` | `sp_terminal_guncelle` | `sp_terminal_sil` |
| Güzergah | `sp_guzergah_ekle` | `sp_guzergah_guncelle` | `sp_guzergah_sil` |
| Otobüs | `sp_otobus_ekle` | `sp_otobus_guncelle` | `sp_otobus_sil` |
| Sefer | `sp_sefer_ekle` | `sp_sefer_guncelle` | `sp_sefer_sil`, `sp_sefer_iptal` |
| Kullanıcı | `sp_kullanici_ekle`, `sp_yolcu_kayit` | `sp_kullanici_guncelle`, `sp_profil_guncelle`, `sp_sifre_degistir` | `sp_kullanici_sil` |
| Bilet | `sp_bilet_al` | — | `sp_bilet_iptal` |

**Fonksiyonlar (sorgular):** `fn_giris_kontrol`, `fn_sefer_ara`, `fn_koltuk_durumu`, `fn_kullanici_biletleri`, `fn_rapor_populer_guzergah`, `fn_rapor_gunluk_satis`.

İş kuralı ihlallerinde prosedürler `RAISE EXCEPTION 'Türkçe mesaj'` atar; `Db.HataMesaji` bu mesajı kullanıcıya gösterir (ör. "Bu güzergahta sefer olduğu için silinemez.", "Sistemdeki son admin kullanıcı silinemez.").

---

## 7. Trigger'lar

| Trigger | Tablo / Olay | Görevi |
|---|---|---|
| `trg_otobus_koltuk` | `bus` AFTER INSERT | Otobüs tipine göre koltukları oluşturur (2+1: 30, 2+2: 40, VIP: 27) |
| `trg_plaka_duzenle` | `bus` BEFORE INSERT/UPDATE | Plakayı büyük harf ve tek boşluklu yapar |
| `trg_bilet_kontrol` | `ticket` BEFORE INSERT | Koltuk o seferin otobüsüne mi ait, sefer satışa açık mı; fiyatı seferden alır |
| `trg_bilet_log` | `ticket` AFTER INSERT/UPDATE | `ticket_log`'a satış ve durum değişikliği yazar |
| `trg_trip_cakisma` | `trip` BEFORE INSERT/UPDATE | Aynı otobüs çakışan saatlerde iki sefere atanamaz |
| `trg_sefer_iptal` | `trip` AFTER UPDATE (→ İptal) | Seferin aktif biletlerini iptal eder |
| `trg_sefer_tamamlandi` | `trip` AFTER UPDATE (→ Tamamlandı) | Aktif biletleri "Kullanıldı" yapar |

---

## 8. Sayfalar

| Controller | Sayfalar | Rol |
|---|---|---|
| `Home` | Ana sayfa (sefer arama formu) | Herkes |
| `Account` | Login, Register, Logout, Profil (+ şifre değiştir), Denied | Herkes / giriş yapmış |
| `Bilet` | Ara, Koltuk, Satinal, Biletlerim, Iptal | Herkes / giriş yapmış |
| `Firma`, `Sehir`, `Terminal`, `Guzergah`, `Kullanici` | Index, Create, Edit, Delete | Admin |
| `Otobus` | Index, Create, Edit, Delete | Admin, Firma |
| `Sefer` | Index (durum/geçmiş filtresi), Create, Edit, Iptal, Delete, Yolcular, BiletIptal | Admin, Firma |
| `Rapor` | Index | Admin, Firma |

---

## 9. Kurulum

1. PostgreSQL'de veritabanı oluştur: `createdb -U postgres otobus`
2. SQL dosyalarını sırayla çalıştır:
   ```
   psql -U postgres -d otobus -f Database/01_sema.sql
   psql -U postgres -d otobus -f Database/02_ek_prosedurler.sql
   psql -U postgres -d otobus -f Database/03_ornek_veri.sql
   psql -U postgres -d otobus -f Database/04_ileri_tarihli_seferler.sql
   ```
   (`04` bugünden itibaren 3 günlük sefer ekler; sunumdan önce tekrar çalıştırılabilir.)
3. `appsettings.json` → `ConnectionStrings:Default` bilgilerini kontrol et.
4. `dotnet run` (veya Visual Studio'da F5).
5. Örnek hesaplar:

   | Rol | Ad Soyad | E-posta | Şifre |
   |---|---|---|---|
   | Admin | Sistem Yöneticisi | `admin@otobus.com` | `admin123` |
   | Firma (Anadolu Ekspres) | Gürhan Boğaz | `firma@anadoluekspres.example` | `burhan123` |
   | Firma (Ege Seyahat) | Furkan Akçatepe | `firma@egeseyahat.example` | `ege123` |
   | Firma (Başkent Turizm) | Emirhan Arslan | `firma@baskentturizm.example` | `emirhan123` |

---

## 10. Yapılacaklar

- [x] Veritabanı şeması, prosedürler, trigger'lar, view'lar
- [x] Ek CRUD prosedürleri ve rapor fonksiyonları (`02_ek_prosedurler.sql`)
- [x] Admin paneli: Firma, Şehir, Terminal, Güzergah, Kullanıcı CRUD
- [x] Firma paneli: Otobüs, Sefer CRUD, yolcu listesi
- [x] Yolcu akışı: arama → koltuk → bilet → biletlerim → iptal
- [x] Raporlar, profil, rol bazlı menü
- [ ] Rapor/sunum hazırlığı (ER diyagramı, ekran görüntüleri)
- [ ] Teslim formunun doldurulması (bağlantı PDF'te)
