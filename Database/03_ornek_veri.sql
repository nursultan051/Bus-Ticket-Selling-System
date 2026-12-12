-- 03_ornek_veri.sql : Örnek veriler (01 ve 02 dosyalarından sonra çalıştırın)
-- Not: trg_otobus_koltuk ve trg_bilet_log trigger'ları bu yükleme sırasında devre dışı bırakılır (pg_dump session_replication_role).
SET session_replication_role = replica;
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
-- Data for Name: bus_company; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bus_company (company_id, company_name, phone, email) FROM stdin;
1	Anadolu Ekspres	0212 555 01 01	info@anadoluekspres.example
2	Başkent Turizm	0312 555 02 02	info@baskentturizm.example
3	Ege Seyahat	0232 555 03 03	info@egeseyahat.example
\.


--
-- Data for Name: bus_type; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bus_type (bus_type_id, type_name) FROM stdin;
1	2+1
2	2+2
3	VIP
\.


--
-- Data for Name: bus; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bus (bus_id, plate_no, bus_type_id, company_id) FROM stdin;
1	35 CCC 004	1	3
2	06 BBB 005	1	2
3	06 BBB 002	2	2
4	06 BBB 006	2	2
5	34 AAA 001	2	1
6	34 AAA 003	3	1
\.


--
-- Data for Name: city; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.city (city_id, city_name) FROM stdin;
1	İstanbul
2	Ankara
3	İzmir
4	Bursa
5	Antalya
\.


--
-- Data for Name: passenger; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.passenger (passenger_id, tc_no, first_name, last_name) FROM stdin;
1	11111111110	Ayşe	Demir
2	22222222220	Murat	Demir
3	33333333330	Can	Yılmaz
4	44444444440	Elif	Şahin
5	55555555550	Zeynep	Arslan
\.


--
-- Data for Name: role; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.role (role_id, role_name) FROM stdin;
1	Admin
2	Firma Yetkilisi
3	Yolcu
\.


--
-- Data for Name: terminal; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.terminal (terminal_id, terminal_name, address, city_id) FROM stdin;
1	Esenler Otogarı	Esenler, Bayrampaşa / İstanbul	1
2	AŞTİ	Söğütözü, Çankaya / Ankara	2
3	İzmir Otogarı	Işıkkent, Bornova / İzmir	3
4	Bursa Terminali	Emek, Nilüfer / Bursa	4
5	Antalya Otogarı	Kepez / Antalya	5
\.


--
-- Data for Name: route; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.route (route_id, origin_terminal_id, dest_terminal_id, distance_km, duration_min) FROM stdin;
1	1	4	155	150
2	1	3	480	420
3	1	2	450	360
4	2	5	540	450
5	2	3	580	450
6	2	1	450	360
7	3	1	480	420
\.


--
-- Data for Name: seat; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.seat (seat_id, bus_id, seat_no) FROM stdin;
1	1	1
2	1	2
3	1	3
4	1	4
5	1	5
6	1	6
7	1	7
8	1	8
9	1	9
10	1	10
11	1	11
12	1	12
13	1	13
14	1	14
15	1	15
16	1	16
17	1	17
18	1	18
19	1	19
20	1	20
21	1	21
22	1	22
23	1	23
24	1	24
25	1	25
26	1	26
27	1	27
28	1	28
29	1	29
30	1	30
31	2	1
32	2	2
33	2	3
34	2	4
35	2	5
36	2	6
37	2	7
38	2	8
39	2	9
40	2	10
41	2	11
42	2	12
43	2	13
44	2	14
45	2	15
46	2	16
47	2	17
48	2	18
49	2	19
50	2	20
51	2	21
52	2	22
53	2	23
54	2	24
55	2	25
56	2	26
57	2	27
58	2	28
59	2	29
60	2	30
61	3	1
62	3	2
63	3	3
64	3	4
65	3	5
66	3	6
67	3	7
68	3	8
69	3	9
70	3	10
71	3	11
72	3	12
73	3	13
74	3	14
75	3	15
76	3	16
77	3	17
78	3	18
79	3	19
80	3	20
81	3	21
82	3	22
83	3	23
84	3	24
85	3	25
86	3	26
87	3	27
88	3	28
89	3	29
90	3	30
91	3	31
92	3	32
93	3	33
94	3	34
95	3	35
96	3	36
97	3	37
98	3	38
99	3	39
100	3	40
101	4	1
102	4	2
103	4	3
104	4	4
105	4	5
106	4	6
107	4	7
108	4	8
109	4	9
110	4	10
111	4	11
112	4	12
113	4	13
114	4	14
115	4	15
116	4	16
117	4	17
118	4	18
119	4	19
120	4	20
121	4	21
122	4	22
123	4	23
124	4	24
125	4	25
126	4	26
127	4	27
128	4	28
129	4	29
130	4	30
131	4	31
132	4	32
133	4	33
134	4	34
135	4	35
136	4	36
137	4	37
138	4	38
139	4	39
140	4	40
141	5	1
142	5	2
143	5	3
144	5	4
145	5	5
146	5	6
147	5	7
148	5	8
149	5	9
150	5	10
151	5	11
152	5	12
153	5	13
154	5	14
155	5	15
156	5	16
157	5	17
158	5	18
159	5	19
160	5	20
161	5	21
162	5	22
163	5	23
164	5	24
165	5	25
166	5	26
167	5	27
168	5	28
169	5	29
170	5	30
171	5	31
172	5	32
173	5	33
174	5	34
175	5	35
176	5	36
177	5	37
178	5	38
179	5	39
180	5	40
181	6	1
182	6	2
183	6	3
184	6	4
185	6	5
186	6	6
187	6	7
188	6	8
189	6	9
190	6	10
191	6	11
192	6	12
193	6	13
194	6	14
195	6	15
196	6	16
197	6	17
198	6	18
199	6	19
200	6	20
201	6	21
202	6	22
203	6	23
204	6	24
205	6	25
206	6	26
207	6	27
\.


--
-- Data for Name: ticket_status; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ticket_status (status_id, status_name) FROM stdin;
1	Aktif
2	İptal
3	Kullanıldı
\.


--
-- Data for Name: trip_status; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trip_status (status_id, status_name) FROM stdin;
1	Planlandı
2	Yolda
3	Tamamlandı
4	İptal
\.


--
-- Data for Name: trip; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trip (trip_id, route_id, bus_id, departure_time, arrival_time, price, platform_no, status_id) FROM stdin;
1	1	5	2026-12-03 10:00:00	2026-12-03 12:30:00	250.00	05	3
2	2	6	2026-12-07 21:30:00	2026-12-08 04:30:00	800.00	15	1
3	3	5	2026-12-06 09:00:00	2026-12-06 15:00:00	650.00	12	1
4	4	4	2026-12-09 23:00:00	2026-12-10 06:30:00	720.00	11	1
5	5	2	2026-12-07 08:00:00	2026-12-07 15:30:00	700.00	09	1
6	6	3	2026-12-06 22:00:00	2026-12-07 04:00:00	650.00	07	1
7	7	1	2026-12-08 10:00:00	2026-12-08 17:00:00	780.00	03	1
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (user_id, role_id, first_name, last_name, email, phone, password_hash, company_id) FROM stdin;
1	1	Sistem	Yöneticisi	admin@otobus.com	0500 000 00 00	$2a$06$k.d0rXjgHj8J2J4tu08I5OnBRgLz7LeO80QU65CtMY7eHn3ZKv4Hm	\N
2	2	Gürhan	Boğaz	firma@anadoluekspres.example	0532 111 11 11	$2a$06$OxFCodApnKsRfVz9AKAzLuwp8Zkn.1pOrNY5itbuBcZe4Z2ajKh8e	1
3	3	Ayşe	Demir	ayse@example.com	0533 222 22 22	$2a$06$FF00w7ECIvoOiymS5plZV.scFzlwCOfMhcoeSpYMPcfgWhVxCYkke	\N
4	3	Can	Yılmaz	can@example.com	0534 333 33 33	$2a$06$r61Dxvyddch19MTLs.Ad4.qWOsDLWLl7cv7V0JXLSwHkMGp.rxQZu	\N
5	3	Elif	Şahin	elif@example.com	0535 444 44 44	$2a$06$.eiIzSKadXkiYZUn.CDIr.jia.YiEkZfKfy08rf7W9xxK75MFn2W.	\N
6	3	Nursultan	Murat	nursultanmurat051@gmail.com	05314397471	$2a$06$/1BFHWyw5S6PmuMmbqP4N.MvzqgRzw3ySvYXn69uhSNjUoAD/kUf2	\N
11	2	Furkan	Akçatepe	firma@egeseyahat.example	\N	$2a$06$QMwgzX4sZ2rvl4zlLSq1vuuldZ/RVaZoHjGQHYn5CrZmI3GOGI1FC	3
12	2	Emirhan	Arslan	firma@baskentturizm.example	\N	$2a$06$eg4/UAKPrsbIMChaavFRN.xgdvji9MRg.ysQuHl2Uh/sh32u0br2.	2
\.


--
-- Data for Name: ticket; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ticket (ticket_id, user_id, trip_id, seat_id, passenger_id, purchase_date, paid_price, status_id) FROM stdin;
1	4	1	143	3	2026-12-01 14:49:44.170129	250.00	3
2	5	2	185	4	2026-12-02 14:49:44.170129	800.00	2
3	4	2	185	3	2026-12-03 14:49:44.170129	800.00	1
4	3	3	153	2	2026-12-04 14:49:44.170129	650.00	1
5	3	3	152	1	2026-12-04 14:49:44.170129	650.00	1
6	3	4	103	5	2026-12-04 14:49:44.170129	720.00	1
7	5	5	37	4	2026-12-04 14:49:44.170129	700.00	1
8	4	6	80	3	2026-12-03 14:49:44.170129	650.00	2
\.


--
-- Data for Name: ticket_log; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ticket_log (log_id, ticket_id, action, old_status_id, new_status_id, changed_at) FROM stdin;
\.


--
-- Name: bus_bus_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bus_bus_id_seq', 6, true);


--
-- Name: bus_company_company_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bus_company_company_id_seq', 3, true);


--
-- Name: bus_type_bus_type_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.bus_type_bus_type_id_seq', 3, true);


--
-- Name: city_city_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.city_city_id_seq', 5, true);


--
-- Name: passenger_passenger_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.passenger_passenger_id_seq', 5, true);


--
-- Name: route_route_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.route_route_id_seq', 7, true);


--
-- Name: seat_seat_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.seat_seat_id_seq', 207, true);


--
-- Name: terminal_terminal_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.terminal_terminal_id_seq', 5, true);


--
-- Name: ticket_log_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ticket_log_log_id_seq', 1, false);


--
-- Name: ticket_ticket_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ticket_ticket_id_seq', 8, true);


--
-- Name: trip_trip_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.trip_trip_id_seq', 7, true);


--
-- Name: users_user_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.users_user_id_seq', 12, true);


--
-- PostgreSQL database dump complete
--


SET session_replication_role = origin;
