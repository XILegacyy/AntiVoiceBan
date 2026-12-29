# Anti VoiceBan

Pelindung voice chat untuk Roblox. Hanya anti voice ban — tidak ada fly atau fitur lain.
Semua kode terbuka supaya bisa dibaca sebelum dijalankan.

## Pakai

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/XILegacyy/AntiVoiceBan/main/dist/main.lua"))()
```

## Kontrol

- **RightCtrl** — tampil / sembunyi panel.
- **Bypass V1 / V2** — pilih metode (ganti versi butuh rejoin).
- **Slide to bypass** — tahan handle cyan, seret ke kanan sampai ujung untuk menjalankan.
- **Mic pill** — setelah bypass aktif, tap untuk mute / unmute.
- Header bisa diseret untuk memindah panel.

Unmute mic lebih dulu sebelum menjalankan bypass.

## Metode

- **V1** — menonaktifkan sebagian koneksi `VoiceChatInternal.StateChanged`, lalu keluar-masuk voice. Butuh `getconnections`.
- **V2** — menyembunyikan tombol mic bawaan dan memasang tombol mic sendiri yang mengatur `PublishPause`. Jalan tanpa `getconnections`.

## Kompatibilitas

Butuh runtime dengan `gethui`/`protect_gui`, `cloneref`, dan (untuk V1) `getconnections`.
Panel mendukung mouse dan sentuh, serta reduced-motion.

## Tampilan

Panel bertema terang dengan aksen cyan, animasi masuk, dan geser-untuk-konfirmasi.

## Lisensi

MIT — lihat [LICENSE](LICENSE).
