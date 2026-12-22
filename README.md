# StrOnkLine

**Battle Royale Arena** buatan Strada — game tembak-menembak third-person
dengan Godot 4.4, untuk Android dan desktop.

> Status jujur: versi **0.2.0** ini adalah arena solo melawan bot plus
> multiplayer **LAN** (satu Wi-Fi). Belum ada server online publik,
> matchmaking, atau akun pemain. Jalur menuju online sungguhan ada di
> [docs/PUBLIKASI.md](docs/PUBLIKASI.md).

## Cara bermain

### Solo (5 gelombang bot)
Bersihkan 5 gelombang musuh yang makin kuat, bertahan di dalam **zona aman
yang menyusut**, ambil **loot** (HP / armor / amunisi) dari musuh yang kalah
dan dari arena, lalu jadi juara.

### LAN bersama teman
Satu pemain memilih **HOST LAN**, teman lain memilih **GABUNG** lalu mengisi
alamat IP host. Syaratnya terhubung ke Wi-Fi yang sama. Posisi tiap pemain
terlihat satu sama lain; damage antar pemain belum disinkronkan.

### Kontrol
| Aksi | Sentuh (Android) | Desktop |
| --- | --- | --- |
| Bergerak | Tombol arah kiri-bawah | WASD / tombol panah |
| Kamera | Geser layar sisi kanan | Mouse (klik dulu untuk mengunci) |
| Menembak | Tahan TEMBAK | Tahan klik kiri |
| Membidik | BIDIK (toggle) | — |
| Lari | Tahan LARI | Shift |
| Lompat | LOMPAT | Spasi |
| Reload | RELOAD | R |
| Jeda | Tombol ⏸ | Esc / P |

Headshot memberi damage 2×. Membidik membuat tembakan lurus dan zoom;
menembak dari pinggul menyebar.

## Fitur 0.2.0
- Menu utama, jeda, layar kemenangan/kekalahan, main lagi
- 5 gelombang bot bernama, makin cepat/kuat/akurat; bot menembak dari
  jarak menengah, memukul dari dekat, menghindar rintangan, masuk zona
- Zona aman menyusut + damage di luar zona
- Loot HP/armor/amunisi, minimap, kill feed, penanda headshot,
  kilatan merah saat kena damage
- Arena: 4 rumah, cover, pohon, jalan silang, target latihan
- Kontrol sentuh + keyboard/mouse, tahan untuk menembak otomatis
- Multiplayer LAN (host/gabung via IP, sinkron posisi)
- Ikon aplikasi, preset ekspor Android/Windows/Linux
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
  arsitektur armeabi-v7a + arm64-v8a (termasuk HP 32-bit), izin
  internet/Wi-Fi/getar. APK dari CI ditandatangani keystore **debug**
  untuk pengujian; rilis Play Store butuh keystore rilis sendiri
  (lihat [docs/PUBLIKASI.md](docs/PUBLIKASI.md)).
- **Windows Desktop** — `build/windows/StrOnkLine.exe`
- **Linux** — `build/linux/StrOnkLine.x86_64`

Unduh export template Godot 4.4.1 dulu lewat Editor → Manage Export Templates.

## Struktur proyek
```
scenes/main.tscn          adegan utama (lingkungan + cahaya)
scripts/main.gd           arena, gelombang, zona, loot, HUD, menu
scripts/player.gd         pemain, senjata, HP/armor
scripts/bot_enemy.gd      AI bot (kejar, tembak, pukul, hindar)
scripts/pickup.gd         loot HP/armor/amunisi
scripts/training_target.gd target latihan
scripts/network_manager.gd multiplayer LAN (ENet)
docs/PUBLIKASI.md         checklist rilis & jalur server online
```

## Lisensi
Kode dan aset orisinal Strada. Belum ada berkas lisensi — tambahkan
(mis. MIT) bila ingin membuka untuk kontribusi publik.
