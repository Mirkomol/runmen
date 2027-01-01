<div align="center">
<img src="web/logo.svg" width="72" alt="">
<h1>Runmen</h1>
<p><strong>Mac’da qaysi dastur portni band qilganini toping.</strong><br>
Find the process behind a localhost port on your Mac.</p>

[![Mac uchun yuklab olish](https://img.shields.io/badge/Download_for_Mac-Runmen_2-067cff?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Mirkomol/runmen/releases/latest/download/Runmen.zip)

macOS 14+ · Apple Silicon va Intel · [Versiya tarixi](https://github.com/Mirkomol/runmen/releases) · [English](#english)

![Localhost sahifasi, namunaviy ma’lumotlar](docs/dashboard.png)

</div>

Runmen 2 — brauzersiz, öz oynasida ishlaydigan Mac ilovasi. Ma’lumotlar Mac’dan chiqmaydi.

- **Localhost** ishlayotgan veb-serverlarni loyiha nomi bilan körsatadi. Ochish, manzilni nusxalash yoki töxtatish bitta tugmada.
- **Resurslar** CPU, GPU va RAM grafiklarini 1, 5 yoki 15 daqiqa uchun chizadi.
- **Portlar tarixi** qaysi port qachon ochilgan yoki yopilganini eslab qoladi: oxirgi 500 ta hodisa, Runmen yopilguncha.
- **Barcha portlar** va **Jarayonlar** saralanadigan jadvallar. Qator tanlansa, papka, xotira va portlar yon panelda chiqadi.
- **Menyu satri** oyna yopiq bölsa ham serverlar röyxatini körsatadi.

![Resurslar sahifasi, namunaviy ma’lumotlar](docs/resources.png)

## Örnatish

1. [Runmen.zip](https://github.com/Mirkomol/runmen/releases/latest/download/Runmen.zip) faylini yuklab oling va oching.
2. **Runmen.app**’ni **Applications** papkasiga köchiring va ishga tushiring.
3. Eski versiya bölsa, avval undan chiqing va uni öchirib tashlang.

> [!IMPORTANT]
> Ilovada Apple Developer ID imzosi va notarizatsiya yöq, shuning uchun macOS birinchi ochishda uni töxtatadi. **System Settings → Privacy & Security** sahifasining pastidagi **Open Anyway** tugmasini bosing ([Apple qöllanmasi](https://support.apple.com/en-us/102445)) yoki ilovani [manbadan yigʻing](#build). Ilova Intel Mac’da sinalgan, Apple Silicon’da hali sinalmagan.

## Foydalanish

| Tugma | Vazifasi |
| --- | --- |
| ⌘ 1 – ⌘ 5 | Sahifalar |
| ⌘ F | Port, loyiha, papka yoki PID böyicha qidirish |
| ⌘ R | Yangilash |
| ⌥ ⌘ I | Tafsilotlar paneli |
| ⌘ , | Til, körinish, yangilanish oraligʻi, menyu satri |

- **Töxtatish** jarayonga SIGTERM yuboradi va doim tasdiq söraydi. Saqlanmagan ish yöqolishi mumkin. Tizim va boshqa foydalanuvchi jarayonlari himoyalangan.
- Veb-serverlar mahalliy manzilga yuborilgan HEAD sörovi bilan aniqlanadi. Tanilmagan serverlar **Barcha portlar** sahifasida turadi.
- **Barcha interfeyslar** tarmoqdagi boshqa qurilmalar ham ulana olishi mumkinligini bildiradi, bu xavfsizlik devoriga ham bogʻliq.
- CPU jarayonlar jadvalida bir nechta yadro hisobiga 100% dan oshishi mumkin. RAM körsatkichi Activity Monitor’dan biroz farq qiladi.
- Oyna körinmay turganda batareyani tejash uchun har 30 soniyada bir ölchanadi.

<a id="build"></a>
## Manbadan yigʻish

Go 1.22+ va Xcode Command Line Tools kerak.

```sh
git clone https://github.com/Mirkomol/runmen.git
cd runmen
desktop/mac/build.sh
open dist/mac/Runmen.app
```

Interfeys SwiftUI’da (`desktop/mac`), portlarni esa ilova ichidagi Go xizmati öqiydi. `FAST=1 desktop/mac/build.sh` ishlab chiqish paytida tezroq yigʻadi.

Testlar:

```sh
go test ./...
desktop/mac/test.sh
desktop/mac/click-test.sh   # build.sh dan keyin: sahifalarni tasodifiy bosib chiqadi, ~1 daqiqa
node --test tests/*.mjs
```

**Brauzer versiyasi.** macOS 13 uchun 1.3 interfeysi saqlangan: `go run .` uni brauzerda ochadi. Tayyor paketi [1.3.0 relizida](https://github.com/Mirkomol/runmen/releases/tag/v1.3.0).

## English

Runmen 2 is a native Mac app that shows which process is behind a localhost port. It lists running web servers by project name, charts CPU, GPU and RAM, keeps a history of ports that open and close, and can stop a process after you confirm. It also lives in the menu bar. Nothing leaves your Mac. The interface is in Uzbek and English: choose yours under **Settings** (⌘ ,).

**[Download Runmen.zip](https://github.com/Mirkomol/runmen/releases/latest/download/Runmen.zip)** (macOS 14+, Apple Silicon and Intel), unzip it and move Runmen.app to Applications. The app is not notarized, so macOS blocks the first launch: click **Open Anyway** under **System Settings → Privacy & Security**, or [build it from source](#build). It has been tested on an Intel Mac, not yet on Apple Silicon.
