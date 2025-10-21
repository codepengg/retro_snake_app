# Retro Snake Game

Game Snake klasik dengan tema retro neon yang dibuat menggunakan Flutter. Game ini menampilkan visual bergaya pixel-art dengan warna neon (hijau, ungu, biru muda) di atas latar hitam, dilengkapi dengan efek animasi dan suara yang menarik.

## 🎮 Fitur

### Visual & Tema
- **Tema Retro Neon**: Warna hijau neon (#00FF41), ungu neon (#BF00FF), dan biru neon (#00BFFF)
- **Efek Grid**: Background dengan garis tipis neon yang halus
- **Animasi Glitch**: Efek retro glitch saat game over dengan animasi CRT
- **Font Retro**: Menggunakan font bergaya digital retro (Press Start 2P atau fallback monospace)

### Gameplay
- **Kontrol Intuitive**: 
  - Desktop: Arrow keys untuk kontrol + Spacebar untuk pause
  - Mobile: Swipe gestures atau tombol directional pad di layar
- **Snake Growth**: Snake bertambah panjang setiap memakan makanan
- **Scoring**: +10 poin setiap makanan yang dimakan
- **Collision Detection**: Game over jika snake menabrak dinding atau dirinya sendiri

### UI/UX
- **Start Screen**: Judul "RETRO SNAKE" dengan animasi glitch/CRT
- **Game Screen**: Skor real-time, high score, dan kontrol pause
- **Game Over Screen**: Tampilan skor akhir dengan opsi restart
- **Navigasi**: Tombol [Start Game], [High Scores], [Settings]

### Fitur Tambahan
- **Persistent Storage**: High score disimpan menggunakan SharedPreferences
- **Sound Effects**: Dukungan untuk suara makan, tabrakan, dan start (opsional)
- **Custom Painter**: Menggunakan CustomPainter untuk performa rendering tinggi
- **Responsive Design**: Adaptif untuk berbagai ukuran layar

## 📁 Struktur File

```
lib/
├── main.dart                    # Entry point aplikasi dengan routing
├── game/
│   ├── snake_game.dart         # Core game logic dan UI
│   ├── snake_painter.dart      # Custom painter untuk rendering
│   └── game_state.dart         # State management game
├── ui/
│   ├── start_screen.dart       # Layar mulai dengan animasi
│   └── game_over_screen.dart   # Layar game over
└── assets/
    ├── sounds/                 # File audio (opsional)
    └── fonts/                  # Font custom (opsional)
```

## 🎯 Cara Menjalankan

1. **Install Dependencies**
   ```bash
   flutter pub get
   ```

2. **Jalankan Aplikasi**
   ```bash
   # Untuk desktop (macOS/Windows/Linux)
   flutter run -d macos
   flutter run -d windows
   flutter run -d linux
   
   # Untuk mobile
   flutter run -d android
   flutter run -d ios
   
   # Untuk web
   flutter run -d chrome
   ```

3. **Build untuk Release**
   ```bash
   # Desktop
   flutter build macos
   flutter build windows
   flutter build linux
   
   # Mobile
   flutter build apk
   flutter build ios
   
   # Web
   flutter build web
   ```

## 🔧 Konfigurasi

### Dependencies
- `flutter`: SDK utama
- `audioplayers ^5.0.0`: Untuk sound effects
- `shared_preferences ^2.2.2`: Untuk menyimpan high score

### Assets (Opsional)
- **Fonts**: Letakkan file `PressStart2P.ttf` di `assets/fonts/`
- **Sounds**: Letakkan file audio di `assets/sounds/`:
  - `eat.wav`: Suara saat makan makanan
  - `game_over.wav`: Suara saat game over
  - `start.wav`: Suara saat game mulai

## 🎮 Kontrol Game

### Desktop
- **Arrow Keys**: Kontrol arah snake (↑↓←→)
- **Spacebar**: Pause/Resume game
- **Mouse**: Klik tombol di UI

### Mobile
- **Swipe Gestures**: Geser ke arah yang diinginkan
- **Touch Buttons**: Gunakan tombol panah di layar
- **Tap**: Tekan tombol di UI

## 🎨 Kustomisasi

### Warna Tema
```dart
// Dalam snake_painter.dart
static const Color neonGreen = Color(0xFF00FF41);   // Snake head
static const Color neonPurple = Color(0xFFBF00FF);  // Food
static const Color neonBlue = Color(0xFF00BFFF);    // Snake body
static const Color darkBackground = Color(0xFF0D0D0D);
```

### Kecepatan Game
```dart
// Dalam snake_game.dart
static const Duration _gameDuration = Duration(milliseconds: 200);
```

### Ukuran Grid
```dart
// Dalam game_state.dart
static const int gridWidth = 20;
static const int gridHeight = 20;
```

## 🚀 Fitur Mendatang

- [ ] Multiple difficulty levels
- [ ] Power-ups dan bonus items
- [ ] Leaderboard online
- [ ] Theme selector
- [ ] Multiplayer mode
- [ ] Achievement system

## 🐛 Troubleshooting

### Font tidak muncul
- Pastikan file font `PressStart2P.ttf` ada di folder `assets/fonts/`
- Uncomment bagian fonts di `pubspec.yaml`
- Jalankan `flutter pub get`

### Audio tidak berfungsi
- Pastikan file audio ada di folder `assets/sounds/`
- Cek permission audio di platform target
- Audio bersifat opsional, game tetap berjalan tanpa audio

### Performance issues
- Pastikan menggunakan CustomPainter untuk rendering
- Avoid excessive setState calls
- Consider reducing grid size untuk device lama

## 📝 Lisensi

Project ini dibuat untuk tujuan edukasi dan demonstrasi. Silakan digunakan dan dimodifikasi sesuai kebutuhan.

---

**Selamat bermain Retro Snake! 🐍✨**
