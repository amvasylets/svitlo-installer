// Підписує нову прошивку, щоб плати 2.2+ поставили її самі. Запуск: node tools/sign.mjs
// Версію бере з FW_VER у прошивці; пише firmware/ota.txt, версію в manifest.json та index.html.
// Секретний ключ: ~/.svitlo-ota/ota_private.pem (або змінна OTA_KEY). НІКОЛИ не класти його в репозиторій.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import crypto from 'node:crypto';
process.chdir(path.join(import.meta.dirname, '..'));
const ver = fs.readFileSync('source/Svitlo_ESP32C3/Svitlo_ESP32C3.ino', 'utf8').match(/#define FW_VER\s+"([\d.]+)"/)[1];
const bin = fs.readFileSync('firmware/svitlo.bin');
if (!bin.includes(`"ver":"${ver}"`) && !bin.includes(`{"ver":"${ver}"`)) throw new Error(`firmware/svitlo.bin зібрано не з версії ${ver}`);
if (bin.length > 0x140000) throw new Error('прошивка завелика для плати: ' + bin.length);
const msg = `${ver}\n${bin.length}\n${crypto.createHash('sha256').update(bin).digest('hex')}\n`;
const key = fs.readFileSync(process.env.OTA_KEY || path.join(os.homedir(), '.svitlo-ota', 'ota_private.pem'));
fs.writeFileSync('firmware/ota.txt', msg + crypto.sign('sha256', Buffer.from(msg), key).toString('hex') + '\n');
const sub = (f, re) => fs.writeFileSync(f, fs.readFileSync(f, 'utf8').replace(re, `$1${ver}$2`));
sub('manifest.json', /("version": ")[\d.]+(")/); sub('index.html', /(<b id="ver">)[\d.]+(<\/b>)/);
console.log(`Підписано ${ver}, ${bin.length} байт`);
