# ⚡ BRUTAL WALLZ

```
 █▀▀▄ █▀▀█ █──█ ▀▀█▀▀ █▀▀█ █──   █───█ █▀▀█ █── █── ▀▀▀█
 █▀▀▄ █▄▄▀ █──█ ──█── █▄▄█ █──   █▄█▄█ █▄▄█ █── █── ──█─
 ▀▀▀─ ▀─▀▀ ─▀▀▀ ──▀── ▀──▀ ▀▀▀   ─▀─▀─ ▀──▀ ▀▀▀ ▀▀▀ ▀▀▀─
```

> **A bold, high-contrast, neo-brutalist wallpaper application engineered with Flutter, Appwrite Cloud Storage & native Kotlin.**

[![Flutter](https://img.shields.io/badge/Flutter-3.27.4-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.2+-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Web-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://android.com)
[![Backend](https://img.shields.io/badge/Storage-Appwrite%20Cloud-F02E65?style=for-the-badge&logo=appwrite&logoColor=white)](https://appwrite.io)
[![Design](https://img.shields.io/badge/Aesthetic-Neo--Brutalist-FDE047?style=for-the-badge&color=FDE047&labelColor=000000)](https://github.com)
[![License](https://img.shields.io/badge/License-MIT-F9A8D4?style=for-the-badge&labelColor=000000)](LICENSE)

---

## 🖤 Overview

**Brutal Wallz** reimagines mobile wallpaper discovery through the lens of **Neo-Brutalism**. Stripping away delicate gradients and subtle glassmorphism, it embraces unapologetic raw design: heavy 2–3px solid black borders, hard offset drop shadows (`4px 4px 0px #000000`), a high-contrast pastel pop palette, and industrial monospace typography powered by **Ubuntu Sans Mono** and **Gabarito**.

Beyond aesthetics, Brutal Wallz is built for speed and reliability. It pairs an **Appwrite Cloud Storage** wallpaper CDN (`assets/wallpapers.json` manifest) with multi-tier disk caching (`cached_network_image`) and a **zero-dependency native Kotlin `WallpaperManager`** engine, allowing you to preview, test, save, and apply wallpapers to your device in milliseconds.

---

## ✨ Features

- 🎨 **Authentic Neo-Brutalist Design**: Hand-crafted UI widgets with tactile button press physics, thick borders, flat hard shadows, and bold contrasting colors.
- 📳 **Semantic Haptic Feedback**: Centralized `HapticService` with tiered tactile cues (`selection`, `light`, `medium`, `heavy`, plus two-beat `success`/`error`/`warning` patterns), cooldown debouncing, and a persistent Settings toggle.
- 📐 **Responsive Phone & Tablet Layout**: Centered floating 3-button neo-brutalist dock on both phones and tablets, slim `48dp` search bar, and adaptive grid columns (`3` on phone, `4` on tablet portrait, `6` on tablet landscape).
- ⚡ **Composite-Only Motion**: Modal slides, toasts, pull-to-refresh, progress bars, and button press shadows run on composite-only `transform`/`opacity` layers with `RepaintBoundary` isolation.
- ☁️ **Appwrite Cloud Storage**: 177 curated high-resolution wallpapers hosted on Appwrite Cloud Storage (`wallpapers` bucket) with structured metadata and color tags in `assets/wallpapers.json`.
- 📱 **Native Android Wallpaper Engine**: Direct platform channel integration (`MethodChannel('async_wallpaper')`) with Android's native `WallpaperManager`. Set wallpapers to **Home Screen**, **Lock Screen**, or **Both** instantly without heavy third-party plugins.
- 👁️ **Interactive Lock Screen Simulator**: Tap the preview icon to project simulated lock-screen elements (clock, date, notification bar) over any wallpaper to verify composition before applying.
- 💾 **Direct-to-Gallery Downloads**: Save full-resolution wallpapers to the device photo library with one tap using native storage APIs (`gal`).
- 🔍 **Instant Search & Color/Tone Tags**: Real-time filtering across wallpaper titles, categories, and auto-indexed dominant color/tone tags (`red`, `orange`, `yellow`, `green`, `cyan`, `blue`, `purple`, `pink`, `amoled`, `dark`, `light`, `monochrome`).
- ❤️ **Persistent Favorites Collection**: Bookmark favorite wallpapers with instant offline persistence via `SharedPreferences`.
- 🔄 **Custom Tactile Pull-to-Refresh**: Neo-brutalist animated pull-to-refresh (`BrutalRefreshIndicator`) with armed haptic snap and completion feedback.
- 🌗 **Adaptive Dual Themes**: Light Neo-Brutalist (cream paper background `#F4F0E6`) and high-contrast Dark Mono mode.
- 🧭 **Declarative Routing**: Smooth fade transitions using `go_router` (`/splash-page` ➔ `/loading-page` ➔ `/home-page`).
- 🔔 **In-App GitHub Releases Updater**: Built-in `UpdateService` that checks GitHub Releases for newer APK versions directly from Settings.
- 🐳 **Containerized Web Deployment**: Ready-to-run `Dockerfile`, `compose.yaml`, and `nginx.conf` for serving the Flutter web build.
- 🛠️ **Asset Pipeline & Appwrite CLI Scripts**: Built-in scripts for scraping (`download_wallpapers.dart`), dominant color re-indexing (`reindex_wallpapers.ps1`), and uploading to Appwrite (`upload_to_appwrite.ps1`).

---

## 🎨 Design System & Palette

Brutal Wallz adheres strictly to a signature neo-brutalist color system:

| Swatch | Color Name | Hex Code | Purpose |
|:---:|:---|:---:|:---|
| ![#F4F0E6](https://via.placeholder.com/15/F4F0E6/000000?text=+) | **Paper Cream** | `#F4F0E6` | Primary background canvas |
| ![#FDE047](https://via.placeholder.com/15/FDE047/000000?text=+) | **Cyber Yellow** | `#FDE047` | Primary buttons, active tabs, hero highlights |
| ![#F9A8D4](https://via.placeholder.com/15/F9A8D4/000000?text=+) | **Bubblegum Pink** | `#F9A8D4` | Favorite badges, love actions, alert accents |
| ![#93C5FD](https://via.placeholder.com/15/93C5FD/000000?text=+) | **Pastel Blue** | `#93C5FD` | Secondary buttons, category chips, informational modals |
| ![#86EFAC](https://via.placeholder.com/15/86EFAC/000000?text=+) | **Neon Mint** | `#86EFAC` | Success toasts, apply confirmations, active states |
| ![#FDBA74](https://via.placeholder.com/15/FDBA74/000000?text=+) | **Warm Orange** | `#FDBA74` | Warning cues, tertiary actions |
| ![#000000](https://via.placeholder.com/15/000000/FFFFFF?text=+) | **Ink Black** | `#000000` | High-contrast 2–3px structural borders & 4px hard drop shadows |

**Typography**: Monospaced weights (Regular, Medium, SemiBold, Bold) provided by [`Ubuntu Sans Mono`](https://fonts.google.com/specimen/Ubuntu+Sans+Mono) alongside bundled `Gabarito` display fonts in `assets/fonts/`.

---

## 📱 Application Flow

```
┌────────────────────────┐
│      SplashPage        │  ➜ Animated BrutalLogoMark cold-start intro
└───────────┬────────────┘
            │
            ▼
┌────────────────────────┐
│     LoadingPage        │  ➜ Neo-brutalist animated progress bar & color cycles
└───────────┬────────────┘
            │
            ▼
┌────────────────────────┐
│       HomePage         │  ➜ Floating 3-button dock with 3 core workspaces:
├────────────────────────┤
│  [1] Explore Gallery   │  ➜ Responsive 3/4/6-col grid, slim search, pull-to-refresh
│  [2] Favorites         │  ➜ Persisted saved wallpapers
│  [3] Settings          │  ➜ Dark mode, haptic feedback toggle, cache clearing, updates
└───────────┬────────────┘
            │ (Tap wallpaper card)
            ▼
┌────────────────────────┐
│   Wallpaper Modal      │
├────────────────────────┤
│  • Fullscreen View     │  ➜ High-res cached Appwrite network render
│  • Lock Screen Sim     │  ➜ Overlay real-time clock & notification preview
│  • Save to Gallery     │  ➜ Direct file export via Gal
│  • Set Wallpaper       │  ➜ Bottom sheet: [Home] / [Lock] / [Both Screens]
└────────────────────────┘
```

---

## 🏗️ Architecture & Project Structure

```
brutal_wallz/
├── .github/workflows/       # GitHub Actions CI & release workflows
├── android/                 # Native Android container & WallpaperManager implementation
│   └── app/src/main/kotlin/.../MainActivity.kt  # MethodChannel native wallpaper handler
├── assets/
│   ├── fonts/               # Bundled Gabarito font family
│   ├── icon/                # App launcher & splash icon assets
│   └── wallpapers.json      # Structured wallpaper manifest (177 Appwrite entries)
├── bin/
│   └── test_api.dart        # Standalone API probe script
├── lib/
│   ├── components/
│   │   ├── brutal_button.dart             # Reusable neo-brutalist button with static hard shadow & haptics
│   │   ├── brutal_logo_mark.dart          # Animated cold-start neo-brutalist logo mark
│   │   └── brutal_refresh_indicator.dart  # Tactile custom pull-to-refresh with armed/success haptics
│   ├── globals/
│   │   ├── app_constants.dart             # Storage keys and static constants
│   │   ├── app_state.dart                 # Global ChangeNotifier state (theme, haptics, wallpapers)
│   │   ├── router.dart                    # GoRouter configuration & fade transitions
│   │   └── themes.dart                    # Light & Dark neo-brutalist ThemeData
│   ├── models/
│   │   └── wallpaper_model.dart           # Immutable wallpaper data model (JSON deserialization)
│   ├── pages/
│   │   ├── home_page.dart                 # Core dashboard (gallery, favorites, settings, modal)
│   │   ├── loading_page.dart              # Animated splash transition
│   │   └── splash_page.dart               # Cold-start choreographed splash screen
│   ├── services/
│   │   ├── appwrite_client.dart           # Appwrite Cloud client & storage bucket config
│   │   ├── haptic_service.dart            # Semantic haptic coordinator with debouncing & patterns
│   │   ├── update_service.dart            # GitHub Releases update checker
│   │   └── wallpaper_service.dart         # MethodChannel bridge to native WallpaperManager
│   └── main.dart                          # App initialization, SharedPreferences, MultiProvider
├── scripts/
│   ├── download_wallpapers.dart           # Wallhaven API scraper & asset bundler
│   ├── generate_app_icons_test.dart       # App icon generation helper
│   ├── reindex_wallpapers.ps1             # Dominant color & tone tag indexer
│   └── upload_to_appwrite.ps1             # Appwrite Storage uploader & manifest updater
├── test/                                  # Unit, widget, and platform-channel mock tests
├── appwrite.config.json                   # Appwrite project configuration
├── compose.yaml                           # Docker Compose config for Flutter web
├── Dockerfile                             # Multi-stage Flutter web container build
└── nginx.conf                             # Nginx config for containerized web serving
```

---

## ⚙️ Tech Stack & Key Libraries

| Package | Version | Purpose |
|:---|:---|:---|
| [`flutter`](https://flutter.dev) | `3.27.4` | Cross-platform UI toolkit |
| [`appwrite`](https://pub.dev/packages/appwrite) | `^17.1.0` | Appwrite Cloud Storage client |
| [`provider`](https://pub.dev/packages/provider) | `^6.1.5` | Reactive app state management (`AppState`) |
| [`go_router`](https://pub.dev/packages/go_router) | `^16.1.0` | Declarative routing and deep navigation |
| [`google_fonts`](https://pub.dev/packages/google_fonts) | `^6.3.0` | Monospaced typography (`Ubuntu Sans Mono`) |
| [`cached_network_image`](https://pub.dev/packages/cached_network_image) | `^3.4.1` | Efficient multi-tier image caching & memory management |
| [`flutter_cache_manager`](https://pub.dev/packages/flutter_cache_manager) | `^3.4.1` | Cache eviction, disk storage, and offline retrieval |
| [`gal`](https://pub.dev/packages/gal) | `^2.3.3` | Cross-platform gallery storage and photo saving |
| [`shared_preferences`](https://pub.dev/packages/shared_preferences) | `^2.5.3` | Persistent storage for bookmarks and user settings |
| [`custom_refresh_indicator`](https://pub.dev/packages/custom_refresh_indicator) | `^4.0.2` | Custom neo-brutalist pull-to-refresh physics |
| [`http`](https://pub.dev/packages/http) | `^1.2.2` | Lightweight HTTP client for GitHub Releases update checks |
| [`dio`](https://pub.dev/packages/dio) | `^5.11.1` | HTTP client for wallpaper scraping & network utilities |

---

## 🚀 Getting Started

### Prerequisites

Ensure you have the following installed:
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.27.0`)
- [Android SDK](https://developer.android.com/studio) (API level 21+)
- [Git](https://git-scm.com/)
- [Appwrite CLI](https://appwrite.io/docs/tooling/command-line/installation) *(optional, for uploading new wallpapers)*

### 1. Clone the Repository

```bash
git clone https://github.com/upmanyu430/brutal_wallz.git
cd brutal_wallz
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Run the App

Connect an Android device or launch an emulator:

```bash
flutter run
```

Or run the containerized web build with Docker Compose:

```bash
docker compose up --build
```

---

## 🛠️ Wallpaper Pipeline & Appwrite Scripts

Brutal Wallz includes PowerShell and Dart scripts to manage the wallpaper catalog:

### Upload Wallpapers to Appwrite Storage

Uploads local wallpapers referenced in `assets/wallpapers.json` to the Appwrite `wallpapers` bucket and updates `imagePath` / `thumbnailPath` to remote view URLs:

```powershell
pwsh scripts/upload_to_appwrite.ps1
```

### Re-Index Color & Tone Tags

Analyzes image pixels on a 48×48 grid to assign dominant color and brightness tags (`amoled`, `dark`, `light`, `monochrome`, and hue tags):

```powershell
pwsh scripts/reindex_wallpapers.ps1
```

### Wallhaven Scraper CLI

Downloads fresh batches of wallpapers from Wallhaven with rate-limit backoff:

```bash
dart run scripts/download_wallpapers.dart
```

---

## 🧪 Testing & Quality Assurance

Brutal Wallz includes unit, widget, and platform-channel mock tests in `test/`.

### Run All Tests

```bash
flutter test
```

### Run Static Analysis

```bash
flutter analyze
```

### Run Specific Test Suites

```bash
flutter test test/app_state_test.dart
flutter test test/wallpaper_model_test.dart
flutter test test/update_service_test.dart
flutter test test/brutal_button_test.dart
flutter test test/haptic_service_test.dart
```

---

## 🔌 Native Android Platform Channel

Brutal Wallz communicates with Android's native `android.app.WallpaperManager` via a lightweight `MethodChannel` (`async_wallpaper`) defined in `android/app/src/main/kotlin/.../MainActivity.kt`.

### Supported Method Calls

| Method Call | Arguments | Description |
|:---|:---|:---|
| `set_home_wallpaper_file` | `{'url': String, 'goToHome': bool}` | Sets Home Screen wallpaper from local file |
| `set_lock_wallpaper_file` | `{'url': String, 'goToHome': bool}` | Sets Lock Screen wallpaper from local file |
| `set_both_wallpaper_file` | `{'url': String, 'goToHome': bool}` | Sets both Home and Lock Screen wallpapers |
| `set_home_wallpaper` | `{'url': String, 'goToHome': bool}` | Downloads & sets Home Screen wallpaper |
| `set_lock_wallpaper` | `{'url': String, 'goToHome': bool}` | Downloads & sets Lock Screen wallpaper |
| `set_both_wallpaper` | `{'url': String, 'goToHome': bool}` | Downloads & sets both wallpapers |

*All wallpaper bitmap decoding runs off the UI thread via Kotlin worker threads to prevent frame drops.*

---

## 🤝 Contributing

Contributions are welcome! To maintain consistency:

1. Fork the repository and create your feature branch:
   ```bash
   git checkout -b feat/your-feature-name
   ```
2. Ensure all formatting and linter checks pass:
   ```bash
   dart format .
   flutter analyze
   ```
3. Verify test coverage:
   ```bash
   flutter test
   ```
4. Follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `refactor:`, `test:`).
5. Open a Pull Request.

---

## 📄 License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for details.
