# SadikDrive — Native (Flutter) v0.1

SadikDrive-এর native version-এর foundation। এটা Flutter (Dart) দিয়ে বানানো,
একবার লিখলে Android-এ native app হিসেবে চলবে। Web version (v3.6)-এর মতোই
Home, Files, Vault, Cloud, Search, Settings আছে।

## v0.1-এ যা আছে

- **Home** — 𝚂𝚊𝚍𝚒𝚔 𝙳𝚛𝚒𝚟𝚎 নাম, Safe & Private card, Vault card, Library
  (Photos & videos, Music, Documents, Telegram Cloud, People, Starred)
- **Files** — ফোন থেকে file যোগ করা (আসল file app-এর ভেতরে copy হয়),
  search, sort (নতুন আগে), star, rename নয় — details, Vault-এ পাঠানো,
  delete, file-এর পাশে ☁️ বোতামে Telegram-এ upload (Bot দিয়ে, 50 MB পর্যন্ত)
- **Vault** — ৪ সংখ্যার PIN (SHA-256 hash), PIN ভুলে গেলে recovery code
  (SD-XXXX-XXXX, একবারই দেখায়), Vault-এর file list
- **Cloud** — api_id, api_hash, phone, Bot token, chat id save করা,
  Bot connection test (getMe)
- **Search** — নাম দিয়ে file খোঁজা
- **Settings** — Dark mode, Recovery Gmail + Telegram Bot token/chat id, About

## যা এখনো নেই (পরের ধাপ)

- **TDLib** — পুরো Telegram user login, 2GB file, folder = Telegram group
- Auto backup (Camera/WhatsApp folder), face recognition (People),
  share link, আসল file encryption, grid view, PDF preview

## PC ছাড়া APK বানানো (GitHub Actions, free)

PC নেই, তাতে সমস্যা নেই — APK বানাবে GitHub-এর free cloud machine।

1. **GitHub account** বানাও (github.com, free)। না থাকলে আগে এটা করো।
2. GitHub-এ নতুন repo বানাও, নাম দাও `sadikdrive` (Public রাখলেই free Actions চলে)।
3. এই folder-এর সবকিছু repo-তে upload করো: `app/` folder, `.github/` folder,
   `README.md`। (PC থাকলে `git push` করলেই হয়; ফোনে হলে GitHub app বা
   Chrome-এ github.com খুলে upload করো।)
4. Repo-র **Actions** tab-এ যাও — "Build SadikDrive APK" run হবে।
   শেষ হলে নিচে **Artifacts** থেকে `sadikdrive-apk` download করো।
5. ফোনে APK install করো (প্রথমবার "Unknown sources / Install unknown apps"
   allow করতে হতে পারে)।

## সত্যি কথা

- এই code এখানে (Muse-এর জায়গায়) compile করে test করা হয়নি, কারণ এখানে
  Flutter/Android SDK নেই। প্রথম cloud build-এ error এলে সেই error-এর
  screenshot দিও, ঠিক করে দেবো।
- TDLib যোগ করা পরের বড় ধাপ। আগে base APK-টা build হোক, তারপর TDLib।

## Folder গঠন

```
sadikdrive-flutter/
  app/
    pubspec.yaml        # Flutter project + dependencies
    lib/
      main.dart         # পুরো app — Home, Files, Vault, Cloud, Search, Settings
  .github/
    workflows/
      build-apk.yml     # GitHub Actions — PC ছাড়া APK build
  README.md             # এই file
```
