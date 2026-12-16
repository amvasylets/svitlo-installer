// Тест перевірки самооновлення — тим самим кодом, що на платі. Аргументи: ota.txt svitlo.bin [відкритий ключ.pem]
#include <cassert>
#include <fstream>
#include <iostream>
#include <iterator>
#include <string>
#include <mbedtls/version.h>
#include <mbedtls/sha256.h>
#if MBEDTLS_VERSION_MAJOR < 3                 // на платі mbedTLS 3; у старішій та сама функція зветься інакше
#define mbedtls_sha256 mbedtls_sha256_ret
#endif
#include "../source/Svitlo_ESP32C3/ota_check.h"
static std::string rd(const char *f) { std::ifstream i(f, std::ios::binary); assert(i); return {std::istreambuf_iterator<char>(i), {}}; }
#define OK(c) do { if (!(c)) { std::cerr << "ПРОВАЛ: " #c "\n"; return 1; } } while (0)
int main(int n, char **a) {
  std::string txt = rd(a[1]), bin = rd(a[2]), pub = n > 3 ? rd(a[3]) : OTA_PUBKEY;
  OtaInfo o, t;
  OK(otaParse(txt.c_str(), o)); OK(otaSigned(o, pub.c_str())); OK(o.size == bin.size());
  unsigned char h[32]; char sha[65];
  mbedtls_sha256((const unsigned char *)bin.data(), bin.size(), h, 0); toHex(h, 32, sha); OK(std::string(sha) == o.sha);
  t = o; strcpy(t.ver, "9.9.9"); OK(!otaSigned(t, pub.c_str()));                       // підмінена версія
  t = o; t.size++; OK(!otaSigned(t, pub.c_str()));
  t = o; t.sha[0] = t.sha[0] == 'a' ? 'b' : 'a'; OK(!otaSigned(t, pub.c_str()));       // підмінена прошивка
  t = o; t.sig[20] = t.sig[20] == 'a' ? 'b' : 'a'; OK(!otaSigned(t, pub.c_str()));
  t = o; t.sig[0] = 0; OK(!otaSigned(t, pub.c_str()));
  if (n > 3) OK(!otaSigned(o));                                                        // підпис чужим ключем
  OK(!otaParse("", t)); OK(!otaParse("<html>404</html>", t)); OK(!otaParse("2.2.0\n100\nabc\nff\n", t)); OK(!otaParse((txt.substr(0, 40)).c_str(), t));
  OK(otaNewer("2.2.1", "2.2.0")); OK(otaNewer("2.10.0", "2.9.9")); OK(otaNewer("3.0", "2.9.9"));
  OK(!otaNewer("2.2.0", "2.2.0")); OK(!otaNewer("2.1.2", "2.2.0")); OK(!otaNewer("", "2.2.0"));
  std::cout << "УСЕ ПРОЙДЕНО (" << o.ver << ")\n";
}
