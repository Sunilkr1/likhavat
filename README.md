<div align="center">

<img src="store/icon-512.png" width="112" alt="Likhavat logo">

# Likhavat

**A handwriting and notes app for Android tablets. Free, no ads, no account.**

लिखो, अपने हाथ से

[![CI](https://github.com/Sunilkr1/likhavat/actions/workflows/ci.yml/badge.svg)](https://github.com/Sunilkr1/likhavat/actions/workflows/ci.yml)
![Platform](https://img.shields.io/badge/platform-Android-3DDC84)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B)
![License](https://img.shields.io/badge/license-source--available-4338CA)

</div>

![Writing page with gold and neon ink, shapes and stickers](docs/screenshots/write.png)

| Home | Privacy |
| --- | --- |
| ![Home screen with folders and notebooks](docs/screenshots/home.png) | ![Privacy policy](docs/screenshots/privacy.png) |

## Features

**Write**
- Fountain pen, ball pen, pencil and highlighter, with palm rejection for a stylus
- Shimmering inks such as gold, silver and emerald
- Neon laser that fades away or stays on the page
- Lines, arrows, squares, rectangles, circles, ovals and triangles
- 12 page types, from ruled and grid to music and blackboard
- Page lock, so nothing moves while you write

**Put everything on one page**
- Typed text, tables, photos, links, stickers and labels
- Write on PDFs
- Browse the web beside your note and add the text you select

**Study**
- Turn Hindi and English handwriting into text
- Search inside your handwriting
- Cover answers with tape and tap to check yourself
- Smart Script tidies your handwriting but keeps your style

**Stay organised**
- Tabs for open notes, folders with your own picture and colour
- Export to PDF, PNG or text
- Backup and restore, app lock, dark mode

## Privacy

Notes stay on your tablet. There is no account and no server. The internet is
used only to download handwriting languages and for the built-in browser. See
the [privacy policy](PRIVACY.md).

## Build it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer
and the Android SDK.

```sh
git clone https://github.com/Sunilkr1/likhavat.git
cd likhavat
flutter pub get
flutter run
```

Run the tests with `flutter test`.

## How the code is organised

```
lib/
├── app/          app, theme
├── core/         database, shared widgets
└── features/
    ├── drawing/      pages, pens, shapes, stickers, PDF
    ├── handwriting/  handwriting to text, Smart Script
    ├── editor/       text notes, checklists, tabs
    ├── browser/      web page beside a note
    ├── notes/        home, search, trash
    ├── folders/
    ├── export/
    ├── backup/
    ├── security/     app lock
    ├── settings/
    └── splash/
```

Each feature is split into `domain`, `data`, `application` and `presentation`
where it needs them. Built with Flutter, Riverpod and SQLite.

## Contributing

Found a bug or have an idea? [Open an issue](https://github.com/Sunilkr1/likhavat/issues).
Read [CONTRIBUTING.md](CONTRIBUTING.md) before you send a pull request.

## License

The source is open to read, but not free to copy: using it in another app or
publishing it again needs written permission. See [LICENSE](LICENSE).

Thanks to [Inter](https://github.com/rsms/inter) and
[Noto Sans Devanagari](https://github.com/notofonts/devanagari) (SIL Open Font
License) and Google ML Kit.
