# Bocil Simulator (3D Diorama)

Game life-sim 2.5D/3D diorama bernuansa nostalgia masa kecil desa Indonesia (terinspirasi dari *Harvest Moon* & *Warung Life Simulator*), dibangun ringan dengan **Three.js (WebGL)** sehingga mudah dimainkan langsung di browser HP dan dibungkus ke APK/AAB Android lewat Capacitor & GitHub Actions.

## Fitur Prototipe v0.2
- **Dunia 3D Diorama**: Rumah genteng, Kebun & Sumur bata (tanaman 3D tumbuh!), SD Negeri 01 + bendera Merah Putih berkibar, Warung Bu Siti + kucing tidur, Rental PS Bang Jeko (pintu *rolling door* buka/tutup otomatis!), Pos Ronda + kentongan, Lapangan Bola + gawang & bola 3D, Sungai + jembatan bambu, dan Alas (hutan tropis).
- **Siklus Siang–Sore–Malam Dinamis**: Bayangan matahari bergerak dari pagi → *golden hour* → malam biru adem lengkap dengan cahaya lampu jalan, jendela rumah, bohlam warung, lentera pos ronda, dan kunang-kunang!
- **Jadwal Aktivitas Berbasis Jam**:
  - SD Negeri 01: `07:00–12:00` (Minggu libur)
  - Kebun & Sumur: `05:30–17:00`
  - Mandi Sungai: `07:00–15:00` *(lewat jam 3 sore ditutup!)*
  - Main Bola: `12:00–17:00`
  - Alas (Hutan): `08:00–16:30`
  - Rental PS: `12:00–17:00` *(lewat jam 5 sore tutup & waktunya pulang!)*
  - Warung Bu Siti: `06:00–20:00`
  - Pos Ronda: `17:00–21:00`
  - Rumah: Tidur ≥ `17:00` (dijemput Ibu jika masih di luar lewat `21:30`).
- **Kontrol Mobile-Friendly**: Joystick sentuh, ketuk tanah / label lokasi untuk auto-jalan, tombol zoom (`+`/`−`), kecepatan waktu (`⏸ / 1× / 3× / 10×`), atau keyboard (`WASD` + `E`/`Space`).
