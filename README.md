<div align="center">
<img src="web/logo.svg" width="72" alt="">
<h1>Runmen</h1>
<p><strong>Mac’da qaysi dastur portni band qilganini toping.</strong><br>
Find the process behind a localhost port on your Mac.</p>

[![Universal ZIP yuklab olish](https://img.shields.io/badge/Download_for_Mac-Universal_ZIP-6246ed?style=for-the-badge&logo=apple&logoColor=white)](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-universal.zip)

[Apple Silicon](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-arm64.zip) · [Intel](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-amd64.zip) · [Release notes](https://github.com/Mirkomol/runmen/releases/latest) · [English guide](#english)

</div>

## Runmen 1.3.0

**Resurslar** bo‘limida CPU, GPU va RAM yukini kuzating. Grafiklar oxirgi 1, 5 yoki 15 daqiqani ko‘rsatadi. 5 soniyalik interval standart, tezroq kuzatish uchun 2 soniyani tanlang.

- **CPU** barcha yadrolarning o‘rtacha bandligi. Birinchi qiymat uchun ikki o‘lchov kerak.
- **GPU** drayver ko‘rsatgan bandlik. Bir nechta grafik protsessor bo‘lsa, eng yuqori qiymat chiqadi. Ma’lumot berilmasa, chiziq o‘rnida izoh ko‘rsatiladi.
- **RAM** band xotiraning taxminiy ulushi va hajmi. macOS Activity Monitor bilan kichik farqlar bo‘lishi mumkin.
- **Runmen sarfi** xizmatning bir yadroga nisbatan CPU sarfi va rezident xotirasi. Brauzer xarajati alohida.

Resurslar oynasida portlar kuzatuvi to‘xtaydi. Bu vaqtdagi qisqa port o‘zgarishlari tarixga tushmasligi mumkin. Boshqa bo‘limlar ochilganda resurslarni o‘lchash to‘xtaydi. Grafiklar sahifa xotirasida saqlanadi.

![Resurslar bo‘limining namunaviy grafiklari, sinov ma’lumotlari](docs/resources.png)

**Boshqaruv**

- **Sozlamalar** orqali tizim, yorug‘ yoki tungi ko‘rinishni tanlang. Qidiruv uchun ⌘ K yoki /, yangilash uchun R tugmasini bosing.
- Jarayon nomi uning papkasi, PID, CPU, xotira va portlarini ochadi. Ko‘rsatkich kartasini bosib oxirgi 40 ta o‘lchov grafigini ko‘ring.
- Yangilanish oralig‘ini 2, 5, 15 yoki 30 soniyaga sozlang. Fonda avtomatik o‘lchovlar to‘xtaydi. Sahifaga qaytganda ma’lumotlar yangilanadi.
- 50 qatordan uzun ro‘yxatlar sahifalarga bo‘linadi. Filtrlar va qidiruv barcha natijalarni qamrab oladi.

**Localhost** — Runmen ochilganda faqat HTTP yoki HTTPS orqali javob bergan mahalliy veb-serverlar chiqadi. Manzilni nusxalash yoki brauzerda ochish mumkin.

**Developer Mode** — yon paneldagi tugmani yoqing. Barcha ko‘rinadigan TCP va UDP portlari ochiladi. **Jarayonlar** bo‘limida Claude, WeChat va boshqa ishlayotgan dasturlarni porti bo‘lmasa ham topishingiz mumkin. Sahifa qayta yuklanganda oddiy rejimga qaytadi.

**Oldingi versiyadan yangilash** — eski Runmen oynasidagi chiqish tugmasini bosing. Yangi ZIP faylni ochib, Applications ichidagi Runmen.app o‘rniga ko‘chiring.

## Yuklab olish

**[Universal ZIP](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-universal.zip)** ikkala protsessorni ham qo‘llaydi. Kichikroq fayl uchun quyidagi jadvaldan foydalaning.

|  → About This Mac | Mos paket |
| --- | --- |
| Chip · Apple M seriyasi | [Apple Silicon yuklab olish](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-arm64.zip) |
| Processor · Intel | [Intel yuklab olish](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-amd64.zip) |

<a id="ornatish"></a>
## O‘rnatish

1. Yuqoridagi ZIP havolasini bosing. **Code → Download ZIP** orqali faqat manba kodi yuklanadi.
2. **Downloads** papkasida arxivni oching va **Runmen.app** faylini **Applications** ichiga ko‘chiring.
3. Runmen’ni oching. Dashboard standart brauzerda ishga tushadi. Qidiruv uchun `/` tugmasini bosib, masalan, `3000` deb yozing.

> [!IMPORTANT]
> macOS 13 yoki yangiroq versiyasi tavsiya etiladi. Paketlar Linux’da yig‘ilgan. Arxitekturalar tekshirildi, macOS’da ishga tushirish hali sinalmagan. Apple Developer ID imzosi va notarizatsiya yo‘q. Gatekeeper ochishga ruxsat bermasa, [Apple qo‘llanmasi](https://support.apple.com/en-us/102445) bilan tanishing yoki [manbadan yig‘ing](#build).

![Runmen dashboard — Localhost rejimi](docs/dashboard.png)

![Runmen — tungi rejim](docs/dark.png)

## English

Open **Resurslar** to see CPU, GPU and RAM charts for 1, 5 or 15 minutes. Unavailable GPU readings are marked explicitly. Port polling pauses on this page. The Runmen cost indicator excludes browser usage.

Select a theme under **Sozlamalar**, use ⌘ K to search and click any process name for details. Click a metric to inspect up to 40 samples. Polling pauses while the tab is hidden.

Runmen starts with detected HTTP and HTTPS servers. Turn on Developer Mode to see all visible processes and ports. Runmen shows listening TCP ports, bound UDP sockets, process IDs, memory, CPU and recent port changes. Search by port, process or project folder. Stopping a process requires confirmation and can close all its connections. The dashboard runs locally in your browser. The interface is in Uzbek.

**[Download Universal for macOS](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-universal.zip)**, unzip it and move Runmen.app into Applications. macOS 13+ recommended. Builds are cross-compiled and have not yet been tested on macOS. They lack Apple Developer ID signing and notarization. Gatekeeper may prevent launch. [Build from source](#build) or see [Apple’s guidance](https://support.apple.com/en-us/102445).

## Foydalanish

- **Portlar** jadvalida `/` tugmasi bilan qidiruvga o‘ting. Port, IP, PID, jarayon yoki ish papkasini yozing. TCP va UDP filtrlari yordamida ro‘yxatni qisqartiring.
- **Faqat localhost** filtri faqat loopback manzillarini bildiradi. `*` barcha interfeyslarga bog‘langan soket. Amaldagi tarmoq ruxsatlari xavfsizlik devoriga ham bog‘liq. Bitta port bir nechta satrda chiqishi mumkin.
- Nusxalash va ochish tugmalari TCP uchun HTTP manzilini taklif qiladi. 443 va 8443 uchun HTTPS ishlatiladi. Bu taxmin Developer Mode’da protokoli aniqlanmagan manzillarga tegishli. Aniqlangan serverlar uchun haqiqiy HTTP yoki HTTPS sxemasi ishlatiladi.
- **Jarayonlar** bo‘limida CPU, rezident xotira va portlar ko‘rinadi. Ustun sarlavhasini bosib saralang.
- Qizil to‘xtatish belgisini bossangiz, PID, boshlanish vaqti, mavjud bo‘lsa ish papkasi va barcha ko‘rinayotgan portlar ko‘rsatiladi. **To‘xtatish** butun jarayonga SIGTERM yuboradi. Dastur signalni e’tiborsiz qoldirishi yoki qayta ishga tushishi mumkin. Port bo‘shaganini jadvalda tekshiring.
- **Portlar tarixi** oxirgi 500 o‘zgarishni sahifa xotirasida saqlaydi. Ikki o‘lchov orasidagi qisqa hodisalar, pauza va brauzer fon rejimida ayrim o‘zgarishlar ko‘rinmasligi mumkin. Grafiklar oxirgi 40 o‘lchovni ko‘rsatadi.
- Yon paneldagi chiqish tugmasi Runmen’ni yopadi. Sahifa yopilsa, taxminan 10 daqiqa so‘rovsiz qolgach xizmat o‘zi o‘chadi.

## Arxitektura va xavfsizlik

Go serveri faqat `127.0.0.1` da tasodifiy port tinglaydi. HTML, CSS, JavaScript va Lucide ikonkalari bajariladigan fayl ichida. Telemetriya va tashqi servislar yo‘q. Runmen o‘z portini ham ko‘rsatadi.

- `resources_darwin.go` Mach va IOKit hisoblagichlarini purego orqali faqat so‘rov vaqtida o‘qiydi. RAM hisobiga ichki, simlangan (wired) va siqilgan sahifalar kiradi, bo‘shatilishi mumkin bo‘lgan sahifalar ayriladi. GPU uchun IOAccelerator drayverining Device Utilization % qiymati ishlatiladi. Administrator huquqi kerak emas. Purego litsenziyasi LICENSE-purego faylida.
- `webservers.go` foydalanuvchining mahalliy veb-serverga o‘xshash TCP tinglovchilariga loopback orqali qisqa HEAD so‘rovini yuboradi. Redirect kuzatilmaydi. Mahalliy TLS sertifikatiga ishonchni brauzer mustaqil tekshiradi. Javoblar vaqtincha keshlanadi. Sekin yoki tanilmagan serverlarni Developer Mode orqali toping. Rejim interfeys filtri sifatida ishlaydi.
- `monitor.go` tizimdagi ps va lsof natijalarini birlashtiradi. TCP LISTEN va lokal portga bog‘langan UDP soketlari hisobga olinadi. macOS huquqlari sabab boshqa foydalanuvchilarning portlari yoki kataloglari ko‘rinmasligi mumkin.
- `main.go` Host, sessiya tokeni va o‘zgartiruvchi so‘rovlar uchun Origin qiymatini tekshiradi. Ishga tushish havolasini ulashmang. Brauzer sahifasi yoki tokeniga kirgan shaxs sizning huquqlaringiz bilan so‘rov yuborishi mumkin.
- Har bir to‘xtatishdan avval server PID, UID, ishga tushgan vaqt, dastur nomi va soketlar bo‘yicha imzolangan identifikatorni yangi o‘lchov bilan solishtiradi. Bu PID qayta ishlatilishi xavfini kamaytiradi. Tekshirish va signal atomar emas. Boshqa foydalanuvchilar, root, Runmen va ayrim tizim jarayonlari himoyalangan. SIGKILL ishlatilmaydi.
- `web/model.js` filtrlash va tarixni, `web/ui.js` jadval va grafiklarni, `web/app.js` esa sessiya, taymerlar va amallarni boshqaradi. Lucide litsenziyasi LICENSE-lucide faylida.

<a id="build"></a>
## Manbadan yig‘ish

Go 1.22 yoki yangiroq versiyasi va zip kerak. Linux’da Universal paket uchun Python 3 ham kerak. macOS’da build.sh mahalliy ad hoc imzo uchun codesign ishlatadi.

```sh
git clone https://github.com/Mirkomol/runmen.git
cd runmen
go test ./...
go vet ./...
./build.sh
open dist/universal/Runmen.app
```

Tezkor ishga tushirish uchun `go run .` buyrug‘i yetarli. `RUNMEN_HEADLESS=1 go run .` havolani terminalga chiqaradi. Linux’da sinash uchun lsof va procps kerak.

## Tekshiruv

Go testlariga qo‘shimcha ravishda Node.js 22.12+ bilan `node --test tests/*.mjs` buyrug‘ini ishlating. Paketlarni yig‘ib bo‘lgach, `python3 tests/packages.py` arxivlar, versiya, resurslar va protsessor turlarini tekshiradi hamda SHA-256 ro‘yxatini yaratadi.
