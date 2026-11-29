# StreamVerse 🎬

A Netflix / Prime-style **movie & TV streaming app built with Flutter**. Browse,
search, **stream and download** thousands of titles — with full **season &
episode** navigation for classic shows.

> **100% legal.** All content is served from the [Internet Archive](https://archive.org),
> which hosts public-domain and openly-licensed films and TV. No API key required.

## Features

- 🏠 Netflix-style home with a hero banner and curated browse rows
- 🔎 Full-text search across the movie & TV catalogue
- 📺 **Seasons → episodes** navigation (auto-parsed from `SxxExx` filenames)
- ▶️ Built-in video player with scrubbing & play/pause
- ⬇️ One-tap **download** for every movie and episode
- 🎨 Dark, modern UI — runs on **web, Android & iOS** from one codebase

## Categories

Trending Movies · Classic TV Shows · Sci-Fi & Horror · Film Noir ·
Cartoons & Animation · Westerns · Comedy Classics · Silent Era

## Tech

- **Flutter** (Material 3)
- `http` · `cached_network_image` · `video_player` · `url_launcher`
- Data: Internet Archive `advancedsearch` + `metadata` APIs

## Run locally

```bash
flutter pub get
flutter run -d chrome      # web
flutter run                # a connected device/emulator
```

## Build

```bash
flutter build web --release      # -> build/web
flutter build apk --release      # -> build/app/outputs/flutter-apk
```

## Deploy (Vercel)

`vercel.json` installs Flutter during the Vercel build and publishes `build/web`.
Just import the repo into Vercel — no extra configuration needed.

---

Content © their respective owners, provided under public-domain / open licenses
via the Internet Archive. StreamVerse is a player/browser and hosts no media
itself.
