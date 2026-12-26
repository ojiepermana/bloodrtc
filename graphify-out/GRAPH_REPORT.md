# Graph Report - rtc  (2026-12-26)

## Corpus Check
- 127 files · ~127,711 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 1108 nodes · 3649 edges · 33 communities
- Extraction: 77% EXTRACTED · 23% INFERRED · 0% AMBIGUOUS · INFERRED: 831 edges (avg confidence: 0.86)
- Token cost: unavailable for semantic extraction. Zero counters in cost.json mean unmetered usage.
- Scan coverage: 56 code files and 71 documents detected. Three additional Blood files were mapped from their source and checked against the Blood symbol list, for 130 files in total. A stock Graphify refresh may omit the Blood supplement.
- The C parser initially missed tailrtc_drain_tx_slab at tailrtc/src/tailrtc_media.c line 505. Separate temporary Windows and Unix branches recovered the symbol and 24 edges. External header references identify the source include site. 122 symbol stubs have no source location.
- Integrity: 3,694 raw edges, 0 missing or dangling endpoints and 0 self loops. Graphify merged 45 extra occurrences across 43 pairs. All occurrences within each pair use the same relationship. See [repeated edges](repeated-edges.json) for locations.
- The graph includes proposed functionality as documentation. Inferred similarities between Blood and C do not imply that the session engine has been ported.
- Snapshot boundary: the scan began before concurrent edits to spec 0002 and package.blood and the creation of transport.blood and native/. These changes are outside this snapshot.
- Incremental change: AGENTS.md added one graph maintenance rule and one relationship. Other source snapshots remain unchanged.

## Community Hubs (Navigation)
- Statistik sesi TailRTC
- Peta modul TailRTC
- Format frame video
- Konfigurasi sesi
- Sesi dan uji konektivitas
- SCTP dan DataChannel
- Operasi kurva P256
- DTLS dengan Mbed TLS
- Pemeriksaan ICE dan STUN
- Prototipe Blood dan pengujian
- Negosiasi dan interoperabilitas browser
- Penguraian tawaran SDP
- Pemaketan video RTP
- Abstraksi sistem operasi
- Pembentukan jawaban SDP
- Estimasi bandwidth TWCC
- Transport dan antrean media
- Proteksi SRTP dan SRTCP
- Kriptografi Windows CNG
- Kriptografi Apple
- DTLS dengan OpenSSL
- Build dan lisensi
- Spesifikasi transport lintas platform
- Spesifikasi media dan kinerja
- Cakupan jaringan dan identitas
- Bukti pengujian lokal
- Indeks cakupan bloodrtc

## God Nodes (most connected - your core abstractions)
1. `Spesifikasi bloodrtc (Proposed)` - 59 edges
2. `Delapan target yang didaftarkan CMake` - 43 edges
3. `run_m3_audio_renegotiation_and_dc_scenario()` - 40 edges
4. `tailrtc_bwe_on_twcc_feedback()` - 36 edges
5. `tailrtc_stats_s` - 35 edges
6. `tailrtc_handle_offer()` - 33 edges
7. `tailrtc_sctp_feed_packet()` - 33 edges
8. `Scope bloodrtc` - 33 edges
9. `run_session_scenario()` - 30 edges
10. `io_thread_main()` - 29 edges

## Surprising Connections (you probably didn't know these)
- `rtp_sender_header_len()` --semantically_similar_to--> `tailrtc_rtp_sender_header_len()`  [INFERRED] [semantically similar]
  rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `pack_playout_delay()` --semantically_similar_to--> `tailrtc_rtp_sender_set_playout_delay_bounds()`  [INFERRED] [semantically similar]
  rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `update_playout_delay()` --semantically_similar_to--> `tailrtc_rtp_sender_update_playout_delay()`  [INFERRED] [semantically similar]
  rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `Scope 0006. Penutupan dan kegagalan sesi` --conceptually_related_to--> `tailrtc_destroy()`  [INFERRED]
  docs/scope/0006-penutupan-dan-kegagalan-sesi.md → tailrtc/src/tailrtc.c
- `Scope 0023. Statistik sesi untuk aplikasi` --conceptually_related_to--> `tailrtc_get_stats()`  [INFERRED]
  docs/scope/0023-statistik-sesi-untuk-aplikasi.md → tailrtc/src/tailrtc.c

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Transport satu sesi** — docs_plan_02_sesi_dan_transport_dari_sesi_kosong_ke_jawaban_sdp, docs_plan_02_sesi_dan_transport_pemilihan_peer, docs_plan_02_sesi_dan_transport_kapan_transport_siap, docs_plan_02_sesi_dan_transport_satu_putaran_utas_i_o, docs_plan_02_sesi_dan_transport_perubahan_pada_sesi_berjalan [EXTRACTED 1.00]
- **Putaran umpan balik video** — docs_plan_03_media_dan_umpan_balik_dari_frame_ke_soket, docs_plan_03_media_dan_umpan_balik_kapasitas_dan_tekanan_antrean, docs_plan_03_media_dan_umpan_balik_umpan_balik_dari_penerima, docs_plan_03_media_dan_umpan_balik_dari_twcc_ke_target_bitrate, docs_plan_03_media_dan_umpan_balik_membaca_penghitung [EXTRACTED 1.00]
- **Pertukaran DataChannel** — docs_plan_04_datachannel_empat_peristiwa_sebelum_bertukar_pesan, docs_plan_04_datachannel_mengapa_label_kanal_berpengaruh, docs_plan_04_datachannel_satu_pesan_keluar, docs_plan_04_datachannel_saat_pengiriman_tertahan, docs_plan_04_datachannel_satu_pesan_masuk_ketika_urutan_berubah [EXTRACTED 1.00]
- **Sesi IPv4 dengan video dan input** — docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_scope_0003_jawaban_sdp_untuk_beberapa_bagian_media_doc, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_doc, docs_scope_0005_identitas_peer_dan_proteksi_transport_doc, docs_scope_0007_pengiriman_h264_doc, docs_scope_0015_pembukaan_dan_pemilihan_kanal_doc, docs_scope_0006_penutupan_dan_kegagalan_sesi_doc [INFERRED 0.85]
- **Pemulihan aliran saat jaringan sibuk** — docs_scope_0011_antrean_dan_pengaturan_laju_video_doc, docs_scope_0013_pengiriman_opus_doc, docs_scope_0017_pemulihan_dan_urutan_pesan_doc, docs_scope_0022_pengiriman_serentak_saat_jaringan_sibuk_doc [INFERRED 0.85]
- **Bukti interoperabilitas dan kinerja** — docs_scope_0024_pengirim_pada_tiga_sistem_operasi_doc, docs_scope_0025_interoperabilitas_browser_desktop_doc, docs_scope_0026_pengukuran_kinerja_sesi_doc [INFERRED 0.85]
- **Kesiapan sesi IPv4 dan kanal input** — docs_specs_0002_video_dan_input_dalam_satu_sesi_ipv4_satu_pemilik_i_o_dan_status_jalur_terpisah, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_persetujuan_ice_per_generasi_jalur, docs_specs_0005_identitas_peer_dan_proteksi_transport_aktivasi_dtls_dan_srtp_setelah_verifikasi, docs_specs_0015_pembukaan_dan_pemilihan_kanal_pemilihan_aliran_balasan_dcep [INFERRED 0.85]
- **Pemulihan media dan pesan pada soket sibuk** — docs_specs_0022_pengiriman_serentak_saat_jaringan_sibuk_batas_kerja_tiap_putaran_i_o, docs_specs_0011_antrean_dan_pengaturan_laju_video_reservasi_frame_utuh_dan_pacer_video, docs_specs_0013_pengiriman_opus_antrean_prioritas_opus, docs_specs_0017_pemulihan_dan_urutan_pesan_urutan_per_aliran_dan_pemulihan_sctp [INFERRED 0.85]
- **Pengukuran pengirim dan penerima browser** — docs_specs_0023_statistik_sesi_untuk_aplikasi_salinan_sessionstats_dan_penghitung_lokal, docs_specs_0025_interoperabilitas_browser_desktop_matriks_sembilan_pasangan_browser_dan_pengirim, docs_specs_0026_pengukuran_kinerja_sesi_perbandingan_pengukuran_sesi_berpasangan [INFERRED 0.85]

## Communities (33 total, 0 thin omitted)

### Community 14 - "Statistik sesi TailRTC"
Cohesion: 0.06
Nodes (33): tailrtc_stats_s, audio_bytes_sent, audio_enabled, audio_packets_sent, audio_stereo, available_outgoing_bitrate_bps, bytes_sent, connected (+25 more)

### Community 20 - "Peta modul TailRTC"
Cohesion: 0.21
Nodes (14): tailrtc_s, stdbool.h, stddef.h, stdint.h, TailRemote 1ee59df1, Benchmark libwebrtc M158, Host WebRTC desktop, TailRTC C11 (+6 more)

### Community 23 - "Format frame video"
Cohesion: 0.14
Nodes (14): tailrtc_video_frame_s, codec, data, is_avcc, is_keyframe, len, pps, pps_len (+6 more)

### Community 25 - "Konfigurasi sesi"
Cohesion: 0.33
Nodes (6): tailrtc_config_s, max_bitrate_bps, min_bitrate_bps, mtu, tailscale_only, user_data

### Community 0 - "Sesi dan uji konektivitas"
Cohesion: 0.05
Nodes (114): tailrtc_demux_packet(), tailrtc_sctp_create(), tailrtc_sctp_destroy(), tailrtc_sdp_audio_send_enabled(), tailrtc_srtp_create(), tailrtc_srtp_destroy(), tailrtc_srtp_global_init(), disable_udp_connreset() (+106 more)

### Community 1 - "SCTP dan DataChannel"
Cohesion: 0.07
Nodes (96): crc32c_update(), sctp_advance_in_ssn(), sctp_alloc_tx_chunk(), sctp_deliver_ordered_chunk(), sctp_dispatch_message(), sctp_drain_rx_ooo(), sctp_drain_user_queue(), sctp_enqueue_chunks() (+88 more)

### Community 10 - "Operasi kurva P256"
Cohesion: 0.11
Nodes (41): mbedtls_ecdh_gen_public(), mbedtls_ecdsa_genkey(), mbedtls_ecp_copy(), mbedtls_ecp_curve_info_from_grp_id(), mbedtls_ecp_curve_info_from_name(), mbedtls_ecp_curve_info_from_tls_id(), mbedtls_ecp_curve_list(), mbedtls_ecp_gen_key() (+33 more)

### Community 11 - "DTLS dengan Mbed TLS"
Cohesion: 0.12
Nodes (33): der_put_bit_string(), der_put_bytes(), der_put_len(), der_put_tlv(), der_put_u8(), der_wrap(), dtls_export_keys_cb(), dtls_generate_self_signed_cert() (+25 more)

### Community 12 - "Pemeriksaan ICE dan STUN"
Cohesion: 0.15
Nodes (34): ct_memeq(), hmac_sha1(), hmac_sha256(), is_zero_tx_id(), stun_check_auth_attr(), tailrtc_crc32(), tailrtc_sockaddr_eq(), tailrtc_stun_build_binding_request() (+26 more)

### Community 15 - "Prototipe Blood dan pengujian"
Cohesion: 0.18
Nodes (28): tailrtc_rtp_sender_set_playout_delay(), main(), pack_playout_delay(), rtp_sender_header_len(), Test playout bounds use 12 bits each, Test RTP extension IDs and word padding, Test RTT thresholds preserve previous delay in the transition range, update_playout_delay() (+20 more)

### Community 17 - "Negosiasi dan interoperabilitas browser"
Cohesion: 0.12
Nodes (28): main(), Spec 0002. Video dan input dalam satu sesi IPv4, RFC 5761, RFC 7983, RFC 8827, RFC 8831, Spec 0003. Jawaban SDP untuk beberapa bagian media, RFC 3264 (+20 more)

### Community 19 - "Penguraian tawaran SDP"
Cohesion: 0.23
Nodes (19): copy_str(), mid_in_bundle(), parse_bounded_int(), parse_bundle_group(), parse_candidate_line(), parse_direction_attr(), parse_fmtp_params(), parse_positive_u8() (+11 more)

### Community 2 - "Pemaketan video RTP"
Cohesion: 0.09
Nodes (65): emit_fu_fragments(), emit_hevc_ap(), emit_single_nal(), emit_stap_a(), packetize_nal_stream(), rtp_ext_len(), tailrtc_h264_packetize_frame(), tailrtc_h265_packetize_frame() (+57 more)

### Community 22 - "Abstraksi sistem operasi"
Cohesion: 0.14
Nodes (13): tailrtc_once_trampoline(), BOOL, PINIT_ONCE, PVOID, arpa/inet.h, BaseTsd.h, netinet/in.h, pthread.h (+5 more)

### Community 24 - "Pembentukan jawaban SDP"
Cohesion: 0.44
Nodes (9): append_candidates_once(), append_fmt(), append_msection_transport(), copy_str(), format_opus_fmtp(), sanitize_h265_fmtp(), tailrtc_sdp_generate_answer(), tailrtc_sdp_answer_params_t (+1 more)

### Community 3 - "Estimasi bandwidth TWCC"
Cohesion: 0.10
Nodes (62): aimd_update(), bwe_handle_silence_restart(), fb_bitmap_clear(), fb_bitmap_set(), fb_bitmap_test(), bwe_advance_loss_win(), bwe_is_sym_osc_delay(), loss_controller_update() (+54 more)

### Community 4 - "Transport dan antrean media"
Cohesion: 0.10
Nodes (64): tailrtc_rtcp_build_sr_clock(), compute_pacer_params(), handle_nack_retransmissions(), is_clean_lan_path(), is_path_actively_impaired(), is_path_impaired(), refill_pacer_tokens(), rtp_header_ts() (+56 more)

### Community 5 - "Proteksi SRTP dan SRTCP"
Cohesion: 0.07
Nodes (60): tailrtc_apple_random(), tailrtc_cng_random(), sctp_random_bytes(), ct_memcmp(), find_rtcp_ssrc(), find_rtp_ssrc(), has_free_rtcp_ssrc(), has_free_rtp_ssrc() (+52 more)

### Community 6 - "Kriptografi Windows CNG"
Cohesion: 0.07
Nodes (59): cng_ctr_inc(), cng_hash_clone(), cng_hash_finish(), cng_hash_free(), cng_hash_starts(), cng_hash_update(), cng_p256_gen_keypair(), cng_p256_import_priv() (+51 more)

### Community 7 - "Kriptografi Apple"
Cohesion: 0.07
Nodes (52): apple_ctr_inc(), apple_der_encode_uint(), apple_p256_attrs(), apple_p256_check_scalar(), apple_p256_gen_keypair(), apple_p256_import_priv(), apple_p256_import_pub(), apple_p256_lookup_cached_pub() (+44 more)

### Community 8 - "DTLS dengan OpenSSL"
Cohesion: 0.07
Nodes (43): dtls_bio_create(), dtls_bio_ctrl(), dtls_bio_destroy(), dtls_bio_read(), dtls_bio_write(), dtls_generate_self_signed_cert(), dtls_step_handshake(), dtls_timer_cb() (+35 more)

### Community 21 - "Build dan lisensi"
Cohesion: 0.17
Nodes (12): build_mbedtls_min.sh script, Mbed TLS, OpenSSL 3.0, Pustaka statis TailRTC, TAILRTC_DTLS_SERVER_ONLY, GNU AGPL 3.0, TailOpus dan RFC 6716, Virtual Display Driver (+4 more)

### Community 13 - "Spesifikasi transport lintas platform"
Cohesion: 0.11
Nodes (33): 1. Peta modul dan dependensi, 2. Sesi, negosiasi, dan transport, 6. Risiko dan urutan pendalaman, Rencana kajian TailRTC untuk bloodrtc, Spec 0004. Pemilihan peer dan persetujuan ICE, RFC 7675, RFC 8445, RFC 8489 (+25 more)

### Community 16 - "Spesifikasi media dan kinerja"
Cohesion: 0.15
Nodes (28): 3. Media, pengiriman ulang, dan estimasi bandwidth, Spec 0007. Pengiriman H.264, RFC 3550, RFC 6184, Spec 0009. Laporan RTCP dan permintaan keyframe, RFC 4585, RFC 5104, Spec 0010. Pengiriman ulang melalui RTX (+20 more)

### Community 18 - "Cakupan jaringan dan identitas"
Cohesion: 0.14
Nodes (21): LAN IPv4 dan loopback, SDP, Persetujuan ICE, Verifikasi jalur STUN, Peran dan identitas DTLS, Proteksi laporan SRTCP, Proteksi media SRTP, Pembukaan kanal DCEP (+13 more)

### Community 26 - "Bukti pengujian lokal"
Cohesion: 1.00
Nodes (3): Bukti integrasi yang belum tersedia, 5. Peta pengujian dan kekuatan bukti, Hasil pemeriksaan lokal

### Community 9 - "Indeks cakupan bloodrtc"
Cohesion: 0.10
Nodes (42): BUNDLE dan urutan MID, Jenis muatan RTP (PT), Penutupan dari callback, Annex B, Video H.264 mode 1, HEVC Main10, Permintaan keyframe melalui PLI atau FIR, Laporan RTCP (+34 more)

## Knowledge Gaps
- **119 isolated node(s):** `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent`, `audio_stereo`, `available_outgoing_bitrate_bps` (+114 more)
  These have ≤1 connection - possible missing edges or undocumented components.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `string.h` connect `Pemaketan video RTP` to `Sesi dan uji konektivitas`, `SCTP dan DataChannel`, `Estimasi bandwidth TWCC`, `Transport dan antrean media`, `Proteksi SRTP dan SRTCP`, `Kriptografi Windows CNG`, `Kriptografi Apple`, `DTLS dengan OpenSSL`, `Operasi kurva P256`, `DTLS dengan Mbed TLS`, `Pemeriksaan ICE dan STUN`, `Penguraian tawaran SDP`, `Pembentukan jawaban SDP`?**
  _High betweenness centrality (0.243) - this node is a cross-community bridge._
- **Why does `Spesifikasi bloodrtc (Proposed)` connect `Indeks cakupan bloodrtc` to `Sesi dan uji konektivitas`, `SCTP dan DataChannel`, `Transport dan antrean media`, `Spesifikasi transport lintas platform`, `Prototipe Blood dan pengujian`, `Spesifikasi media dan kinerja`, `Negosiasi dan interoperabilitas browser`, `Cakupan jaringan dan identitas`, `Peta modul TailRTC`, `Bukti pengujian lokal`?**
  _High betweenness centrality (0.072) - this node is a cross-community bridge._
- **Why does `Dependensi build acuan` connect `Build dan lisensi` to `Transport dan antrean media`, `Proteksi SRTP dan SRTCP`, `Kriptografi Windows CNG`, `Kriptografi Apple`, `Operasi kurva P256`, `Spesifikasi transport lintas platform`, `Abstraksi sistem operasi`?**
  _High betweenness centrality (0.056) - this node is a cross-community bridge._
- **Are the 29 inferred relationships involving `run_m3_audio_renegotiation_and_dc_scenario()` (e.g. with `tailrtc_demux_packet()` and `tailrtc_sctp_create()`) actually correct?**
  _`run_m3_audio_renegotiation_and_dc_scenario()` has 29 INFERRED edges - model-reasoned connections that need verification._
- **Are the 27 inferred relationships involving `tailrtc_bwe_on_twcc_feedback()` (e.g. with `Scope 0012. Estimasi bandwidth dan batas bitrate` and `loss_controller_update()`) actually correct?**
  _`tailrtc_bwe_on_twcc_feedback()` has 27 INFERRED edges - model-reasoned connections that need verification._
- **What connects `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent` to the rest of the system?**
  _119 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Statistik sesi TailRTC` be split into smaller, more focused modules?**
  _Cohesion score 0.06060606060606061 - nodes in this community are weakly interconnected._