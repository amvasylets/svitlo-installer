# 💡 Світло В Славутичі — веб-інсталятор прошивки для ESP32-C3 SuperMini

Сторінка, з якої плату можна прошити прямо з браузера (Chrome/Edge або Firefox 151+ на комп'ютері; Chrome на Android — через WebUSB і web-serial-polyfill, плата підключається до телефону через OTG), без Arduino IDE.
Працює на ESP Web Tools — так само, як інсталятор Світлобота.

## Як опублікувати на GitHub (один раз, ~5 хвилин)
1. Відкрийте github.com і увійдіть у свій акаунт.
2. Угорі праворуч «+» → **New repository** → Repository name: `svitlo-installer` → **Public** → **Create repository**.
3. На сторінці нового репозиторію натисніть посилання **uploading an existing file**.
4. Перетягніть у вікно все з цієї папки: `index.html`, `manifest.json`, `README.md` і папку `firmware` (саме папку, разом з 4 файлами всередині) → внизу **Commit changes**.
5. **Settings** → ліворуч **Pages** → Source: **Deploy from a branch** → Branch: **main**, папка **/ (root)** → **Save**.
6. Через 1–2 хвилини вгорі цієї сторінки з'явиться адреса: `https://ВАШ-ЛОГІН.github.io/svitlo-installer/` — це і є інсталятор.

## Як випустити нову прошивку
⚠️ З версії 2.2 плати ставлять нову прошивку **самі**, тому спершу перевірте її на одній платі (сторінка плати → «⬆️ Оновити прошивку»).
1. Змініть код і `FW_VER` у `source/Svitlo_ESP32C3/Svitlo_ESP32C3.ino`, надішліть в окрему гілку — GitHub Actions (`build`) збере `svitlo.bin` (розділ Artifacts).
2. Покладіть його в `firmware/svitlo.bin` і виконайте `node tools/sign.mjs` — підпише прошивку (`firmware/ota.txt`) і змінить версію в `manifest.json` та `index.html`.
3. Злийте в `main`. Плати 2.2+ оновляться протягом ~6,5 год. Не підписана або не новіша прошивка на плати не потрапить.

Секретний ключ підпису — файл `.svitlo-ota/ota_private.pem` у папці користувача на комп'ютері власника. **Зробіть його копію** (флешка) і нікому не давайте: без нього самооновлення не випустити, а з ним хто завгодно зможе перепрошити плати.

## Ключ плати (з версії 2.2)
Плата сама створює випадковий ключ і надсилає його з кожним пінгом (заголовок `X-Svitlo-Key`). Адмін-бот просить підтвердити; доти плата працює як звичайна. «Скинути» на платі ключ не стирає, повне стирання через USB (Erase device) — стирає, тоді бот попросить підтвердити новий.

## Що всередині
| Файл | Куди записується на плату |
|---|---|
| firmware/bootloader.bin | 0x0 — завантажувач |
| firmware/partitions.bin | 0x8000 — таблиця розділів |
| firmware/boot_app0.bin | 0xE000 — вибір робочої програми |
| firmware/svitlo.bin | 0x10000 — сама прошивка (цей самий файл — для оновлення по повітрю) |
| firmware/ota.txt | на плату не пишеться: версія, розмір, SHA-256 і підпис для самооновлення |

Налаштування плати (розділ NVS, 0x9000) інсталятор не чіпає, якщо не ставити галочку «Erase device».

## Вихідний код
`source/Svitlo_ESP32C3/Svitlo_ESP32C3.ino` і `ota_check.h` поруч — прошивка (той самий код, з якого зібрано `firmware/svitlo.bin`).
Збірка: GitHub Actions (`.github/workflows/build.yml`) або Arduino IDE, пакет «esp32 by Espressif» 3.2.0, плата **ESP32C3 Dev Module**, USB CDC On Boot: **Enabled**, Flash Mode: **DIO**, Partition Scheme: **Default 4MB with spiffs**.
