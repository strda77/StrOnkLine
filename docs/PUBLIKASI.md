# Persiapan Publikasi StrOnkLine

Dokumen ini jujur soal apa yang sudah siap dan apa yang masih dibutuhkan
supaya StrOnkLine benar-benar bisa diterbitkan dan dimainkan online.

## Sudah siap di repo
- Game FPS offline lengkap: menu, Team Death Match 5v5 dan Death Match
  melawan bot, 4 senjata + skin, loot, minimap, jeda, layar hasil (v0.3.0).
- Multiplayer LAN satu Wi-Fi (host/gabung via IP, sinkron posisi).
- Preset ekspor Android (armeabi-v7a + arm64-v8a), Windows, Linux.
- CI GitHub Actions membangun APK debug tiap push ke `main` dan membuat
  GitHub Release untuk tag `v*` (mis. `v0.3.0`).
- Ikon aplikasi `icon.svg`.

## Untuk rilis Android di Google Play — yang masih dibutuhkan
1. **Akun Google Play Developer** (sekali bayar US$25) + verifikasi identitas.
2. **Keystore rilis milik sendiri** — buat sekali, simpan aman, jangan
   commit ke repo (sudah diabaikan `.gitignore`). APK/AAB rilis
   ditandatangani keystore ini; kehilangan keystore = tidak bisa update.
   Di CI, simpan keystore sebagai GitHub Actions secret (base64) dan
   kata sandinya sebagai secret terpisah.
3. **AAB, bukan APK**, untuk Play Store: ubah preset ekspor ke format
   Android App Bundle (perlu gradle build / Android SDK di Godot),
   naikkan `version/code` tiap unggahan.
4. **Closed testing**: akun developer baru wajib 12 penguji selama
   14 hari sebelum bisa rilis publik.
5. **Materi store**: ikon 512×512, feature graphic 1024×500,
   tangkapan layar HP, deskripsi Indonesia, kebijakan privasi (URL publik),
   formulir Data Safety dan rating konten (game tembak-menembak).
6. Uji di HP sungguhan (termasuk HP 32-bit armeabi-v7a) sebelum unggah:
   performa, kontrol sentuh, dan ukuran unduhan.

## Untuk online sungguhan — yang masih dibutuhkan
Mode LAN saat ini **bukan** online publik. Agar pemain dari mana saja bisa
bertemu, perlu:

1. **Server khusus (dedicated server)**: ekspor Godot sebagai server
   headless (`--headless`, preset dedicated server) yang berjalan 24 jam
   di VPS/cloud. Biaya sewa server berjalan terus, sekecil apa pun.
2. **Matchmaking/lobi**: layanan kecil yang mempertemukan pemain ke
   server/ruang yang kosong, plus daftar ruang.
3. **Sinkronisasi gameplay penuh**: saat ini baru posisi yang disinkronkan.
   Damage, HP, loot, skor, dan eliminasi harus otoritatif di server
   (server yang memutuskan) supaya adil dan anti-cheat dasar.
4. **Akun & penyimpanan**: login, nama pemain, statistik — butuh database
   dan kebijakan privasi yang sesuai.
5. **Keamanan & moderasi**: validasi input di server, batas laju,
   penanganan pemain curang/kasar, dan kepatuhan kebijakan store.

Urutan yang disarankan: rilis solo+LAN dulu untuk dapat pemain dan
masukan, lalu server khusus kecil untuk mode online terbatas, baru
matchmaking dan akun bila pemainnya tumbuh.

## Checklist sebelum tag rilis
- [ ] Mainkan sampai juara dan sampai kalah di HP sungguhan
- [ ] Uji LAN dua perangkat satu Wi-Fi
- [ ] Naikkan `config/version` (project.godot) dan `version/code` +
      `version/name` (export_presets.cfg)
- [ ] Tag `vX.Y.Z` lalu periksa APK di GitHub Release
- [ ] Perbarui README bila ada fitur baru
