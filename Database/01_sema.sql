-- 01_sema.sql : Mevcut veritabanı şeması (tablolar, view, fonksiyon, prosedür, trigger)
-- Kullanım: createdb otobus ; psql -d otobus -f Database/01_sema.sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;

--
-- PostgreSQL database dump
--


-- Dumped from database version 19.0
-- Dumped by pg_dump version 19.0

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: fn_giris_kontrol(character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_giris_kontrol(p_email character varying, p_password character varying) RETURNS TABLE(kullanici_id integer, rol_id integer, ad character varying, soyad character varying, firma_id integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT u.user_id, u.role_id, u.first_name, u.last_name, u.company_id
      FROM users u
     WHERE u.email = p_email
       AND u.password_hash = crypt(p_password, u.password_hash);
END;
$$;


--
-- Name: fn_koltuk_durumu(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_koltuk_durumu(p_trip_id integer) RETURNS TABLE(koltuk_id integer, koltuk_no integer, dolu boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT s.seat_id, s.seat_no,
           EXISTS (SELECT 1 FROM ticket k
                    WHERE k.trip_id = p_trip_id
                      AND k.seat_id = s.seat_id
                      AND k.status_id <> 2)
      FROM seat s
      JOIN trip t ON t.bus_id = s.bus_id
     WHERE t.trip_id = p_trip_id
     ORDER BY s.seat_no;
END;
$$;


--
-- Name: fn_kullanici_biletleri(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_kullanici_biletleri(p_user_id integer) RETURNS TABLE(bilet_id integer, kalkis character varying, varis character varying, kalkis_zamani timestamp without time zone, koltuk_no integer, yolcu text, odenen numeric, durum character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT k.ticket_id, oc.city_name, dc.city_name,
           t.departure_time, s.seat_no,
           p.first_name || ' ' || p.last_name,
           k.paid_price, tsx.status_name
      FROM ticket k
      JOIN trip t          ON t.trip_id      = k.trip_id
      JOIN route r         ON r.route_id     = t.route_id
      JOIN terminal ot     ON ot.terminal_id = r.origin_terminal_id
      JOIN city oc         ON oc.city_id     = ot.city_id
      JOIN terminal dt     ON dt.terminal_id = r.dest_terminal_id
      JOIN city dc         ON dc.city_id     = dt.city_id
      JOIN seat s          ON s.seat_id      = k.seat_id
      JOIN passenger p     ON p.passenger_id = k.passenger_id
      JOIN ticket_status tsx ON tsx.status_id = k.status_id
     WHERE k.user_id = p_user_id
     ORDER BY t.departure_time DESC;
END;
$$;


--
-- Name: fn_sefer_ara(character varying, character varying, date); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_sefer_ara(p_kalkis character varying, p_varis character varying, p_tarih date DEFAULT NULL::date) RETURNS TABLE(sefer_id integer, firma character varying, plaka character varying, kalkis_zamani timestamp without time zone, varis_zamani timestamp without time zone, fiyat numeric, bos_koltuk bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT v.trip_id, v.company_name, v.plate_no,
           v.departure_time, v.arrival_time,
           v.price, v.bos
      FROM vw_sefer_doluluk v
     WHERE v.kalkis = p_kalkis
       AND v.varis  = p_varis
       AND v.status_id = 1
       AND v.departure_time > CURRENT_TIMESTAMP
       AND (p_tarih IS NULL OR v.departure_time::date = p_tarih)
     ORDER BY v.departure_time;
END;
$$;


--
-- Name: sp_bilet_al(integer, integer, integer, character varying, character varying, character varying, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_bilet_al(IN p_user_id integer, IN p_trip_id integer, IN p_seat_no integer, IN p_tc_no character varying, IN p_first_name character varying, IN p_last_name character varying, INOUT p_ticket_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_bus_id        INT;
    v_price         NUMERIC(10,2);
    v_trip_status   INT;
    v_departure     TIMESTAMP;
    v_seat_id       INT;
    v_passenger_id  INT;
BEGIN
    -- Aynı anda iki kişi aynı seferi işlemesin diye satır kilitlenir
    SELECT bus_id, price, status_id, departure_time
      INTO v_bus_id, v_price, v_trip_status, v_departure
      FROM trip
     WHERE trip_id = p_trip_id
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sefer bulunamadı (id=%).', p_trip_id;
    END IF;
    IF v_trip_status <> 1 THEN
        RAISE EXCEPTION 'Bu sefer için bilet satışı yapılamaz (sefer durumu uygun değil).';
    END IF;
    IF v_departure <= CURRENT_TIMESTAMP THEN
        RAISE EXCEPTION 'Kalkış saati geçmiş seferler için bilet alınamaz.';
    END IF;

    SELECT seat_id INTO v_seat_id
      FROM seat
     WHERE bus_id = v_bus_id AND seat_no = p_seat_no;

    IF v_seat_id IS NULL THEN
        RAISE EXCEPTION '% numaralı koltuk bu otobüste yok.', p_seat_no;
    END IF;

    IF EXISTS (SELECT 1 FROM ticket
                WHERE trip_id = p_trip_id
                  AND seat_id = v_seat_id
                  AND status_id <> 2) THEN
        RAISE EXCEPTION '% numaralı koltuk bu sefer için dolu.', p_seat_no;
    END IF;

    INSERT INTO passenger (tc_no, first_name, last_name)
    VALUES (p_tc_no, p_first_name, p_last_name)
    ON CONFLICT (tc_no) DO UPDATE
        SET first_name = EXCLUDED.first_name,
            last_name  = EXCLUDED.last_name
    RETURNING passenger_id INTO v_passenger_id;

    INSERT INTO ticket (user_id, trip_id, seat_id, passenger_id, paid_price)
    VALUES (p_user_id, p_trip_id, v_seat_id, v_passenger_id, v_price)
    RETURNING ticket_id INTO p_ticket_id;
END;
$$;


--
-- Name: sp_bilet_iptal(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_bilet_iptal(IN p_ticket_id integer, IN p_user_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status     INT;
    v_owner      INT;
    v_departure  TIMESTAMP;
BEGIN
    SELECT k.status_id, k.user_id, t.departure_time
      INTO v_status, v_owner, v_departure
      FROM ticket k
      JOIN trip t ON t.trip_id = k.trip_id
     WHERE k.ticket_id = p_ticket_id
       FOR UPDATE OF k;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Bilet bulunamadı (id=%).', p_ticket_id;
    END IF;
    IF p_user_id IS NOT NULL AND v_owner <> p_user_id THEN
        RAISE EXCEPTION 'Bu bilet size ait değil.';
    END IF;
    IF v_status <> 1 THEN
        RAISE EXCEPTION 'Yalnızca aktif biletler iptal edilebilir.';
    END IF;
    IF v_departure - INTERVAL '1 hour' < CURRENT_TIMESTAMP THEN
        RAISE EXCEPTION 'Kalkışa 1 saatten az kaldığı için bilet iptal edilemez.';
    END IF;

    UPDATE ticket SET status_id = 2 WHERE ticket_id = p_ticket_id;
END;
$$;


--
-- Name: sp_otobus_ekle(character varying, character varying, integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_otobus_ekle(IN p_plate_no character varying, IN p_type_name character varying, IN p_company_id integer, INOUT p_bus_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_type_id INT;
BEGIN
    SELECT bus_type_id INTO v_type_id FROM bus_type WHERE type_name = p_type_name;
    IF v_type_id IS NULL THEN
        RAISE EXCEPTION 'Otobüs tipi bulunamadı: %', p_type_name;
    END IF;

    INSERT INTO bus (plate_no, bus_type_id, company_id)
    VALUES (p_plate_no, v_type_id, p_company_id)
    RETURNING bus_id INTO p_bus_id;
END;
$$;


--
-- Name: sp_sefer_ekle(integer, integer, timestamp without time zone, numeric, character varying, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_sefer_ekle(IN p_route_id integer, IN p_bus_id integer, IN p_departure timestamp without time zone, IN p_price numeric, IN p_platform_no character varying DEFAULT NULL::character varying, INOUT p_trip_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_duration INT;
BEGIN
    SELECT duration_min INTO v_duration FROM route WHERE route_id = p_route_id;
    IF v_duration IS NULL THEN
        RAISE EXCEPTION 'Rota bulunamadı (id=%).', p_route_id;
    END IF;

    INSERT INTO trip (route_id, bus_id, departure_time, arrival_time, price, platform_no)
    VALUES (p_route_id, p_bus_id, p_departure,
            p_departure + v_duration * INTERVAL '1 minute',
            p_price, p_platform_no)
    RETURNING trip_id INTO p_trip_id;
END;
$$;


--
-- Name: sp_sefer_iptal(integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_sefer_iptal(IN p_trip_id integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status INT;
BEGIN
    SELECT status_id INTO v_status FROM trip WHERE trip_id = p_trip_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sefer bulunamadı (id=%).', p_trip_id;
    END IF;
    IF v_status IN (3, 4) THEN
        RAISE EXCEPTION 'Tamamlanmış veya zaten iptal edilmiş sefer iptal edilemez.';
    END IF;

    UPDATE trip SET status_id = 4 WHERE trip_id = p_trip_id;
END;
$$;


--
-- Name: sp_yolcu_kayit(character varying, character varying, character varying, character varying, character varying, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.sp_yolcu_kayit(IN p_first_name character varying, IN p_last_name character varying, IN p_email character varying, IN p_phone character varying, IN p_password character varying, INOUT p_user_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN
        RAISE EXCEPTION 'Bu e-posta adresi zaten kayıtlı: %', p_email;
    END IF;
    IF length(p_password) < 6 THEN
        RAISE EXCEPTION 'Şifre en az 6 karakter olmalı.';
    END IF;

    INSERT INTO users (role_id, first_name, last_name, email, phone, password_hash)
    VALUES (3, p_first_name, p_last_name, p_email, p_phone,
            crypt(p_password, gen_salt('bf')))
    RETURNING user_id INTO p_user_id;
END;
$$;


--
-- Name: trg_fn_bilet_kontrol(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_fn_bilet_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_trip_bus   INT;
    v_trip_stat  INT;
    v_trip_price NUMERIC(10,2);
    v_seat_bus   INT;
BEGIN
    SELECT bus_id, status_id, price
      INTO v_trip_bus, v_trip_stat, v_trip_price
      FROM trip WHERE trip_id = NEW.trip_id;

    SELECT bus_id INTO v_seat_bus FROM seat WHERE seat_id = NEW.seat_id;

    IF v_seat_bus IS DISTINCT FROM v_trip_bus THEN
        RAISE EXCEPTION 'Seçilen koltuk (id=%) bu seferin otobüsüne ait değil.', NEW.seat_id;
    END IF;

    IF NEW.status_id = 1 AND v_trip_stat <> 1 THEN
        RAISE EXCEPTION 'Yalnızca "Planlandı" durumundaki seferler için bilet satılabilir.';
    END IF;

    NEW.paid_price := COALESCE(NEW.paid_price, v_trip_price);
    RETURN NEW;
END;
$$;


--
-- Name: trg_fn_bilet_log(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_fn_bilet_log() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO ticket_log (ticket_id, action, old_status_id, new_status_id)
        VALUES (NEW.ticket_id, 'SATIN_ALMA', NULL, NEW.status_id);
    ELSIF OLD.status_id IS DISTINCT FROM NEW.status_id THEN
        INSERT INTO ticket_log (ticket_id, action, old_status_id, new_status_id)
        VALUES (NEW.ticket_id, 'DURUM_DEGISTI', OLD.status_id, NEW.status_id);
    END IF;
    RETURN NEW;
END;
$$;


--
-- Name: trg_fn_otobus_koltuk(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_fn_otobus_koltuk() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_adet INT;
BEGIN
    SELECT CASE type_name WHEN '2+1' THEN 30 WHEN '2+2' THEN 40 ELSE 27 END
      INTO v_adet
      FROM bus_type WHERE bus_type_id = NEW.bus_type_id;

    INSERT INTO seat (bus_id, seat_no)
    SELECT NEW.bus_id, g FROM generate_series(1, v_adet) AS g;

    RETURN NEW;
END;
$$;


--
-- Name: trg_fn_sefer_iptal(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_fn_sefer_iptal() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE ticket
       SET status_id = 2
     WHERE trip_id = NEW.trip_id
       AND status_id = 1;
    RETURN NEW;
END;
$$;


--
-- Name: trg_fn_trip_cakisma(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trg_fn_trip_cakisma() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status_id <> 4 AND EXISTS (
        SELECT 1
        FROM trip t
        WHERE t.bus_id   = NEW.bus_id
          AND t.status_id <> 4
          AND t.trip_id  <> COALESCE(NEW.trip_id, -1)
          AND NEW.departure_time < t.arrival_time
          AND NEW.arrival_time   > t.departure_time
    ) THEN
        RAISE EXCEPTION 'Otobüs (id=%) bu saat aralığında başka bir seferde görevli.', NEW.bus_id;
    END IF;
    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: bus; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bus (
    bus_id integer NOT NULL,
    plate_no character varying(15) NOT NULL,
    bus_type_id integer NOT NULL,
    company_id integer NOT NULL
);


--
-- Name: bus_bus_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.bus ALTER COLUMN bus_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.bus_bus_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bus_company; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bus_company (
    company_id integer NOT NULL,
    company_name character varying(100) NOT NULL,
    phone character varying(20),
    email character varying(100)
);


--
-- Name: bus_company_company_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.bus_company ALTER COLUMN company_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.bus_company_company_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bus_type; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bus_type (
    bus_type_id integer NOT NULL,
    type_name character varying(50) NOT NULL
);


--
-- Name: bus_type_bus_type_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.bus_type ALTER COLUMN bus_type_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.bus_type_bus_type_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: city; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.city (
    city_id integer NOT NULL,
    city_name character varying(50) NOT NULL
);


--
-- Name: city_city_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.city ALTER COLUMN city_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.city_city_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: passenger; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.passenger (
    passenger_id integer NOT NULL,
    tc_no character(11) NOT NULL,
    first_name character varying(50) NOT NULL,
    last_name character varying(50) NOT NULL,
    CONSTRAINT passenger_tc_no_check CHECK ((tc_no ~ '^[0-9]{11}$'::text))
);


--
-- Name: passenger_passenger_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.passenger ALTER COLUMN passenger_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.passenger_passenger_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.role (
    role_id integer NOT NULL,
    role_name character varying(30) NOT NULL
);


--
-- Name: route; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.route (
    route_id integer NOT NULL,
    origin_terminal_id integer NOT NULL,
    dest_terminal_id integer NOT NULL,
    distance_km integer NOT NULL,
    duration_min integer NOT NULL,
    CONSTRAINT chk_route_terminals CHECK ((origin_terminal_id <> dest_terminal_id)),
    CONSTRAINT route_distance_km_check CHECK ((distance_km > 0)),
    CONSTRAINT route_duration_min_check CHECK ((duration_min > 0))
);


--
-- Name: route_route_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.route ALTER COLUMN route_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.route_route_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: seat; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.seat (
    seat_id integer NOT NULL,
    bus_id integer NOT NULL,
    seat_no integer NOT NULL,
    CONSTRAINT seat_seat_no_check CHECK ((seat_no > 0))
);


--
-- Name: seat_seat_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.seat ALTER COLUMN seat_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.seat_seat_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: terminal; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.terminal (
    terminal_id integer NOT NULL,
    terminal_name character varying(100) NOT NULL,
    address character varying(255),
    city_id integer NOT NULL
);


--
-- Name: terminal_terminal_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.terminal ALTER COLUMN terminal_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.terminal_terminal_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ticket; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ticket (
    ticket_id integer NOT NULL,
    user_id integer NOT NULL,
    trip_id integer NOT NULL,
    seat_id integer NOT NULL,
    passenger_id integer NOT NULL,
    purchase_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    paid_price numeric(10,2) NOT NULL,
    status_id integer DEFAULT 1 NOT NULL,
    CONSTRAINT ticket_paid_price_check CHECK ((paid_price >= (0)::numeric))
);


--
-- Name: ticket_log; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ticket_log (
    log_id integer NOT NULL,
    ticket_id integer NOT NULL,
    action character varying(30) NOT NULL,
    old_status_id integer,
    new_status_id integer,
    changed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


--
-- Name: ticket_log_log_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ticket_log ALTER COLUMN log_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ticket_log_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ticket_status; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ticket_status (
    status_id integer NOT NULL,
    status_name character varying(30) NOT NULL
);


--
-- Name: ticket_ticket_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ticket ALTER COLUMN ticket_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ticket_ticket_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: trip; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trip (
    trip_id integer NOT NULL,
    route_id integer NOT NULL,
    bus_id integer NOT NULL,
    departure_time timestamp without time zone NOT NULL,
    arrival_time timestamp without time zone NOT NULL,
    price numeric(10,2) NOT NULL,
    platform_no character varying(10),
    status_id integer DEFAULT 1 NOT NULL,
    CONSTRAINT chk_trip_times CHECK ((arrival_time > departure_time)),
    CONSTRAINT trip_price_check CHECK ((price >= (0)::numeric))
);


--
-- Name: trip_status; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trip_status (
    status_id integer NOT NULL,
    status_name character varying(30) NOT NULL
);


--
-- Name: trip_trip_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.trip ALTER COLUMN trip_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.trip_trip_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    user_id integer NOT NULL,
    role_id integer NOT NULL,
    first_name character varying(50) NOT NULL,
    last_name character varying(50) NOT NULL,
    email character varying(100) NOT NULL,
    phone character varying(20),
    password_hash character varying(255) NOT NULL,
    company_id integer
);


--
-- Name: users_user_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.users ALTER COLUMN user_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.users_user_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vw_firma_gelir; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_firma_gelir AS
 SELECT bc.company_id,
    bc.company_name,
    count(DISTINCT t.trip_id) AS sefer_sayisi,
    count(k.ticket_id) AS bilet_sayisi,
    COALESCE(sum(k.paid_price), (0)::numeric) AS toplam_gelir
   FROM (((public.bus_company bc
     LEFT JOIN public.bus b ON ((b.company_id = bc.company_id)))
     LEFT JOIN public.trip t ON ((t.bus_id = b.bus_id)))
     LEFT JOIN public.ticket k ON (((k.trip_id = t.trip_id) AND (k.status_id = ANY (ARRAY[1, 3])))))
  GROUP BY bc.company_id, bc.company_name;


--
-- Name: vw_sefer_doluluk; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.vw_sefer_doluluk AS
 SELECT t.trip_id,
    oc.city_name AS kalkis,
    dc.city_name AS varis,
    t.departure_time,
    t.arrival_time,
    bc.company_id,
    bc.company_name,
    b.plate_no,
    t.price,
    t.status_id,
    ts.status_name AS sefer_durumu,
    cap.kapasite,
    COALESCE(sold.satilan, (0)::bigint) AS satilan,
    (cap.kapasite - COALESCE(sold.satilan, (0)::bigint)) AS bos,
    round(((100.0 * (COALESCE(sold.satilan, (0)::bigint))::numeric) / (NULLIF(cap.kapasite, 0))::numeric), 1) AS doluluk_yuzde
   FROM ((((((((((public.trip t
     JOIN public.route r ON ((r.route_id = t.route_id)))
     JOIN public.terminal ot ON ((ot.terminal_id = r.origin_terminal_id)))
     JOIN public.city oc ON ((oc.city_id = ot.city_id)))
     JOIN public.terminal dt ON ((dt.terminal_id = r.dest_terminal_id)))
     JOIN public.city dc ON ((dc.city_id = dt.city_id)))
     JOIN public.bus b ON ((b.bus_id = t.bus_id)))
     JOIN public.bus_company bc ON ((bc.company_id = b.company_id)))
     JOIN public.trip_status ts ON ((ts.status_id = t.status_id)))
     JOIN LATERAL ( SELECT count(*) AS kapasite
           FROM public.seat s
          WHERE (s.bus_id = t.bus_id)) cap ON (true))
     LEFT JOIN LATERAL ( SELECT count(*) AS satilan
           FROM public.ticket k
          WHERE ((k.trip_id = t.trip_id) AND (k.status_id <> 2))) sold ON (true));


--
-- Name: bus_company bus_company_company_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus_company
    ADD CONSTRAINT bus_company_company_name_key UNIQUE (company_name);


--
-- Name: bus_company bus_company_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus_company
    ADD CONSTRAINT bus_company_pkey PRIMARY KEY (company_id);


--
-- Name: bus bus_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus
    ADD CONSTRAINT bus_pkey PRIMARY KEY (bus_id);


--
-- Name: bus bus_plate_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus
    ADD CONSTRAINT bus_plate_no_key UNIQUE (plate_no);


--
-- Name: bus_type bus_type_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus_type
    ADD CONSTRAINT bus_type_pkey PRIMARY KEY (bus_type_id);


--
-- Name: bus_type bus_type_type_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus_type
    ADD CONSTRAINT bus_type_type_name_key UNIQUE (type_name);


--
-- Name: city city_city_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.city
    ADD CONSTRAINT city_city_name_key UNIQUE (city_name);


--
-- Name: city city_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.city
    ADD CONSTRAINT city_pkey PRIMARY KEY (city_id);


--
-- Name: passenger passenger_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.passenger
    ADD CONSTRAINT passenger_pkey PRIMARY KEY (passenger_id);


--
-- Name: passenger passenger_tc_no_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.passenger
    ADD CONSTRAINT passenger_tc_no_key UNIQUE (tc_no);


--
-- Name: role role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.role
    ADD CONSTRAINT role_pkey PRIMARY KEY (role_id);


--
-- Name: role role_role_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.role
    ADD CONSTRAINT role_role_name_key UNIQUE (role_name);


--
-- Name: route route_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route
    ADD CONSTRAINT route_pkey PRIMARY KEY (route_id);


--
-- Name: seat seat_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seat
    ADD CONSTRAINT seat_pkey PRIMARY KEY (seat_id);


--
-- Name: terminal terminal_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.terminal
    ADD CONSTRAINT terminal_pkey PRIMARY KEY (terminal_id);


--
-- Name: ticket_log ticket_log_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket_log
    ADD CONSTRAINT ticket_log_pkey PRIMARY KEY (log_id);


--
-- Name: ticket ticket_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_pkey PRIMARY KEY (ticket_id);


--
-- Name: ticket_status ticket_status_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket_status
    ADD CONSTRAINT ticket_status_pkey PRIMARY KEY (status_id);


--
-- Name: ticket_status ticket_status_status_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket_status
    ADD CONSTRAINT ticket_status_status_name_key UNIQUE (status_name);


--
-- Name: trip trip_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip
    ADD CONSTRAINT trip_pkey PRIMARY KEY (trip_id);


--
-- Name: trip_status trip_status_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip_status
    ADD CONSTRAINT trip_status_pkey PRIMARY KEY (status_id);


--
-- Name: trip_status trip_status_status_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip_status
    ADD CONSTRAINT trip_status_status_name_key UNIQUE (status_name);


--
-- Name: route uq_route; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route
    ADD CONSTRAINT uq_route UNIQUE (origin_terminal_id, dest_terminal_id);


--
-- Name: seat uq_seat; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seat
    ADD CONSTRAINT uq_seat UNIQUE (bus_id, seat_no);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (user_id);


--
-- Name: idx_terminal_city; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_terminal_city ON public.terminal USING btree (city_id);


--
-- Name: idx_ticket_log_tkt; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ticket_log_tkt ON public.ticket_log USING btree (ticket_id);


--
-- Name: idx_ticket_trip; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ticket_trip ON public.ticket USING btree (trip_id);


--
-- Name: idx_ticket_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ticket_user ON public.ticket USING btree (user_id);


--
-- Name: idx_trip_bus; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trip_bus ON public.trip USING btree (bus_id);


--
-- Name: idx_trip_departure; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trip_departure ON public.trip USING btree (departure_time);


--
-- Name: idx_trip_route; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trip_route ON public.trip USING btree (route_id);


--
-- Name: uq_ticket_trip_seat_active; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_ticket_trip_seat_active ON public.ticket USING btree (trip_id, seat_id) WHERE (status_id <> 2);


--
-- Name: ticket trg_bilet_kontrol; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bilet_kontrol BEFORE INSERT ON public.ticket FOR EACH ROW EXECUTE FUNCTION public.trg_fn_bilet_kontrol();


--
-- Name: ticket trg_bilet_log; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bilet_log AFTER INSERT OR UPDATE OF status_id ON public.ticket FOR EACH ROW EXECUTE FUNCTION public.trg_fn_bilet_log();


--
-- Name: bus trg_otobus_koltuk; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_otobus_koltuk AFTER INSERT ON public.bus FOR EACH ROW EXECUTE FUNCTION public.trg_fn_otobus_koltuk();


--
-- Name: trip trg_sefer_iptal; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sefer_iptal AFTER UPDATE OF status_id ON public.trip FOR EACH ROW WHEN (((old.status_id <> 4) AND (new.status_id = 4))) EXECUTE FUNCTION public.trg_fn_sefer_iptal();


--
-- Name: trip trg_trip_cakisma; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_trip_cakisma BEFORE INSERT OR UPDATE OF bus_id, departure_time, arrival_time, status_id ON public.trip FOR EACH ROW EXECUTE FUNCTION public.trg_fn_trip_cakisma();


--
-- Name: bus bus_bus_type_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus
    ADD CONSTRAINT bus_bus_type_id_fkey FOREIGN KEY (bus_type_id) REFERENCES public.bus_type(bus_type_id);


--
-- Name: bus bus_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bus
    ADD CONSTRAINT bus_company_id_fkey FOREIGN KEY (company_id) REFERENCES public.bus_company(company_id);


--
-- Name: route route_dest_terminal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route
    ADD CONSTRAINT route_dest_terminal_id_fkey FOREIGN KEY (dest_terminal_id) REFERENCES public.terminal(terminal_id);


--
-- Name: route route_origin_terminal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route
    ADD CONSTRAINT route_origin_terminal_id_fkey FOREIGN KEY (origin_terminal_id) REFERENCES public.terminal(terminal_id);


--
-- Name: seat seat_bus_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.seat
    ADD CONSTRAINT seat_bus_id_fkey FOREIGN KEY (bus_id) REFERENCES public.bus(bus_id) ON DELETE CASCADE;


--
-- Name: terminal terminal_city_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.terminal
    ADD CONSTRAINT terminal_city_id_fkey FOREIGN KEY (city_id) REFERENCES public.city(city_id);


--
-- Name: ticket ticket_passenger_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_passenger_id_fkey FOREIGN KEY (passenger_id) REFERENCES public.passenger(passenger_id);


--
-- Name: ticket ticket_seat_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_seat_id_fkey FOREIGN KEY (seat_id) REFERENCES public.seat(seat_id);


--
-- Name: ticket ticket_status_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_status_id_fkey FOREIGN KEY (status_id) REFERENCES public.ticket_status(status_id);


--
-- Name: ticket ticket_trip_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_trip_id_fkey FOREIGN KEY (trip_id) REFERENCES public.trip(trip_id);


--
-- Name: ticket ticket_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ticket
    ADD CONSTRAINT ticket_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(user_id);


--
-- Name: trip trip_bus_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip
    ADD CONSTRAINT trip_bus_id_fkey FOREIGN KEY (bus_id) REFERENCES public.bus(bus_id);


--
-- Name: trip trip_route_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip
    ADD CONSTRAINT trip_route_id_fkey FOREIGN KEY (route_id) REFERENCES public.route(route_id);


--
-- Name: trip trip_status_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip
    ADD CONSTRAINT trip_status_id_fkey FOREIGN KEY (status_id) REFERENCES public.trip_status(status_id);


--
-- Name: users users_company_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_company_id_fkey FOREIGN KEY (company_id) REFERENCES public.bus_company(company_id);


--
-- Name: users users_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.role(role_id);


--
-- PostgreSQL database dump complete
--


