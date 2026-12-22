# Runmen

Mac’da qaysi jarayon portni band qilganini topish va kerak bo‘lsa uni tasdiq bilan to‘xtatish uchun mahalliy dashboard.

## O‘rnatish

1. Apple menyusidan **About This Mac** oynasini oching. Apple M seriyasi uchun `Runmen-arm64.zip`, Intel uchun `Runmen-amd64.zip` paketini tanlang.
2. ZIP arxivini oching. **Runmen.app** faylini **Applications** papkasiga ko‘chiring va ishga tushiring.
3. Dashboard standart brauzerda ochiladi. Terminal yoki administrator huquqi kerak emas.

Tavsiya etilgan tizim macOS 13 yoki yangiroq. Paketlarda Apple Developer ID imzosi va notarizatsiya yo‘q. Gatekeeper ochishga ruxsat bermasa, manbani tekshirib, quyidagi buyruqlar bilan Mac’da mahalliy nusxa yig‘ishingiz mumkin.

## Foydalanish

- **Portlar** jadvalida `/` tugmasi bilan qidiruvga o‘ting. Port, IP, PID, jarayon yoki ish papkasini yozing. TCP va UDP filtrlari yordamida ro‘yxatni qisqartiring.
- **Localhost** faqat loopback manzillarini bildiradi. `*` barcha interfeyslarga bog‘langan soket. Amaldagi tarmoq ruxsatlari xavfsizlik devoriga ham bog‘liq. Bitta port bir nechta satrda chiqishi mumkin.
- Nusxalash va ochish tugmalari TCP uchun HTTP manzilini taklif qiladi. 443 va 8443 uchun HTTPS ishlatiladi. Runmen protokolni tekshirish uchun serverlarga avtomatik ulanmaydi.
- **Jarayonlar** bo‘limida CPU, rezident xotira va portlar ko‘rinadi. Ustun sarlavhasini bosib saralang.
- Qizil kvadratni bossangiz, PID, boshlanish vaqti, mavjud bo‘lsa ish papkasi va barcha ko‘rinayotgan portlar ko‘rsatiladi. **To‘xtatish** butun jarayonga SIGTERM yuboradi. Dastur signalni e’tiborsiz qoldirishi yoki qayta ishga tushishi mumkin. Port bo‘shaganini jadvalda tekshiring.
- **Portlar tarixi** oxirgi 500 o‘zgarishni sahifa xotirasida saqlaydi. Har 5 soniyalik ikki o‘lchov orasidagi qisqa hodisalar, pauza va brauzer fon rejimida ayrim o‘zgarishlar ko‘rinmasligi mumkin. Grafiklar oxirgi 40 o‘lchovni ko‘rsatadi.
- Yuqori o‘ngdagi chiqish tugmasi Runmen’ni yopadi. Sahifa yopilsa, taxminan 10 daqiqa so‘rovsiz qolgach xizmat o‘zi o‘chadi.

## Arxitektura va xavfsizlik

Go serveri faqat `127.0.0.1` da tasodifiy port tinglaydi. HTML, CSS, JavaScript va Lucide ikonkalari bajariladigan fayl ichida. Telemetriya va tashqi servislar yo‘q. Runmen o‘z portini ham ko‘rsatadi.

- `monitor.go` tizimdagi ps va lsof natijalarini birlashtiradi. TCP LISTEN va lokal portga bog‘langan UDP soketlari hisobga olinadi. macOS huquqlari sabab boshqa foydalanuvchilarning portlari yoki kataloglari ko‘rinmasligi mumkin.
- `main.go` Host, sessiya tokeni va o‘zgartiruvchi so‘rovlar uchun Origin qiymatini tekshiradi. Ishga tushish havolasini ulashmang. Brauzer sahifasi yoki tokeniga kirgan shaxs sizning huquqlaringiz bilan so‘rov yuborishi mumkin.
- Har bir to‘xtatishdan avval server PID, UID, ishga tushgan vaqt, dastur nomi va soketlar bo‘yicha imzolangan identifikatorni yangi o‘lchov bilan solishtiradi. Bu PID qayta ishlatilishi xavfini kamaytiradi. Tekshirish va signal atomar emas. Boshqa foydalanuvchilar, root, Runmen va ayrim tizim jarayonlari himoyalangan. SIGKILL ishlatilmaydi.
- `web/` interfeys, filtrlash, grafiklar, tasdiqlash va sessiya tarixini boshqaradi. Lucide litsenziyasi LICENSE-lucide faylida.

## Manbadan yig‘ish

Go 1.22 yoki yangiroq versiyasi va zip kerak. macOS’da build.sh mahalliy ad hoc imzo uchun codesign ishlatadi.

```sh
git clone https://github.com/Mirkomol/runmen.git
cd runmen
go test ./...
go vet ./...
./build.sh
open "dist/$(go env GOARCH)/Runmen.app"
```

Tezkor ishga tushirish uchun `go run .` buyrug‘i yetarli. `RUNMEN_HEADLESS=1 go run .` havolani terminalga chiqaradi. Linux’da sinash uchun lsof va procps kerak.
