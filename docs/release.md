## Runmen 1.3.0 · macOS

**[Universal ZIP yuklab olish · Apple Silicon va Intel](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-universal.zip)**

**Resurslar** bo‘limida CPU, GPU va RAM yukini kuzating. Grafiklar oxirgi 1, 5 yoki 15 daqiqani ko‘rsatadi. 5 soniyalik interval standart, tezroq kuzatish uchun 2 soniyani tanlang.

- **CPU** barcha yadrolarning o‘rtacha bandligi. Birinchi qiymat uchun ikki o‘lchov kerak.
- **GPU** drayver ko‘rsatgan bandlik. Bir nechta grafik protsessor bo‘lsa, eng yuqori qiymat chiqadi. Ma’lumot berilmasa, chiziq o‘rnida izoh ko‘rsatiladi.
- **RAM** band xotiraning taxminiy ulushi va hajmi. macOS Activity Monitor bilan kichik farqlar bo‘lishi mumkin.
- **Runmen sarfi** xizmatning bir yadroga nisbatan CPU sarfi va rezident xotirasi. Brauzer xarajati alohida.

Resurslar oynasida portlar kuzatuvi to‘xtaydi. Bu vaqtdagi qisqa port o‘zgarishlari tarixga tushmasligi mumkin. Boshqa bo‘limlar ochilganda resurslarni o‘lchash to‘xtaydi. Grafiklar sahifa xotirasida saqlanadi.

**Oldingi versiyadan yangilash** — eski Runmen oynasidagi chiqish tugmasini bosing. Yangi ZIP faylni ochib, Applications ichidagi Runmen.app o‘rniga ko‘chiring.

Serverlarni aniqlash uchun Runmen mahalliy manzillarga HEAD so‘rovi yuboradi. Sekin yoki tanilmagan serverlarni Developer Mode orqali toping.

| Mac | Paket |
| --- | --- |
| Barcha qo‘llab-quvvatlanadigan Mac’lar | [Universal](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-universal.zip) |
| Apple M seriyasi | [Apple Silicon · arm64](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-arm64.zip) |
| Intel Core yoki Xeon | [Intel · amd64](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/Runmen-amd64.zip) |

**O‘rnatish** — ZIP faylni oching, Runmen.app’ni Applications papkasiga ko‘chiring va ishga tushiring. Dashboard standart brauzerda ochiladi. GitHub’dagi “Source code” arxivlari dasturchilar uchun.

**Download for Mac** — Choose Universal for either chip. Open Resurslar to monitor CPU, GPU (when supported), RAM and Runmen itself. Unzip, move Runmen.app to Applications and open it. The dashboard opens in your default browser. Runmen starts in localhost-only view. Switch on Developer Mode for all visible ports and processes. Interface language is Uzbek.

**Compatibility** — macOS 13+ recommended. Cross-built on Linux. Both Mach-O architectures were checked, but launch on macOS has not yet been tested. No Developer ID signature or Apple notarization. Gatekeeper may block launch. [Install guide and source build](https://github.com/Mirkomol/runmen#ornatish).

**Eslatma** — macOS’da ishga tushirish hali sinalmagan. Apple Developer ID imzosi va notarizatsiya yo‘q. Gatekeeper ilovani bloklashi mumkin.

[SHA-256 checksums](https://raw.githubusercontent.com/Mirkomol/runmen/downloads-v1.3.0/SHA256SUMS.txt)
