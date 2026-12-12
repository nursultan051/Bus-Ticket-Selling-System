-- =====================================================================
-- 04_ileri_tarihli_seferler.sql
-- Test/sunum için bugünden itibaren 1-3 gün sonrasına seferler ekler
-- (örnek verideki seferlerin tarihi geçmişse arama sonuç vermez).
-- Tarihler CURRENT_DATE'e göre hesaplanır, istendiği zaman tekrar çalıştırılabilir;
-- çakışan sefer varsa trigger (trg_trip_cakisma) o kaydı atlatır.
-- =====================================================================
DO $$
DECLARE
    v_gun  INT;
    v_id   INT;
    r      RECORD;
BEGIN
    FOR v_gun IN 1..3 LOOP
        FOR r IN
            SELECT * FROM (VALUES
                -- route_id, bus_id, saat, fiyat, peron
                (3, 5, '08:00', 750.00, '12'),   -- İstanbul-Ankara  / Anadolu Ekspres
                (2, 6, '22:00', 950.00, '15'),   -- İstanbul-İzmir   / Anadolu Ekspres VIP
                (6, 3, '09:30', 750.00, '4'),    -- Ankara-İstanbul  / Başkent Turizm
                (4, 4, '23:00', 850.00, '7'),    -- Ankara-Antalya   / Başkent Turizm
                (5, 2, '13:00', 800.00, '9'),    -- Ankara-İzmir     / Başkent Turizm
                (7, 1, '10:00', 900.00, '21')    -- İzmir-İstanbul   / Ege Seyahat
            ) AS x(route_id, bus_id, saat, fiyat, peron)
        LOOP
            BEGIN
                v_id := NULL;
                CALL sp_sefer_ekle(r.route_id, r.bus_id,
                                   (CURRENT_DATE + v_gun) + r.saat::time,
                                   r.fiyat, r.peron, v_id);
            EXCEPTION WHEN OTHERS THEN
                RAISE NOTICE 'Atlandı (route %, bus %, gün +%): %', r.route_id, r.bus_id, v_gun, SQLERRM;
            END;
        END LOOP;
    END LOOP;
END $$;
