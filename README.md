# Tower Finder

Aplikasi iOS native (SwiftUI + MapKit) untuk menampilkan sektor tower seluler
seperti di screenshot: tower, device, azimuth, radius, dan luas sektor, di atas
peta satelit.

## Yang bisa dilakukan

- **Cari cell persis** dari data Field Test (MCC/MNC/TAC/Cell ID) lewat
  OpenCellID `GET /cell/get`. Butuh API key OpenCellID gratis (1.000
  request/hari). Key dimasukkan di app, hanya dikirim dari HP langsung ke
  opencellid.org.
- **Cari tower di sekitar device** tanpa key, lewat endpoint publik OpenCellID
  `ajax/getCells.php`. Hasilnya data komunitas, tanpa Cell ID, dan bisa lama.
- **Dua device**: tab *Device ini* dan *Device satunya lagi*. Masing-masing
  punya nama, nomor HP (label manual), data seluler, tower, dan sektornya
  sendiri, ditampilkan bareng di satu peta. Ini untuk mengecek nomor/HP yang
  satunya lagi dengan mengisi datanya di HP itu, lalu memasukkan datanya di
  sini.
- **Sektor manual**: azimuth, radius, dan lebar sektor digeser lewat slider.
  OpenCellID tidak menyimpan azimuth, jadi azimuth selalu manual.
- **GPS**: titik Device ini bisa diambil dari GPS HP. Titik device satunya
  lagi diatur lewat ketukan di peta.

## Batas yang jujur

- iOS **tidak** mengekspos Cell ID serving cell atau nomor HP SIM ke app
  pihak ketiga. Jadi data seluler dan nomor HP harus diketik manual.
  Cara ambilnya: dial `*3001#12345#*` di app Telepon, buka Serving Cell Info,
  catat TAC dan Cell ID/ECI. Kalau yang tampil eNB ID + sektor, isi kolom
  itu, ECI dihitung otomatis (eNB × 256 + sektor).
- App ini **tidak bisa** membaca HP lain dari jarak jauh. Untuk device satunya
  lagi, ambil datanya di HP itu, lalu isi di tab kedua.
- Posisi tower OpenCellID adalah perkiraan komunitas (CC BY-SA 4.0), bukan
  data resmi operator. Kalau cell tidak ketemu, biasanya cell itu belum pernah
  teramati atau ID-nya berubah.

## Build

Push ke `main` memicu GitHub Actions (macOS, XcodeGen + xcodebuild) yang
membangun IPA unsigned dan mempublikasikannya ke release `v1.0.0` dan
`latest`:

- Rolling IPA: https://github.com/bangmujer/tower-finder/releases/download/latest/towerfinder-unsigned.ipa

IPA unsigned, install dengan AltStore / Sideloadly / ESign / TrollStore
(di perangkat yang mendukung). Target iOS 17.0+.

## Struktur

- `Sources/` — SwiftUI app (MapKit, CoreLocation, OpenCellID client)
- `project.yml` — spesifikasi XcodeGen
- `.github/workflows/build-ipa.yml` — build + rilis IPA
