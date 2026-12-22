# StrOnkLine

**FPS Arena** buatan Strada — game tembak-menembak first-person dengan
Godot 4.4, untuk Android dan desktop. Semua aset, nama senjata, dan
deskripsi orisinal Strada.

> Status jujur: versi **0.3.1** ini adalah FPS offline melawan bot
> (Team Death Match & Death Match) plus multiplayer **LAN** (satu Wi-Fi).
> Belum ada server online publik, matchmaking, atau akun pemain.
> Jalur menuju online sungguhan dan Play Store ada di
> [docs/PUBLIKASI.md](docs/PUBLIKASI.md).

## Mode bermain

### 🔵🔴 Team Death Match 5v5
Kamu + 4 bot Tim Biru melawan 5 bot Tim Merah. Tim pertama mencapai
**30 kill** (atau skor tertinggi saat waktu 5 menit habis) menang.
Mati? Hidup lagi di markas tim setelah 3 detik. Teman satu tim tidak
bisa kena tembakanmu.

### 💀 Death Match
Semua melawan semua melawan 7 bot. Pertama mencapai **20 kill** menang.

### 📡 LAN bersama teman
Satu pemain memilih **HOST LAN**, teman lain memilih **GABUNG** lalu
mengisi alamat IP host di Wi-Fi yang sama. Posisi tiap pemain terlihat
satu sama lain; damage antar pemain belum disinkronkan.

## Senjata (orisinal, bisa diganti kapan saja)
| Senjata | Karakter |
| --- | --- |
| **AR-77 Garuda** | Senapan serbu seimbang, otomatis, mag 30 |
| **SMG-9 Kancil** | Sangat cepat, damage kecil, mag 40, lari lebih kencang |
| **SR-88 Elang** | Sniper damage 95, mag 5, bidik = teropong zoom |
| **SG-12 Badak** | Shotgun 8 peluru menyebar, mematikan dari dekat |

**Skin warna** untuk semua senjata: Standar, Emas Sultan, Toska Strada,
Api Merah, Ungu Neon — ganti dari menu atau tombol SKIN / tombol C.

## Kontrol
| Aksi | Sentuh (Android) | Desktop |
| --- | --- | --- |
| Bergerak | Tombol arah kiri-bawah | WASD / tombol panah |
| Kamera | Geser layar sisi kanan | Mouse (klik dulu untuk mengunci) |
| Menembak | Tahan TEMBAK | Tahan klik kiri |
| Membidik | BIDIK (toggle) | Tahan klik kanan |
| Ganti senjata | Tombol SENJATA | 1–4 atau Q |
| Ganti skin | Tombol SKIN | C |
| Lari | Tahan LARI | Shift |
| Lompat | LOMPAT | Spasi |
| Reload | RELOAD | R |
| Jeda | Tombol ⏸ | Esc / P |

Headshot memberi damage 2×. Membidik membuat tembakan lurus dan zoom;
menembak dari pinggul menyebar. Damage berkurang pada jarak jauh
(kecuali sniper).

## Fitur 0.3.1
- **Karakter prajurit teranimasi sungguhan** (prosedural, orisinal):
  bot berkepala helm+visor, rompi, lengan dan kaki berartikulasi,
  senjata di tangan; animasi jalan/lari (ayunan lengan-kaki, tekukan
  lutut), membidik, recoil saat menembak, pukulan jarak dekat,
  tersentak kena tembak, jatuh saat mati, hidup lagi saat respawn.
  Warna seragam biru/merah sesuai tim. Lengan pemain juga terlihat
  memegang senjata di viewmodel (turun saat reload)
- Kamera first-person + viewmodel senjata (goyang saat jalan, hentakan
  saat menembak), overlay teropong sniper
- Team Death Match 5v5 bot tim + Death Match bebas, skor tim, timer,
  kill feed, respawn 3 detik, layar hasil + statistik K/D
- 4 senjata orisinal berstatistik beda + 5 skin warna
- Bot mencari musuh terdekat (pemain/bot lawan), menembak, memukul,
  menghindar rintangan, patroli bila tak ada musuh
- Arena diperkaya: bangunan tengah dua lantai, 4 rumah, kontainer,
  menara sniper, drum, markas tim biru/merah, loot HP/armor/amunisi
- HUD FPS: crosshair, penanda hit/headshot, HP/armor, amunisi besar,
  nama senjata+skin, skor, minimap berwarna tim, kilatan damage
- Ringan untuk HP lemah: GL Compatibility, geometri kotak sederhana,
  tanpa tekstur besar; armeabi-v7a + arm64-v8a
- Multiplayer LAN (host/gabung via IP, sinkron posisi)
- CI GitHub Actions: APK Android otomatis tiap push ke `main`,
  GitHub Release otomatis untuk tag `v*`

## Menjalankan dari sumber
Butuh [Godot 4.4.x](https://godotengine.org/download) (versi standar, bukan .NET).

```bash
git clone https://github.com/strda77/StrOnkLine.git
# buka foldernya di Godot, lalu tekan Play (F5)
```

## Ekspor
Preset sudah disiapkan di `export_presets.cfg`:

- **Android** — `build/StrOnkLine.apk`, paket `com.strada.stronkline`,
  versi 0.3.1 (code 4), arsitektur armeabi-v7a + arm64-v8a (termasuk
  HP 32-bit), izin internet/Wi-Fi/getar. APK dari CI ditandatangani
  keystore **debug** untuk pengujian; rilis Play Store butuh keystore
  rilis sendiri (lihat [docs/PUBLIKASI.md](docs/PUBLIKASI.md)).
- **Windows Desktop** — `build/windows/StrOnkLine.exe`
- **Linux** — `build/linux/StrOnkLine.x86_64`

Unduh export template Godot 4.4.1 dulu lewat Editor → Manage Export Templates.

## Struktur proyek
```
scenes/main.tscn          adegan utama (lingkungan + cahaya)
scripts/main.gd           arena, mode TDM/DM/LAN, skor, HUD, menu
scripts/player.gd         FPS pemain, 4 senjata + skin, HP/armor
scripts/bot_enemy.gd      AI bot tim (cari musuh, tembak, pukul, respawn)
scripts/pickup.gd         loot HP/armor/amunisi
scripts/training_target.gd target latihan
scripts/network_manager.gd multiplayer LAN (ENet)
docs/PUBLIKASI.md         checklist rilis Play Store & jalur server online
```

## Lisensi
Kode dan aset orisinal Strada. Belum ada berkas lisensi — tambahkan
(mis. MIT) bila ingin membuka untuk kontribusi publik.
