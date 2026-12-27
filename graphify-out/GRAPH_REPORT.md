# Graph Report - rtc  (2026-12-27)

## Corpus Check
- 170 files · ~160,293 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 1485 nodes · 5437 edges · 48 communities (46 shown, 2 thin omitted)
- Extraction: 84% EXTRACTED · 16% INFERRED · 0% AMBIGUOUS · INFERRED: 867 edges (avg confidence: 0.86)
- Token cost: semantic extraction was unmetered.
- Incremental update at Git HEAD e7ed101556 includes 20 changed or added files and 0 deletions. Unrelated files retain their earlier snapshots.
- Blood declarations and calls use the changed source and blood map --sig. Existing communities retain their IDs.
- Proposed specifications describe future work. The baseline recovered tailrtc_drain_tx_slab from platform-specific branches of tailrtc/src/tailrtc_media.c. The [baseline list of repeated edges](repeated-edges.json) records multiple locations in the original extraction.

## Graph Freshness
- Built from commit: `e7ed1015`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Sesi dan uji konektivitas
- SCTP dan DataChannel
- Pemaketan video RTP
- Estimasi bandwidth TWCC
- Transport dan antrean media
- Proteksi SRTP dan SRTCP
- Kriptografi Windows CNG
- Kriptografi Apple
- DTLS dengan OpenSSL
- Indeks cakupan bloodrtc
- Operasi kurva P256
- DTLS dengan Mbed TLS
- Pemeriksaan ICE dan STUN
- Spesifikasi transport lintas platform
- Statistik sesi TailRTC
- Prototipe Blood dan pengujian
- Spesifikasi media dan kinerja
- Negosiasi dan interoperabilitas browser
- Cakupan jaringan dan identitas
- Penguraian tawaran SDP
- Peta modul TailRTC
- Build dan lisensi
- Abstraksi sistem operasi
- Format frame video
- Pembentukan jawaban SDP
- Konfigurasi sesi
- Bukti pengujian lokal
- Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)
- Bukti yang masih dibutuhkan untuk 0005 sampai 0026
- Transport native
- Siklus hidup sesi Blood
- Pengujian sesi Blood
- Pengujian peramban IPv4
- Pemeriksaan ICE Blood
- Pengecualian Git
- SCTP native
- Pengiriman video Blood
- Negosiasi SDP Blood
- Konfigurasi pengujian
- Persiapan dependensi RTC
- Jawaban SDP untuk beberapa bagian media
- Pemilihan peer dan persetujuan ICE

## God Nodes (most connected - your core abstractions)
1. `Rtc` - 106 edges
2. `Indeks spesifikasi · 3 Accepted, 22 Proposed` - 93 edges
3. `answer()` - 63 edges
4. `create()` - 60 edges
5. `Config` - 51 edges
6. `release()` - 50 edges
7. `ipv4()` - 47 edges
8. `Session` - 46 edges
9. `Delapan target yang didaftarkan CMake` - 43 edges
10. `Indeks scope · 1 existing, 3 done, 22 in-progress` - 42 edges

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
- 1-file cycle: `scripts/browser-ipv4.mjs -> scripts/browser-ipv4.mjs`

## Hyperedges (group relationships)
- **Pemeriksaan balik, pembaruan berkala dan penghentian jalur aktif** — docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_pemeriksaan_balik, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_jadwal_pemeriksaan, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_consent_until, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_persetujuan_ice_per_generasi_jalur [EXTRACTED 1.00]
- **Penerimaan 0004 melalui verifikasi, ulasan independen dan pengujian** — docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_development_report_verifikasi_revisi_3807aa5, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_review_report_persetujuan_integrasi, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_test_report_pengujian_3e16a11, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_final_report_hasil_uji_pada_kode_akhir [EXTRACTED 1.00]
- **Penerimaan sesi IPv4 berdasarkan verifikasi, ulasan dan pengujian** — docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_specs_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_development_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_review_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_test_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_final_report_doc [EXTRACTED 1.00]
- **Sesi IPv4 dengan video dan input** — docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_scope_0003_jawaban_sdp_untuk_beberapa_bagian_media_doc, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_doc, docs_scope_0005_identitas_peer_dan_proteksi_transport_doc, docs_scope_0007_pengiriman_h264_doc, docs_scope_0015_pembukaan_dan_pemilihan_kanal_doc, docs_scope_0006_penutupan_dan_kegagalan_sesi_doc [INFERRED 0.85]
- **Kesiapan sesi IPv4 dan kanal input** — docs_specs_0002_video_dan_input_dalam_satu_sesi_ipv4_satu_pemilik_i_o_dan_status_jalur_terpisah, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_persetujuan_ice_per_generasi_jalur, docs_specs_0005_identitas_peer_dan_proteksi_transport_aktivasi_dtls_dan_srtp_setelah_verifikasi, docs_specs_0015_pembukaan_dan_pemilihan_kanal_pemilihan_aliran_balasan_dcep [INFERRED 0.85]
- **Transport satu sesi** — docs_plan_02_sesi_dan_transport_dari_sesi_kosong_ke_jawaban_sdp, docs_plan_02_sesi_dan_transport_pemilihan_peer, docs_plan_02_sesi_dan_transport_kapan_transport_siap, docs_plan_02_sesi_dan_transport_satu_putaran_utas_i_o, docs_plan_02_sesi_dan_transport_perubahan_pada_sesi_berjalan [EXTRACTED 1.00]
- **Putaran umpan balik video** — docs_plan_03_media_dan_umpan_balik_dari_frame_ke_soket, docs_plan_03_media_dan_umpan_balik_kapasitas_dan_tekanan_antrean, docs_plan_03_media_dan_umpan_balik_umpan_balik_dari_penerima, docs_plan_03_media_dan_umpan_balik_dari_twcc_ke_target_bitrate, docs_plan_03_media_dan_umpan_balik_membaca_penghitung [EXTRACTED 1.00]
- **Pertukaran DataChannel** — docs_plan_04_datachannel_empat_peristiwa_sebelum_bertukar_pesan, docs_plan_04_datachannel_mengapa_label_kanal_berpengaruh, docs_plan_04_datachannel_satu_pesan_keluar, docs_plan_04_datachannel_saat_pengiriman_tertahan, docs_plan_04_datachannel_satu_pesan_masuk_ketika_urutan_berubah [EXTRACTED 1.00]
- **Pemulihan aliran saat jaringan sibuk** — docs_scope_0011_antrean_dan_pengaturan_laju_video_doc, docs_scope_0013_pengiriman_opus_doc, docs_scope_0017_pemulihan_dan_urutan_pesan_doc, docs_scope_0022_pengiriman_serentak_saat_jaringan_sibuk_doc [INFERRED 0.85]
- **Bukti interoperabilitas dan kinerja** — docs_scope_0024_pengirim_pada_tiga_sistem_operasi_doc, docs_scope_0025_interoperabilitas_browser_desktop_doc, docs_scope_0026_pengukuran_kinerja_sesi_doc [INFERRED 0.85]
- **Pemulihan media dan pesan pada soket sibuk** — docs_specs_0022_pengiriman_serentak_saat_jaringan_sibuk_batas_kerja_tiap_putaran_i_o, docs_specs_0011_antrean_dan_pengaturan_laju_video_reservasi_frame_utuh_dan_pacer_video, docs_specs_0013_pengiriman_opus_antrean_prioritas_opus, docs_specs_0017_pemulihan_dan_urutan_pesan_urutan_per_aliran_dan_pemulihan_sctp [INFERRED 0.85]
- **Pengukuran pengirim dan penerima browser** — docs_specs_0023_statistik_sesi_untuk_aplikasi_salinan_sessionstats_dan_penghitung_lokal, docs_specs_0025_interoperabilitas_browser_desktop_matriks_sembilan_pasangan_browser_dan_pengirim, docs_specs_0026_pengukuran_kinerja_sesi_perbandingan_pengukuran_sesi_berpasangan [INFERRED 0.85]

## Communities (48 total, 2 thin omitted)

### Community 0 - "Sesi dan uji konektivitas"
Cohesion: 0.05
Nodes (114): Dari sesi kosong ke jawaban SDP, Perubahan pada sesi berjalan, Membaca penghitung, Skenario lintas modul, Satu sesi TailRTC, Kontrak publik Blood yang diusulkan, errno.h, fcntl.h (+106 more)

### Community 1 - "SCTP dan DataChannel"
Cohesion: 0.07
Nodes (97): Siapa yang menyimpan dan mengubah data, 4. Jalur DataChannel, Mengapa label kanal berpengaruh, Saat pengiriman tertahan, Satu pesan keluar, Satu pesan masuk ketika urutan berubah, Delapan target yang didaftarkan CMake, Scope 0017. Pemulihan dan urutan pesan (+89 more)

### Community 2 - "Pemaketan video RTP"
Cohesion: 0.09
Nodes (65): Dari frame ke soket, Dari pilihan SDP ke jumlah paket, string.h, slab_cb_state_t, tailrtc_nal_cursor_t, tailrtc_rtp_acquire_buf_t, tailrtc_rtp_commit_buf_t, tailrtc_slab_slot_t (+57 more)

### Community 3 - "Estimasi bandwidth TWCC"
Cohesion: 0.10
Nodes (62): Dari TWCC ke target bitrate, Prioritas kedua, antrean dan umpan balik, math.h, tailrtc_bwe_ack_sample_t, aimd_update(), bwe_handle_silence_restart(), tailrtc_bwe_t, fb_bitmap_clear() (+54 more)

### Community 4 - "Transport dan antrean media"
Cohesion: 0.10
Nodes (64): Hubungan saat sesi berjalan, Kapan transport siap, Pemilihan peer, Satu putaran utas I/O, Jam media dan jeda pemutaran, Umpan balik dari penerima, Empat peristiwa sebelum bertukar pesan, Status dan kegagalan sesi (+56 more)

### Community 5 - "Proteksi SRTP dan SRTCP"
Cohesion: 0.07
Nodes (60): limits.h, mbedtls/aes.h, mbedtls/ecdh.h, mbedtls/ecp.h, mbedtls/md.h, mbedtls/platform_util.h, openssl/core_names.h, openssl/crypto.h (+52 more)

### Community 6 - "Kriptografi Windows CNG"
Cohesion: 0.07
Nodes (59): BCRYPT_ALG_HANDLE, BCRYPT_KEY_HANDLE, bcrypt.h, mbedtls/gcm.h, mbedtls_cipher_id_t, mbedtls_gcm_context, mbedtls_aes_context, mbedtls_ecp_group (+51 more)

### Community 7 - "Kriptografi Apple"
Cohesion: 0.07
Nodes (52): CFDictionaryRef, CFTypeRef, CommonCrypto/CommonCryptor.h, CommonCrypto/CommonDigest.h, CoreFoundation/CoreFoundation.h, mbedtls/asn1.h, mbedtls/sha1.h, mbedtls/sha256.h (+44 more)

### Community 8 - "DTLS dengan OpenSSL"
Cohesion: 0.07
Nodes (44): BIO, BIO_METHOD, ctype.h, openssl/asn1.h, openssl/bio.h, openssl/bn.h, openssl/ssl.h, openssl/x509.h (+36 more)

### Community 9 - "Indeks cakupan bloodrtc"
Cohesion: 0.09
Nodes (45): LAN IPv4 dan loopback, SDP, BUNDLE · satu transport untuk beberapa MID, Scope 0003 · Jawaban SDP untuk beberapa bagian media · done, Jenis muatan RTP (PT), Penutupan dari callback, Scope 0006. Penutupan dan kegagalan sesi, Annex B (+37 more)

### Community 10 - "Operasi kurva P256"
Cohesion: 0.11
Nodes (42): mbedtls/ecdsa.h, mbedtls_ecdsa_context, mbedtls_ecp_curve_info, mbedtls_ecp_curve_type, mbedtls_ecp_group_id, TailRemote 1ee59df1, mbedtls_ecp_group, mbedtls_ecp_keypair (+34 more)

### Community 11 - "DTLS dengan Mbed TLS"
Cohesion: 0.12
Nodes (33): der_writer_t, mbedtls/pk.h, mbedtls/ssl.h, mbedtls/timing.h, mbedtls/x509_crt.h, mbedtls_ssl_key_export_type, mbedtls_tls_prf_types, tailrtc_dtls_send_cb_t (+25 more)

### Community 12 - "Pemeriksaan ICE dan STUN"
Cohesion: 0.15
Nodes (34): stun_auth_state_t, tailrtc_rtcp_events_t, tailrtc_rtcp_fir_state_t, ct_memeq(), hmac_sha1(), hmac_sha256(), is_zero_tx_id(), stun_check_auth_attr() (+26 more)

### Community 13 - "Spesifikasi transport lintas platform"
Cohesion: 0.11
Nodes (34): 1. Peta modul dan dependensi, 2. Sesi, negosiasi, dan transport, 6. Risiko dan urutan pendalaman, Rencana kajian TailRTC untuk bloodrtc, RFC 8827, Spec 0004. Pemilihan peer dan persetujuan ICE, Persetujuan ICE per generasi jalur, RFC 7675 (+26 more)

### Community 14 - "Statistik sesi TailRTC"
Cohesion: 0.06
Nodes (33): tailrtc_stats_s, audio_bytes_sent, audio_enabled, audio_packets_sent, audio_stereo, available_outgoing_bitrate_bps, bytes_sent, connected (+25 more)

### Community 15 - "Prototipe Blood dan pengujian"
Cohesion: 0.18
Nodes (29): blood check dan blood test, blood map --sig, Panduan pengembangan Blood, Incremental graph updates, Posisi prototipe Blood, Batas jeda 12 bit, 0001 · Acuan pemeriksaan demo, Header RTP 12, 20 atau 24 byte (+21 more)

### Community 16 - "Spesifikasi media dan kinerja"
Cohesion: 0.15
Nodes (28): 3. Media, pengiriman ulang, dan estimasi bandwidth, Spec 0007. Pengiriman H.264, RFC 3550, RFC 6184, Validasi seluruh NAL H.264 sebelum reservasi, Spec 0009. Laporan RTCP dan permintaan keyframe, RFC 4585, RFC 5104 (+20 more)

### Community 17 - "Negosiasi dan interoperabilitas browser"
Cohesion: 0.16
Nodes (22): Spesifikasi 0003 · Jawaban SDP untuk beberapa bagian media · Accepted, Dua lintasan SDP dan hasil Negotiated, RFC 3264, RFC 8841, RFC 9143, RFC 9429, Spec 0008. Pengiriman H.265 dan Main10, Pilihan profil Main10 dan pemaketan HEVC (+14 more)

### Community 18 - "Cakupan jaringan dan identitas"
Cohesion: 0.15
Nodes (16): Scope 0004. Pemilihan peer dan persetujuan ICE, Persetujuan ICE, Verifikasi jalur STUN, Scope 0005. Identitas peer dan proteksi transport, Peran dan identitas DTLS, Proteksi laporan SRTCP, Proteksi media SRTP, Pembukaan kanal DCEP (+8 more)

### Community 19 - "Penguraian tawaran SDP"
Cohesion: 0.23
Nodes (19): sdp_pt_entry_t, tailrtc_sdp_dir_t, tailrtc_sdp_offer_t, copy_str(), mid_in_bundle(), parse_bounded_int(), parse_bundle_group(), parse_candidate_line() (+11 more)

### Community 20 - "Peta modul TailRTC"
Cohesion: 0.23
Nodes (13): Batas mesin C, Panduan membaca kode, Kapasitas dan tekanan antrean, Cara menilai hasil berikutnya, Koreksi terhadap pembacaan README asal, Prioritas ketiga, bukti dari luar mesin, stdbool.h, stddef.h (+5 more)

### Community 21 - "Build dan lisensi"
Cohesion: 0.17
Nodes (12): Dependensi build acuan, Prioritas pertama, keabsahan acuan dan umur sesi, Build CMake TailRTC, Mbed TLS, OpenSSL 3.0, Pustaka statis TailRTC, TAILRTC_DTLS_SERVER_ONLY, build_mbedtls_min.sh script (+4 more)

### Community 22 - "Abstraksi sistem operasi"
Cohesion: 0.14
Nodes (13): BOOL, arpa/inet.h, BaseTsd.h, netinet/in.h, pthread.h, sys/socket.h, unistd.h, windows.h (+5 more)

### Community 23 - "Format frame video"
Cohesion: 0.14
Nodes (14): tailrtc_video_frame_s, codec, data, is_avcc, is_keyframe, len, pps, pps_len (+6 more)

### Community 24 - "Pembentukan jawaban SDP"
Cohesion: 0.44
Nodes (9): stdarg.h, tailrtc_sdp_answer_params_t, append_candidates_once(), append_fmt(), append_msection_transport(), copy_str(), format_opus_fmtp(), sanitize_h265_fmtp() (+1 more)

### Community 25 - "Konfigurasi sesi"
Cohesion: 0.33
Nodes (6): tailrtc_config_s, max_bitrate_bps, min_bitrate_bps, mtu, tailscale_only, user_data

### Community 33 - "Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)"
Cohesion: 0.26
Nodes (24): BUG-001 · Pembacaan parsial SCTP pada kanal input (selesai), Perakitan pesan SCTP sampai akhir pesan, BUG-002 · Cakupan penghentian izin ICE aktif (selesai), Penghentian izin ICE aktif, 0002 · Implementasi dan verifikasi sesi IPv4, Scope 0002. Video dan input dalam satu sesi IPv4 (done), Batas uji LAN satu komputer, 0002 · Hasil akhir sesi IPv4 pertama (+16 more)

### Community 36 - "Transport native"
Cohesion: 0.07
Nodes (49): openssl/err.h, srtp2/srtp.h, zlib.h, brtc_bind(), brtc_control(), brtc_crc32(), brtc_drain(), brtc_equal() (+41 more)

### Community 37 - "Siklus hidup sesi Blood"
Cohesion: 0.18
Nodes (29): Satu pemilik I/O dan status jalur terpisah, Siklus sesi IPv4 dan pemanggilan poll, Answer, assemble(), close(), CloseResult, Event, finish() (+21 more)

### Community 38 - "Pengujian sesi Blood"
Cohesion: 0.17
Nodes (62): Check, Ice, close_peers(), loopback_peer(), peer_check(), peer_error(), peer_success(), receive_binding() (+54 more)

### Community 39 - "Pengujian peramban IPv4"
Cohesion: 0.12
Nodes (22): a, b, check(), checkFirstPacket(), { chromium }, exe, ref_node_child_process, ref_node_crypto (+14 more)

### Community 40 - "Pemeriksaan ICE Blood"
Cohesion: 0.20
Nodes (29): authenticated(), Binding, binding_packet(), CheckPurpose, consent_interval(), check(), ice_wait(), next_candidates() (+21 more)

### Community 41 - "Pengecualian Git"
Cohesion: 0.11
Nodes (17): .blood/, /bloodrtc, /graphify-out/*, !/graphify-out/graph.json, !/graphify-out/graph.html, !/graphify-out/GRAPH_REPORT.md, !/graphify-out/repeated-edges.json, !/graphify-out/.graphify_labels.json (+9 more)

### Community 42 - "SCTP native"
Cohesion: 0.25
Nodes (12): usrsctp.h, Association, brtc_sctp_free(), brtc_sctp_input(), brtc_sctp_new(), brtc_sctp_packet(), brtc_sctp_read(), brtc_sctp_send() (+4 more)

### Community 43 - "Pengiriman video Blood"
Cohesion: 0.27
Nodes (14): early(), Input, line(), probe_deferred(), run(), annex_start(), emit_rtp(), FrameFormat (+6 more)

### Community 44 - "Negosiasi SDP Blood"
Cohesion: 0.18
Nodes (36): active(), add_candidates(), answer(), render_answer(), rtp_lines(), source_lines(), video_lines(), attribute() (+28 more)

### Community 45 - "Konfigurasi pengujian"
Cohesion: 0.25
Nodes (7): additionalTools = [], e2eTool = "playwright", filePattern = "*_tests.blood", gate = null, packageManager = "blood", testDir = ".", tool = "blood test"

### Community 46 - "Persiapan dependensi RTC"
Cohesion: 0.40
Nodes (5): Pengikat FFI untuk OpenSSL, libSRTP dan usrsctp, OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0, Uji browser IPv4 dengan Playwright, Chromium dan FFmpeg, fetch(), prepare-rtc.sh script

### Community 47 - "Jawaban SDP untuk beberapa bagian media"
Cohesion: 0.38
Nodes (18): BUG-001 · Benturan PT Opus dengan video atau RTX · selesai, RFC 9143 · Pemetaan RTP dalam BUNDLE, BUG-002 · ID ekstensi BUNDLE ambigu · selesai, BUG-003 · Cakupan batas kandidat remote · selesai, BUG-004 · Kesetaraan PT desimal · selesai, Verifikasi pengembangan SDP 0003, Batas uji · Chromium dan H.264 pada satu Mac, Laporan akhir SDP 0003 · done (+10 more)

### Community 48 - "Pemilihan peer dan persetujuan ICE"
Cohesion: 0.18
Nodes (36): BUG-001 · Pemberitahuan kedaluwarsa dari fungsi kirim, Penyimpanan satu peristiwa ConsentExpired, Atribut STUN cacat dengan integritas dan fingerprint sah, BUG-002 · Cakupan atribut STUN dengan integritas yang sah, BUG-003 · Jeda pemeriksaan pertama setelah balasan lambat, Jadwal dari kiriman terakhir, RTT dari transaksi yang dijawab, BUG-004 · Waktu publikasi status DTLS, Publikasi dtls_connected sesudah persetujuan (+28 more)

## Knowledge Gaps
- **143 isolated node(s):** `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent`, `audio_stereo`, `available_outgoing_bitrate_bps` (+138 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **2 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `string.h` connect `Pemaketan video RTP` to `Sesi dan uji konektivitas`, `SCTP dan DataChannel`, `Estimasi bandwidth TWCC`, `Transport native`, `Proteksi SRTP dan SRTCP`, `Kriptografi Windows CNG`, `Kriptografi Apple`, `DTLS dengan OpenSSL`, `Transport dan antrean media`, `SCTP native`, `Operasi kurva P256`, `DTLS dengan Mbed TLS`, `Pemeriksaan ICE dan STUN`, `Penguraian tawaran SDP`, `Pembentukan jawaban SDP`?**
  _High betweenness centrality (0.191) - this node is a cross-community bridge._
- **Why does `Indeks spesifikasi · 3 Accepted, 22 Proposed` connect `Indeks cakupan bloodrtc` to `Sesi dan uji konektivitas`, `Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)`, `SCTP dan DataChannel`, `Bukti yang masih dibutuhkan untuk 0005 sampai 0026`, `Transport dan antrean media`, `Siklus hidup sesi Blood`, `Operasi kurva P256`, `Negosiasi SDP Blood`, `Spesifikasi transport lintas platform`, `Jawaban SDP untuk beberapa bagian media`, `Pemilihan peer dan persetujuan ICE`, `Prototipe Blood dan pengujian`, `Cakupan jaringan dan identitas`, `Negosiasi dan interoperabilitas browser`, `Spesifikasi media dan kinerja`, `Peta modul TailRTC`, `Bukti pengujian lokal`?**
  _High betweenness centrality (0.127) - this node is a cross-community bridge._
- **Why does `Panduan bloodrtc` connect `Prototipe Blood dan pengujian` to `Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)`, `Pemaketan video RTP`, `Siklus hidup sesi Blood`, `Pengujian sesi Blood`, `Indeks cakupan bloodrtc`, `Operasi kurva P256`, `Pengiriman video Blood`, `Negosiasi SDP Blood`, `Spesifikasi transport lintas platform`, `Persiapan dependensi RTC`, `Jawaban SDP untuk beberapa bagian media`, `Pemilihan peer dan persetujuan ICE`, `Cakupan jaringan dan identitas`, `Peta modul TailRTC`, `Build dan lisensi`?**
  _High betweenness centrality (0.080) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `Rtc` (e.g. with `Pengikat FFI untuk OpenSSL, libSRTP dan usrsctp` and `0002/AC-2 · Verifikasi alamat dan identitas peer`) actually correct?**
  _`Rtc` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Are the 2 inferred relationships involving `answer()` (e.g. with `0002/AC-1 · Satu port UDP untuk SDP, H.264 dan SCTP opsional` and `0003 AC-4 · Kegagalan tanpa jawaban parsial dan percobaan ulang`) actually correct?**
  _`answer()` has 2 INFERRED edges - model-reasoned connections that need verification._
- **What connects `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent` to the rest of the system?**
  _143 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Sesi dan uji konektivitas` be split into smaller, more focused modules?**
  _Cohesion score 0.05184108527131783 - nodes in this community are weakly interconnected._
