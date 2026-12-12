-- =====================================================================
-- 02_ek_prosedurler.sql
-- Uygulamanın CRUD ekranları için ek stored procedure, fonksiyon ve trigger'lar.
-- 01_sema.sql'den SONRA çalıştırılır. Tekrar çalıştırılabilir (CREATE OR REPLACE).
-- Hatalar RAISE EXCEPTION ile Türkçe mesaj olarak döner (SQLSTATE P0001).
-- =====================================================================

-- ---------------------------------------------------------------------
-- FİRMA (bus_company)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_firma_ekle(
    p_name VARCHAR, p_phone VARCHAR, p_email VARCHAR, INOUT p_company_id INT DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF trim(coalesce(p_name, '')) = '' THEN
        RAISE EXCEPTION 'Firma adı boş olamaz.';
    END IF;
    IF EXISTS (SELECT 1 FROM bus_company WHERE lower(company_name) = lower(trim(p_name))) THEN
        RAISE EXCEPTION 'Bu isimde bir firma zaten var: %', p_name;
    END IF;
    INSERT INTO bus_company (company_name, phone, email)
    VALUES (trim(p_name), p_phone, p_email)
    RETURNING company_id INTO p_company_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_firma_guncelle(
    p_company_id INT, p_name VARCHAR, p_phone VARCHAR, p_email VARCHAR)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM bus_company
                WHERE lower(company_name) = lower(trim(p_name)) AND company_id <> p_company_id) THEN
        RAISE EXCEPTION 'Bu isimde bir firma zaten var: %', p_name;
    END IF;
    UPDATE bus_company
       SET company_name = trim(p_name), phone = p_phone, email = p_email
     WHERE company_id = p_company_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Firma bulunamadı (id=%).', p_company_id;
    END IF;
END; $$;

CREATE OR REPLACE PROCEDURE sp_firma_sil(p_company_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM bus WHERE company_id = p_company_id) THEN
        RAISE EXCEPTION 'Firmaya kayıtlı otobüsler olduğu için firma silinemez.';
    END IF;
    IF EXISTS (SELECT 1 FROM users WHERE company_id = p_company_id) THEN
        RAISE EXCEPTION 'Firmaya bağlı kullanıcılar olduğu için firma silinemez.';
    END IF;
    DELETE FROM bus_company WHERE company_id = p_company_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Firma bulunamadı (id=%).', p_company_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- ŞEHİR (city)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_sehir_ekle(p_name VARCHAR, INOUT p_city_id INT DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF trim(coalesce(p_name, '')) = '' THEN
        RAISE EXCEPTION 'Şehir adı boş olamaz.';
    END IF;
    IF EXISTS (SELECT 1 FROM city WHERE lower(city_name) = lower(trim(p_name))) THEN
        RAISE EXCEPTION 'Bu şehir zaten kayıtlı: %', p_name;
    END IF;
    INSERT INTO city (city_name) VALUES (trim(p_name)) RETURNING city_id INTO p_city_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_sehir_guncelle(p_city_id INT, p_name VARCHAR)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM city WHERE lower(city_name) = lower(trim(p_name)) AND city_id <> p_city_id) THEN
        RAISE EXCEPTION 'Bu şehir zaten kayıtlı: %', p_name;
    END IF;
    UPDATE city SET city_name = trim(p_name) WHERE city_id = p_city_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Şehir bulunamadı (id=%).', p_city_id;
    END IF;
END; $$;

CREATE OR REPLACE PROCEDURE sp_sehir_sil(p_city_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM terminal WHERE city_id = p_city_id) THEN
        RAISE EXCEPTION 'Bu şehirde terminal olduğu için şehir silinemez.';
    END IF;
    DELETE FROM city WHERE city_id = p_city_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Şehir bulunamadı (id=%).', p_city_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- TERMİNAL (terminal)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_terminal_ekle(
    p_name VARCHAR, p_address VARCHAR, p_city_id INT, INOUT p_terminal_id INT DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM city WHERE city_id = p_city_id) THEN
        RAISE EXCEPTION 'Şehir bulunamadı (id=%).', p_city_id;
    END IF;
    INSERT INTO terminal (terminal_name, address, city_id)
    VALUES (trim(p_name), p_address, p_city_id)
    RETURNING terminal_id INTO p_terminal_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_terminal_guncelle(
    p_terminal_id INT, p_name VARCHAR, p_address VARCHAR, p_city_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE terminal
       SET terminal_name = trim(p_name), address = p_address, city_id = p_city_id
     WHERE terminal_id = p_terminal_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Terminal bulunamadı (id=%).', p_terminal_id;
    END IF;
END; $$;

CREATE OR REPLACE PROCEDURE sp_terminal_sil(p_terminal_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM route
                WHERE origin_terminal_id = p_terminal_id OR dest_terminal_id = p_terminal_id) THEN
        RAISE EXCEPTION 'Bu terminali kullanan güzergahlar olduğu için silinemez.';
    END IF;
    DELETE FROM terminal WHERE terminal_id = p_terminal_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Terminal bulunamadı (id=%).', p_terminal_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- GÜZERGAH (route)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_guzergah_ekle(
    p_origin INT, p_dest INT, p_distance INT, p_duration INT, INOUT p_route_id INT DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF p_origin = p_dest THEN
        RAISE EXCEPTION 'Kalkış ve varış terminali aynı olamaz.';
    END IF;
    IF EXISTS (SELECT 1 FROM route WHERE origin_terminal_id = p_origin AND dest_terminal_id = p_dest) THEN
        RAISE EXCEPTION 'Bu güzergah zaten tanımlı.';
    END IF;
    INSERT INTO route (origin_terminal_id, dest_terminal_id, distance_km, duration_min)
    VALUES (p_origin, p_dest, p_distance, p_duration)
    RETURNING route_id INTO p_route_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_guzergah_guncelle(
    p_route_id INT, p_origin INT, p_dest INT, p_distance INT, p_duration INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_old route%ROWTYPE;
BEGIN
    SELECT * INTO v_old FROM route WHERE route_id = p_route_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Güzergah bulunamadı (id=%).', p_route_id;
    END IF;
    IF p_origin = p_dest THEN
        RAISE EXCEPTION 'Kalkış ve varış terminali aynı olamaz.';
    END IF;
    IF (v_old.origin_terminal_id <> p_origin OR v_old.dest_terminal_id <> p_dest)
       AND EXISTS (SELECT 1 FROM trip WHERE route_id = p_route_id) THEN
        RAISE EXCEPTION 'Bu güzergahta sefer olduğu için kalkış/varış değiştirilemez.';
    END IF;
    IF EXISTS (SELECT 1 FROM route
                WHERE origin_terminal_id = p_origin AND dest_terminal_id = p_dest
                  AND route_id <> p_route_id) THEN
        RAISE EXCEPTION 'Bu güzergah zaten tanımlı.';
    END IF;
    UPDATE route
       SET origin_terminal_id = p_origin, dest_terminal_id = p_dest,
           distance_km = p_distance, duration_min = p_duration
     WHERE route_id = p_route_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_guzergah_sil(p_route_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM trip WHERE route_id = p_route_id) THEN
        RAISE EXCEPTION 'Bu güzergahta sefer olduğu için silinemez.';
    END IF;
    DELETE FROM route WHERE route_id = p_route_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Güzergah bulunamadı (id=%).', p_route_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- OTOBÜS (bus)  -- ekleme: sp_otobus_ekle (mevcut)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_otobus_guncelle(
    p_bus_id INT, p_plate_no VARCHAR, p_type_name VARCHAR, p_company_id INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_old_type INT;
    v_type_id  INT;
    v_adet     INT;
BEGIN
    SELECT bus_type_id INTO v_old_type FROM bus WHERE bus_id = p_bus_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Otobüs bulunamadı (id=%).', p_bus_id;
    END IF;
    SELECT bus_type_id INTO v_type_id FROM bus_type WHERE type_name = p_type_name;
    IF v_type_id IS NULL THEN
        RAISE EXCEPTION 'Otobüs tipi bulunamadı: %', p_type_name;
    END IF;

    IF v_type_id <> v_old_type THEN
        -- tip değişirse koltuklar yeniden oluşturulur; satılmış bilet varsa izin verilmez
        IF EXISTS (SELECT 1 FROM ticket k JOIN seat s ON s.seat_id = k.seat_id WHERE s.bus_id = p_bus_id) THEN
            RAISE EXCEPTION 'Bu otobüse bilet satılmış, otobüs tipi değiştirilemez.';
        END IF;
        DELETE FROM seat WHERE bus_id = p_bus_id;
        SELECT CASE p_type_name WHEN '2+1' THEN 30 WHEN '2+2' THEN 40 ELSE 27 END INTO v_adet;
        INSERT INTO seat (bus_id, seat_no) SELECT p_bus_id, g FROM generate_series(1, v_adet) g;
    END IF;

    UPDATE bus
       SET plate_no = upper(trim(p_plate_no)), bus_type_id = v_type_id, company_id = p_company_id
     WHERE bus_id = p_bus_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_otobus_sil(p_bus_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM trip WHERE bus_id = p_bus_id) THEN
        RAISE EXCEPTION 'Bu otobüse ait seferler olduğu için silinemez.';
    END IF;
    DELETE FROM bus WHERE bus_id = p_bus_id;   -- koltuklar ON DELETE CASCADE ile silinir
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Otobüs bulunamadı (id=%).', p_bus_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- SEFER (trip)  -- ekleme: sp_sefer_ekle, iptal: sp_sefer_iptal (mevcut)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_sefer_guncelle(
    p_trip_id INT, p_route_id INT, p_bus_id INT, p_departure TIMESTAMP,
    p_price NUMERIC, p_platform_no VARCHAR, p_status_id INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_old      trip%ROWTYPE;
    v_duration INT;
    v_satilan  INT;
BEGIN
    SELECT * INTO v_old FROM trip WHERE trip_id = p_trip_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sefer bulunamadı (id=%).', p_trip_id;
    END IF;
    IF v_old.status_id = 4 THEN
        RAISE EXCEPTION 'İptal edilmiş sefer güncellenemez.';
    END IF;

    SELECT count(*) INTO v_satilan FROM ticket WHERE trip_id = p_trip_id AND status_id <> 2;
    IF v_satilan > 0 AND (v_old.bus_id <> p_bus_id OR v_old.route_id <> p_route_id) THEN
        RAISE EXCEPTION 'Bu sefere bilet satılmış; otobüs veya güzergah değiştirilemez.';
    END IF;

    SELECT duration_min INTO v_duration FROM route WHERE route_id = p_route_id;
    IF v_duration IS NULL THEN
        RAISE EXCEPTION 'Rota bulunamadı (id=%).', p_route_id;
    END IF;

    IF p_status_id = 4 THEN
        -- iptal işlemi ayrı prosedürden geçer (biletleri de iptal eder)
        CALL sp_sefer_iptal(p_trip_id);
        RETURN;
    END IF;

    UPDATE trip
       SET route_id       = p_route_id,
           bus_id         = p_bus_id,
           departure_time = p_departure,
           arrival_time   = p_departure + v_duration * INTERVAL '1 minute',
           price          = p_price,
           platform_no    = p_platform_no,
           status_id      = p_status_id
     WHERE trip_id = p_trip_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_sefer_sil(p_trip_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM ticket WHERE trip_id = p_trip_id) THEN
        RAISE EXCEPTION 'Bu sefere ait bilet kaydı olduğu için silinemez. Bunun yerine seferi iptal edin.';
    END IF;
    DELETE FROM trip WHERE trip_id = p_trip_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sefer bulunamadı (id=%).', p_trip_id;
    END IF;
END; $$;

-- ---------------------------------------------------------------------
-- KULLANICI (users)  -- yolcu kaydı: sp_yolcu_kayit (mevcut)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_kullanici_ekle(
    p_role_id INT, p_first_name VARCHAR, p_last_name VARCHAR, p_email VARCHAR,
    p_phone VARCHAR, p_password VARCHAR, p_company_id INT, INOUT p_user_id INT DEFAULT NULL)
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE lower(email) = lower(p_email)) THEN
        RAISE EXCEPTION 'Bu e-posta adresi zaten kayıtlı: %', p_email;
    END IF;
    IF length(coalesce(p_password, '')) < 6 THEN
        RAISE EXCEPTION 'Şifre en az 6 karakter olmalı.';
    END IF;
    IF p_role_id = 2 AND p_company_id IS NULL THEN
        RAISE EXCEPTION 'Firma yetkilisi için firma seçilmelidir.';
    END IF;
    INSERT INTO users (role_id, first_name, last_name, email, phone, password_hash, company_id)
    VALUES (p_role_id, p_first_name, p_last_name, lower(p_email), p_phone,
            crypt(p_password, gen_salt('bf')),
            CASE WHEN p_role_id = 2 THEN p_company_id END)
    RETURNING user_id INTO p_user_id;
END; $$;

-- p_password NULL/boş ise şifre değişmez
CREATE OR REPLACE PROCEDURE sp_kullanici_guncelle(
    p_user_id INT, p_role_id INT, p_first_name VARCHAR, p_last_name VARCHAR, p_email VARCHAR,
    p_phone VARCHAR, p_company_id INT, p_password VARCHAR DEFAULT NULL)
LANGUAGE plpgsql AS $$
DECLARE
    v_old_role INT;
BEGIN
    SELECT role_id INTO v_old_role FROM users WHERE user_id = p_user_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kullanıcı bulunamadı (id=%).', p_user_id;
    END IF;
    IF EXISTS (SELECT 1 FROM users WHERE lower(email) = lower(p_email) AND user_id <> p_user_id) THEN
        RAISE EXCEPTION 'Bu e-posta adresi başka bir kullanıcıya ait: %', p_email;
    END IF;
    IF p_role_id = 2 AND p_company_id IS NULL THEN
        RAISE EXCEPTION 'Firma yetkilisi için firma seçilmelidir.';
    END IF;
    IF v_old_role = 1 AND p_role_id <> 1
       AND (SELECT count(*) FROM users WHERE role_id = 1) = 1 THEN
        RAISE EXCEPTION 'Sistemdeki son admin kullanıcının rolü değiştirilemez.';
    END IF;
    IF coalesce(p_password, '') <> '' AND length(p_password) < 6 THEN
        RAISE EXCEPTION 'Şifre en az 6 karakter olmalı.';
    END IF;

    UPDATE users
       SET role_id    = p_role_id,
           first_name = p_first_name,
           last_name  = p_last_name,
           email      = lower(p_email),
           phone      = p_phone,
           company_id = CASE WHEN p_role_id = 2 THEN p_company_id END,
           password_hash = CASE WHEN coalesce(p_password, '') = '' THEN password_hash
                                ELSE crypt(p_password, gen_salt('bf')) END
     WHERE user_id = p_user_id;
END; $$;

CREATE OR REPLACE PROCEDURE sp_kullanici_sil(p_user_id INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_role INT;
BEGIN
    SELECT role_id INTO v_role FROM users WHERE user_id = p_user_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kullanıcı bulunamadı (id=%).', p_user_id;
    END IF;
    IF v_role = 1 AND (SELECT count(*) FROM users WHERE role_id = 1) = 1 THEN
        RAISE EXCEPTION 'Sistemdeki son admin kullanıcı silinemez.';
    END IF;
    IF EXISTS (SELECT 1 FROM ticket WHERE user_id = p_user_id) THEN
        RAISE EXCEPTION 'Kullanıcının bilet kayıtları olduğu için silinemez.';
    END IF;
    DELETE FROM users WHERE user_id = p_user_id;
END; $$;

-- Kullanıcının kendi profilini güncellemesi
CREATE OR REPLACE PROCEDURE sp_profil_guncelle(
    p_user_id INT, p_first_name VARCHAR, p_last_name VARCHAR, p_phone VARCHAR)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE users SET first_name = p_first_name, last_name = p_last_name, phone = p_phone
     WHERE user_id = p_user_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kullanıcı bulunamadı (id=%).', p_user_id;
    END IF;
END; $$;

CREATE OR REPLACE PROCEDURE sp_sifre_degistir(p_user_id INT, p_old VARCHAR, p_new VARCHAR)
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM users
                    WHERE user_id = p_user_id AND password_hash = crypt(p_old, password_hash)) THEN
        RAISE EXCEPTION 'Mevcut şifre hatalı.';
    END IF;
    IF length(coalesce(p_new, '')) < 6 THEN
        RAISE EXCEPTION 'Yeni şifre en az 6 karakter olmalı.';
    END IF;
    UPDATE users SET password_hash = crypt(p_new, gen_salt('bf')) WHERE user_id = p_user_id;
END; $$;

-- ---------------------------------------------------------------------
-- RAPOR FONKSİYONLARI
-- ---------------------------------------------------------------------
-- En çok bilet satılan güzergahlar (p_company_id NULL ise tüm firmalar)
CREATE OR REPLACE FUNCTION fn_rapor_populer_guzergah(p_company_id INT DEFAULT NULL)
RETURNS TABLE(kalkis VARCHAR, varis VARCHAR, sefer_sayisi BIGINT, bilet_sayisi BIGINT, gelir NUMERIC)
LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT oc.city_name, dc.city_name,
           count(DISTINCT t.trip_id),
           count(k.ticket_id),
           coalesce(sum(k.paid_price), 0)
      FROM route r
      JOIN terminal ot ON ot.terminal_id = r.origin_terminal_id
      JOIN city oc     ON oc.city_id     = ot.city_id
      JOIN terminal dt ON dt.terminal_id = r.dest_terminal_id
      JOIN city dc     ON dc.city_id     = dt.city_id
      JOIN trip t      ON t.route_id     = r.route_id
      JOIN bus b       ON b.bus_id       = t.bus_id
      LEFT JOIN ticket k ON k.trip_id = t.trip_id AND k.status_id IN (1, 3)
     WHERE p_company_id IS NULL OR b.company_id = p_company_id
     GROUP BY oc.city_name, dc.city_name
     ORDER BY count(k.ticket_id) DESC, oc.city_name;
END; $$;

-- Günlük satış ve iptal sayıları (ticket_log üzerinden)
CREATE OR REPLACE FUNCTION fn_rapor_gunluk_satis(p_company_id INT DEFAULT NULL)
RETURNS TABLE(gun DATE, satis BIGINT, iptal BIGINT, ciro NUMERIC)
LANGUAGE plpgsql AS $$
BEGIN
    RETURN QUERY
    SELECT l.changed_at::date,
           count(*) FILTER (WHERE l.action = 'SATIN_ALMA'),
           count(*) FILTER (WHERE l.action = 'DURUM_DEGISTI' AND l.new_status_id = 2),
           coalesce(sum(k.paid_price) FILTER (WHERE l.action = 'SATIN_ALMA'), 0)
      FROM ticket_log l
      JOIN ticket k ON k.ticket_id = l.ticket_id
      JOIN trip t   ON t.trip_id   = k.trip_id
      JOIN bus b    ON b.bus_id    = t.bus_id
     WHERE p_company_id IS NULL OR b.company_id = p_company_id
     GROUP BY l.changed_at::date
     ORDER BY l.changed_at::date DESC;
END; $$;

-- ---------------------------------------------------------------------
-- TRIGGER: sefer "Tamamlandı" olunca aktif biletler "Kullanıldı" olur
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_fn_sefer_tamamlandi() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE ticket SET status_id = 3
     WHERE trip_id = NEW.trip_id AND status_id = 1;
    RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS trg_sefer_tamamlandi ON trip;
CREATE TRIGGER trg_sefer_tamamlandi
    AFTER UPDATE OF status_id ON trip
    FOR EACH ROW
    WHEN (OLD.status_id <> 3 AND NEW.status_id = 3)
    EXECUTE FUNCTION trg_fn_sefer_tamamlandi();

-- ---------------------------------------------------------------------
-- TRIGGER: plaka her zaman büyük harf ve boşluksuz saklanır
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_fn_plaka_duzenle() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.plate_no := upper(regexp_replace(NEW.plate_no, '\s+', ' ', 'g'));
    NEW.plate_no := trim(NEW.plate_no);
    RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS trg_plaka_duzenle ON bus;
CREATE TRIGGER trg_plaka_duzenle
    BEFORE INSERT OR UPDATE OF plate_no ON bus
    FOR EACH ROW EXECUTE FUNCTION trg_fn_plaka_duzenle();
