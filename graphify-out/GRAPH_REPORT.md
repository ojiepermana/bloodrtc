# Graph Report - rtc  (2026-12-30)

## Corpus Check
- 488 files · ~359,177 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 4299 nodes · 15834 edges · 49 communities (47 shown, 2 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 1351 edges (avg confidence: 0.87)
- Token cost: semantic extraction was unmetered.
- Incremental update at Git HEAD 3474e15193 includes 29 changed or added files and 3 deletions. Unrelated files retain their earlier snapshots.
- Blood declarations and calls use the changed source and blood map --sig. Existing communities retain their IDs.
- Proposed specifications describe future work. The baseline recovered tailrtc_drain_tx_slab from platform-specific branches of tailrtc/src/tailrtc_media.c. The [baseline list of repeated edges](repeated-edges.json) records multiple locations in the original extraction.

## Graph Freshness
- Built from commit: `3474e151`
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
- Bukti yang masih dibutuhkan untuk 0024 dan 0025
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
- Identitas dan proteksi transport

## God Nodes (most connected - your core abstractions)
1. `Rtc` - 408 edges
2. `release()` - 233 edges
3. `create()` - 230 edges
4. `bloodrtc` - 192 edges
5. `Session` - 185 edges
6. `Spesifikasi bloodrtc` - 177 edges
7. `Config` - 176 edges
8. `ipv4()` - 146 edges
9. `RtcError` - 144 edges
10. `stats()` - 130 edges

## Surprising Connections (you probably didn't know these)
- `rtp_sender_header_len()` --semantically_similar_to--> `tailrtc_rtp_sender_header_len()`  [INFERRED] [semantically similar]
  packages/rtc/rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `pack_playout_delay()` --semantically_similar_to--> `tailrtc_rtp_sender_set_playout_delay_bounds()`  [INFERRED] [semantically similar]
  packages/rtc/rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `update_playout_delay()` --semantically_similar_to--> `tailrtc_rtp_sender_update_playout_delay()`  [INFERRED] [semantically similar]
  packages/rtc/rtp_rtcp.blood → tailrtc/src/rtp_rtcp.c
- `0006. Penutupan dan kegagalan sesi · done` --conceptually_related_to--> `tailrtc_destroy()`  [INFERRED]
  docs/scope/0006-penutupan-dan-kegagalan-sesi.md → tailrtc/src/tailrtc.c
- `0023. Statistik sesi untuk aplikasi · done` --conceptually_related_to--> `tailrtc_get_stats()`  [INFERRED]
  docs/scope/0023-statistik-sesi-untuk-aplikasi.md → tailrtc/src/tailrtc.c

## Import Cycles
- 1-file cycle: `scripts/platform-evidence.test.mjs -> scripts/platform-evidence.test.mjs`
- 1-file cycle: `scripts/browser-ipv4.mjs -> scripts/browser-ipv4.mjs`
- 1-file cycle: `scripts/main10.py -> scripts/main10.py`

## Hyperedges (group relationships)
- **Penerimaan sesi IPv4 berdasarkan verifikasi, ulasan dan pengujian** — docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_specs_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_development_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_review_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_test_report_doc, docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_final_report_doc [EXTRACTED 1.00]
- **Penerimaan 0004 melalui verifikasi, ulasan independen dan pengujian** — docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_development_report_verifikasi_revisi_3807aa5, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_review_report_persetujuan_integrasi, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_test_report_pengujian_3e16a11, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_final_report_hasil_uji_pada_kode_akhir [EXTRACTED 1.00]
- **Pemeriksaan balik, pembaruan berkala dan penghentian jalur aktif** — docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_pemeriksaan_balik, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_jadwal_pemeriksaan, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_consent_until, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_persetujuan_ice_per_generasi_jalur [EXTRACTED 1.00]
- **Sesi IPv4 dengan video dan input** — docs_scope_0002_video_dan_input_dalam_satu_sesi_ipv4_doc, docs_scope_0003_jawaban_sdp_untuk_beberapa_bagian_media_doc, docs_scope_0004_pemilihan_peer_dan_persetujuan_ice_doc, docs_scope_0005_identitas_peer_dan_proteksi_transport_doc, docs_scope_0007_pengiriman_h264_doc, docs_scope_0015_pembukaan_dan_pemilihan_kanal_doc, docs_scope_0006_penutupan_dan_kegagalan_sesi_doc [INFERRED 0.85]
- **Kesiapan sesi IPv4 dan kanal input** — docs_specs_0002_video_dan_input_dalam_satu_sesi_ipv4_satu_pemilik_i_o_dan_status_jalur_terpisah, docs_specs_0004_pemilihan_peer_dan_persetujuan_ice_persetujuan_ice_per_generasi_jalur, docs_specs_0005_identitas_peer_dan_proteksi_transport_aktivasi_dtls_dan_srtp_setelah_verifikasi, docs_specs_0015_pembukaan_dan_pemilihan_kanal_pemilihan_aliran_balasan_dcep [INFERRED 0.85]
- **Transport satu sesi** — docs_plan_02_sesi_dan_transport_dari_sesi_kosong_ke_jawaban_sdp, docs_plan_02_sesi_dan_transport_pemilihan_peer, docs_plan_02_sesi_dan_transport_kapan_transport_siap, docs_plan_02_sesi_dan_transport_satu_putaran_utas_i_o, docs_plan_02_sesi_dan_transport_perubahan_pada_sesi_berjalan [EXTRACTED 1.00]
- **Putaran umpan balik video** — docs_plan_03_media_dan_umpan_balik_dari_frame_ke_soket, docs_plan_03_media_dan_umpan_balik_kapasitas_dan_tekanan_antrean, docs_plan_03_media_dan_umpan_balik_umpan_balik_dari_penerima, docs_plan_03_media_dan_umpan_balik_dari_twcc_ke_target_bitrate, docs_plan_03_media_dan_umpan_balik_membaca_penghitung [EXTRACTED 1.00]
- **Pertukaran DataChannel** — docs_plan_04_datachannel_empat_peristiwa_sebelum_bertukar_pesan, docs_plan_04_datachannel_mengapa_label_kanal_berpengaruh, docs_plan_04_datachannel_satu_pesan_keluar, docs_plan_04_datachannel_saat_pengiriman_tertahan, docs_plan_04_datachannel_satu_pesan_masuk_ketika_urutan_berubah [EXTRACTED 1.00]
- **Tiga paket dengan satu arah dependensi** — docs_plan_07_receiver_native_macos_packages_rtc, docs_plan_07_receiver_native_macos_apps_desktop_host, docs_plan_07_receiver_native_macos_apps_desktop_viewer [EXTRACTED 1.00]
- **Regresi BUG-001 dari perbaikan hingga verifikasi** — docs_scope_0017_pemulihan_dan_urutan_pesan_bugs_bug_001_ssn_sebelum_rakitan, docs_scope_0017_pemulihan_dan_urutan_pesan_development_report_regresi_abandon, docs_scope_0017_pemulihan_dan_urutan_pesan_review_report_regresi_abandon, docs_scope_0017_pemulihan_dan_urutan_pesan_test_report_abandon [EXTRACTED 1.00]
- **Tiga profil relay dengan beban dan fase yang sama** — docs_scope_0026_pengukuran_kinerja_sesi_development_report_h_264_idr_720p_25_fps_opus_dan_ping_biner, docs_scope_0026_pengukuran_kinerja_sesi_development_report_pemanasan_satu_detik_dan_tiga_fase_dua_detik, docs_scope_0026_pengukuran_kinerja_sesi_development_report_relay_kehilangan_3_persen_seed_26_dan_40_ms_per_arah, docs_scope_0026_pengukuran_kinerja_sesi_development_report_relay_kapasitas_20_4_dan_15_mbit_per_detik, docs_scope_0026_pengukuran_kinerja_sesi_development_report_pasangan_uuid_dan_ringkasan_metrik_lokal, docs_scope_0026_pengukuran_kinerja_sesi_development_report_relay_dasar [EXTRACTED 1.00]
- **Prasyarat Connected pada jalur ICE yang sama** — docs_specs_0005_identitas_peer_dan_proteksi_transport_batas_aktivasi, docs_specs_0005_identitas_peer_dan_proteksi_transport_fingerprint_sha_256, docs_specs_0005_identitas_peer_dan_proteksi_transport_srtp_aes128_cm_sha1_80, readme_persetujuan_ice [EXTRACTED 1.00]
- **Jendela Host, video H.264, render Metal dan konfirmasi input** — docs_specs_0033_sesi_desktop_macos_tanpa_python_desktop, apps_desktop_host_readme_screencapturekit, apps_desktop_host_readme_videotoolbox, apps_desktop_viewer_readme_metal, apps_desktop_viewer_readme_input_v1 [EXTRACTED 1.00]
- **Konsumsi revisi RTC bersama pada macOS arm64** — apps_desktop_host_readme_host_mandiri_pada_macos_arm64, apps_desktop_viewer_readme_viewer_mandiri_pada_macos_arm64, packages_rtc_readme_revisi_git_mandiri_pada_macos_arm64, docs_specs_0039_uji_pemisahan_rtc_host_dan_viewer_sha_rtc_bersama_per_tata_letak_git [EXTRACTED 1.00]
- **Pemulihan fragmen H.264 melalui NACK dan RTX** — rtc36_docs_specs_0036_pemulihan_paket_nack_dan_rtx_fid, rtc36_docs_specs_0036_pemulihan_paket_nack_dan_rtx_nack, rtc36_docs_specs_0036_pemulihan_paket_nack_dan_rtx_queue [EXTRACTED 1.00]
- **Waktu pilihan dan perubahan jendela pada satu Mac** — tests_e2e_measure_readme_clock_monotonic, tests_e2e_measure_readme_input_rtt_ns, tests_e2e_measure_readme_input_to_window_ns, apps_desktop_viewer_readme_screencapturekit_viewer [EXTRACTED 1.00]
- **Pemulihan H.264 dalam satu sesi macOS** — docs_specs_0035_laporan_rtcp_dan_pemulihan_gambar_sdp_h264_pt_96_nack_pli, docs_specs_0035_laporan_rtcp_dan_pemulihan_gambar_pli_setelah_kehilangan_gambar_definitif, docs_scope_0035_laporan_rtcp_dan_pemulihan_gambar_review_report_r1_requestkeyframe_khusus_pengirim, docs_scope_0035_laporan_rtcp_dan_pemulihan_gambar_test_report_metal_pilihan_42_sesudah_satu_pli_dan_idr_96000 [INFERRED 0.95]

## Communities (49 total, 2 thin omitted)

### Community 0 - "Sesi dan uji konektivitas"
Cohesion: 0.05
Nodes (114): tailrtc_demux_packet(), tailrtc_sctp_create(), tailrtc_sctp_destroy(), tailrtc_sdp_audio_send_enabled(), tailrtc_srtp_create(), tailrtc_srtp_destroy(), tailrtc_srtp_global_init(), disable_udp_connreset() (+106 more)

### Community 1 - "SCTP dan DataChannel"
Cohesion: 0.07
Nodes (97): crc32c_update(), sctp_advance_in_ssn(), sctp_alloc_tx_chunk(), sctp_deliver_ordered_chunk(), sctp_dispatch_message(), sctp_drain_rx_ooo(), sctp_drain_user_queue(), sctp_enqueue_chunks() (+89 more)

### Community 2 - "Pemaketan video RTP"
Cohesion: 0.09
Nodes (65): emit_fu_fragments(), emit_hevc_ap(), emit_single_nal(), emit_stap_a(), packetize_nal_stream(), rtp_ext_len(), tailrtc_h264_packetize_frame(), tailrtc_h265_packetize_frame() (+57 more)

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
Nodes (44): allow_self_signed(), dtls_bio_create(), dtls_bio_ctrl(), dtls_bio_destroy(), dtls_bio_read(), dtls_bio_write(), dtls_generate_self_signed_cert(), dtls_step_handshake() (+36 more)

### Community 9 - "Indeks cakupan bloodrtc"
Cohesion: 0.01
Nodes (510): apps/desktop/host, apps/desktop/viewer, Batas versi pertama macOS, Kemandirian jalur native, packages/rtc, Penerima native dalam Blood, Revisi Git terkunci untuk pemisahan paket, Satu pustaka RTC (+502 more)

### Community 10 - "Operasi kurva P256"
Cohesion: 0.11
Nodes (42): mbedtls_ecdh_gen_public(), mbedtls_ecdsa_genkey(), mbedtls_ecp_copy(), mbedtls_ecp_curve_info_from_grp_id(), mbedtls_ecp_curve_info_from_name(), mbedtls_ecp_curve_info_from_tls_id(), mbedtls_ecp_curve_list(), mbedtls_ecp_gen_key() (+34 more)

### Community 11 - "DTLS dengan Mbed TLS"
Cohesion: 0.12
Nodes (33): der_put_bit_string(), der_put_bytes(), der_put_len(), der_put_tlv(), der_put_u8(), der_wrap(), dtls_export_keys_cb(), dtls_generate_self_signed_cert() (+25 more)

### Community 12 - "Pemeriksaan ICE dan STUN"
Cohesion: 0.15
Nodes (34): ct_memeq(), hmac_sha1(), hmac_sha256(), is_zero_tx_id(), stun_check_auth_attr(), tailrtc_crc32(), tailrtc_sockaddr_eq(), tailrtc_stun_build_binding_request() (+26 more)

### Community 13 - "Spesifikasi transport lintas platform"
Cohesion: 0.01
Nodes (162): RFC 7675, RFC 8445, RFC 8489, AC-1 Versi dan platform pasangan nyata, AC-2 Gambar H.264, Opus, input dan balasan, AC-3 Dekode HEVC Main dan Main10 serta cadangan, AC-4 Renegosiasi audio dan penutupan kedua sisi, AC-5 Bukti per sesi tanpa SDP mentah dan data pribadi (+154 more)

### Community 14 - "Statistik sesi TailRTC"
Cohesion: 0.06
Nodes (33): tailrtc_stats_s, audio_bytes_sent, audio_enabled, audio_packets_sent, audio_stereo, available_outgoing_bitrate_bps, bytes_sent, connected (+25 more)

### Community 15 - "Prototipe Blood dan pengujian"
Cohesion: 0.18
Nodes (29): tailrtc_rtp_sender_set_playout_delay(), main(), pack_playout_delay(), rtp_sender_header_len(), Test playout bounds use 12 bits each, Test RTP extension IDs and word padding, Test RTT thresholds preserve previous delay in the transition range, update_playout_delay() (+21 more)

### Community 16 - "Spesifikasi media dan kinerja"
Cohesion: 0.01
Nodes (375): BUG-001 kehilangan awal sebelum perputaran SRTP, Chromium menerima 50 paket audio per skenario BUNDLE, Pengiriman Opus selesai pada tingkat Beta, Uji IPv4 satu komputer tanpa penilaian kualitas suara, Jalur SDP RTP dan RTCP dari 0003 0005 dan 0009, Celah cakupan hasil UDP negatif, Pemeriksaan sementara ENETUNREACH dan EBADF, 64 timestamp berurutan setelah QueueFull (+367 more)

### Community 17 - "Negosiasi dan interoperabilitas browser"
Cohesion: 0.01
Nodes (311): main(), Verifikasi usrsctp, Hasil Beta 0015, Persetujuan ulasan 0015, SACK segera untuk pesan interaktif, Scope 0015 DataChannel, Pemakaian ulang ID setelah reset, Uji independen 43169b4 (+303 more)

### Community 18 - "Cakupan jaringan dan identitas"
Cohesion: 0.02
Nodes (128): Persetujuan ICE, Peran dan identitas DTLS, Proteksi laporan SRTCP, Proteksi media SRTP, Pembukaan kanal DCEP, Asosiasi SCTP, IPv6 dan IPv4 terpetakan, Migrasi peer terverifikasi (+120 more)

### Community 19 - "Penguraian tawaran SDP"
Cohesion: 0.23
Nodes (19): copy_str(), mid_in_bundle(), parse_bounded_int(), parse_bundle_group(), parse_candidate_line(), parse_direction_attr(), parse_fmtp_params(), parse_positive_u8() (+11 more)

### Community 20 - "Peta modul TailRTC"
Cohesion: 0.23
Nodes (13): tailrtc_s, stdbool.h, stddef.h, stdint.h, Benchmark libwebrtc M158, Host WebRTC desktop, TailRTC C11, Batas mesin C (+5 more)

### Community 21 - "Build dan lisensi"
Cohesion: 0.17
Nodes (12): build_mbedtls_min.sh script, Mbed TLS, OpenSSL 3.0, Pustaka statis TailRTC, TAILRTC_DTLS_SERVER_ONLY, GNU AGPL 3.0, TailOpus dan RFC 6716, Virtual Display Driver (+4 more)

### Community 22 - "Abstraksi sistem operasi"
Cohesion: 0.14
Nodes (13): tailrtc_once_trampoline(), BOOL, PINIT_ONCE, PVOID, arpa/inet.h, BaseTsd.h, netinet/in.h, pthread.h (+5 more)

### Community 23 - "Format frame video"
Cohesion: 0.14
Nodes (14): tailrtc_video_frame_s, codec, data, is_avcc, is_keyframe, len, pps, pps_len (+6 more)

### Community 24 - "Pembentukan jawaban SDP"
Cohesion: 0.44
Nodes (9): append_candidates_once(), append_fmt(), append_msection_transport(), copy_str(), format_opus_fmtp(), sanitize_h265_fmtp(), tailrtc_sdp_generate_answer(), tailrtc_sdp_answer_params_t (+1 more)

### Community 25 - "Konfigurasi sesi"
Cohesion: 0.33
Nodes (6): tailrtc_config_s, max_bitrate_bps, min_bitrate_bps, mtu, tailscale_only, user_data

### Community 33 - "Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)"
Cohesion: 0.26
Nodes (24): Batas uji LAN satu komputer, Balasan ping:17 dan pong:17, ConsentRevoked dan ConsentExpired, Dua gambar merah lalu biru di Chromium, 0002/AC-1 · Satu port UDP untuk SDP, H.264 dan SCTP opsional, 0002/AC-2 · Verifikasi alamat dan identitas peer, 0002/AC-3 · Dua gambar H.264 berurutan, 0002/AC-4 · Pesan dan balasan pada kanal input (+16 more)

### Community 36 - "Transport native"
Cohesion: 0.04
Nodes (134): brtc_lock(), brtc_unlock(), as_ipv6(), bind_family(), brtc_bind(), brtc_close_wait(), brtc_control(), brtc_crc32() (+126 more)

### Community 37 - "Siklus hidup sesi Blood"
Cohesion: 0.01
Nodes (464): brtc_sctp_buffered(), brtc_unprotect(), address_text(), ip_address(), ipv6(), local_addresses(), peer_allowed(), usable() (+456 more)

### Community 38 - "Pengujian sesi Blood"
Cohesion: 0.03
Nodes (296): create_context(), exchange(), known_answers(), main(), media(), reports(), test_sendto(), windows_cycle() (+288 more)

### Community 39 - "Pengujian peramban IPv4"
Cohesion: 0.01
Nodes (358): TrialLog, decode(), output(), viewer_height(), viewer_pixels(), viewer_ready(), viewer_release(), viewer_submit() (+350 more)

### Community 40 - "Pemeriksaan ICE Blood"
Cohesion: 0.15
Nodes (43): accept_dtls_source(), authenticated(), binding_packet(), binding_response(), clear_nominations(), consent_fresh(), consent_interval(), expire_nominations() (+35 more)

### Community 41 - "Pengecualian Git"
Cohesion: 0.02
Nodes (21): .blood/, /bloodrtc, /graphify-out/*, !/graphify-out/graph.json, !/graphify-out/graph.html, !/graphify-out/GRAPH_REPORT.md, !/graphify-out/repeated-edges.json, !/graphify-out/.graphify_labels.json (+13 more)

### Community 42 - "SCTP native"
Cohesion: 0.08
Nodes (85): advance_timers(), assemble(), brtc_sctp_accepted(), brtc_sctp_exceeds(), brtc_sctp_free(), brtc_sctp_input(), brtc_sctp_interactive(), brtc_sctp_new() (+77 more)

### Community 43 - "Pengiriman video Blood"
Cohesion: 0.04
Nodes (113): annex_start(), compact_video(), emit_nal(), emit_rtp(), hevc_type(), nal_packets(), parameter_packet(), publish_video() (+105 more)

### Community 44 - "Negosiasi SDP Blood"
Cohesion: 0.10
Nodes (61): answer_receiver(), apply_receiver_answer(), close_receiver(), create_receiver(), create_receiver_1080p60(), import_receiver_exchange(), open_receiver_input(), poll_receiver() (+53 more)

### Community 45 - "Konfigurasi pengujian"
Cohesion: 0.25
Nodes (7): additionalTools = [], e2eTool = "playwright", filePattern = "*_tests.blood", gate = null, packageManager = "blood", testDir = ".", tool = "blood test"

### Community 46 - "Persiapan dependensi RTC"
Cohesion: 0.29
Nodes (4): prepare-rtc.sh script, Pengikat FFI untuk OpenSSL, libSRTP dan usrsctp, OpenSSL 3.5.10, libSRTP 2.8.3 dan usrsctp 0.9.5.0, Uji browser IPv4 dengan Playwright, Chromium dan FFmpeg

### Community 47 - "Jawaban SDP untuk beberapa bagian media"
Cohesion: 0.38
Nodes (18): RFC 9143 · Pemetaan RTP dalam BUNDLE, wire/bundle · Grup 1 0 2 dengan satu kandidat pada video, wire/extra · Audio dan video kedua ditolak, wire/inactive · Disabled tanpa RTP, kanal data aktif, 0003 AC-1 · Posisi dan MID tetap saat bagian ditolak, 0003 AC-2 · Urutan BUNDLE dan penerimaan bundle-only berport nol, 0003 AC-3 · Arah, PT, ekstensi dan umpan balik terpilih, 0003 AC-4 · Kegagalan tanpa jawaban parsial dan percobaan ulang (+10 more)

### Community 48 - "Pemilihan peer dan persetujuan ICE"
Cohesion: 0.18
Nodes (36): Verifikasi 3807aa5 · 49 tes Blood per mode dan 22 skenario Chromium lulus, Kode akhir · 49 tes Blood dan 22 skenario Chromium lulus per mode, Persetujuan dokumentasi c89dca0 · 118 tautan lokal valid, Persetujuan integrasi ICE pada b8ea2f0 · lima temuan selesai, Sepuluh skenario UDP tanpa datagram aplikasi sebelum atau sesudah izin, Uji 3e16a11 · 49 tes Blood per mode, termasuk 14 tes ICE dan 6 regresi, wire/candidate403 · Calon ditolak, jalur aktif tetap terhubung, wire/expire · Satu ConsentExpired tepat pada tenggat (+28 more)

### Community 49 - "Identitas dan proteksi transport"
Cohesion: 0.13
Nodes (38): audio_send_result(), flush_audio(), protect_media(), receive_control(), record_send(), report(), send_audio(), send_reports() (+30 more)

## Knowledge Gaps
- **688 isolated node(s):** `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent`, `audio_stereo`, `available_outgoing_bitrate_bps` (+683 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **2 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `bloodrtc` connect `Prototipe Blood dan pengujian` to `Pemaketan video RTP`, `Indeks cakupan bloodrtc`, `Operasi kurva P256`, `Spesifikasi transport lintas platform`, `Spesifikasi media dan kinerja`, `Negosiasi dan interoperabilitas browser`, `Cakupan jaringan dan identitas`, `Peta modul TailRTC`, `Build dan lisensi`, `Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)`, `Transport native`, `Siklus hidup sesi Blood`, `Pengujian sesi Blood`, `Pengujian peramban IPv4`, `SCTP native`, `Pengiriman video Blood`, `Negosiasi SDP Blood`, `Persiapan dependensi RTC`, `Jawaban SDP untuk beberapa bagian media`, `Pemilihan peer dan persetujuan ICE`, `Identitas dan proteksi transport`?**
  _High betweenness centrality (0.199) - this node is a cross-community bridge._
- **Why does `Spesifikasi bloodrtc` connect `Indeks cakupan bloodrtc` to `Sesi dan uji konektivitas`, `Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)`, `SCTP dan DataChannel`, `Transport dan antrean media`, `Siklus hidup sesi Blood`, `Pengujian peramban IPv4`, `Operasi kurva P256`, `Negosiasi SDP Blood`, `Spesifikasi transport lintas platform`, `Prototipe Blood dan pengujian`, `Spesifikasi media dan kinerja`, `Negosiasi dan interoperabilitas browser`, `Jawaban SDP untuk beberapa bagian media`, `Pemilihan peer dan persetujuan ICE`, `Identitas dan proteksi transport`, `Cakupan jaringan dan identitas`, `Peta modul TailRTC`, `Bukti pengujian lokal`?**
  _High betweenness centrality (0.173) - this node is a cross-community bridge._
- **Why does `Rtc` connect `Pemeriksaan ICE Blood` to `Spec 0002. Video dan input dalam satu sesi IPv4 (Accepted)`, `Transport native`, `Siklus hidup sesi Blood`, `Pengujian sesi Blood`, `Pengujian peramban IPv4`, `SCTP native`, `Pengiriman video Blood`, `Negosiasi SDP Blood`, `Persiapan dependensi RTC`, `Identitas dan proteksi transport`?**
  _High betweenness centrality (0.099) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `Rtc` (e.g. with `0002/AC-2 · Verifikasi alamat dan identitas peer` and `Pengikat FFI untuk OpenSSL, libSRTP dan usrsctp`) actually correct?**
  _`Rtc` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Are the 8 inferred relationships involving `bloodrtc` (e.g. with `desktop.blood` and `display.blood`) actually correct?**
  _`bloodrtc` has 8 INFERRED edges - model-reasoned connections that need verification._
- **What connects `audio_bytes_sent`, `audio_enabled`, `audio_packets_sent` to the rest of the system?**
  _688 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Sesi dan uji konektivitas` be split into smaller, more focused modules?**
  _Cohesion score 0.05171996124031008 - nodes in this community are weakly interconnected._
