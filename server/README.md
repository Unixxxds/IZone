# Универсальный сервер IZona (для iPhone, Android, Web и Windows)

Пользователям на **любом устройстве** не нужно ничего устанавливать и настраивать кроме самого приложения (или просто открыть веб-ссылку в Safari / Chrome).

Внутри `docker-compose.yml` поднимаются 3 сервиса:
1. **torrserver** — последовательно скачивает куски из `.torrent`.
2. **stream-proxy** — добавляет CORS и на лету конвертирует через `ffmpeg` несовместимые форматы (`.mkv`, `.avi`, `AC3` и др.) в универсальный `MP4 (H.264 + AAC)` для iPhone Safari и браузеров; нативные `.mp4`/`.mov`/`.m3u8` отдаются напрямую с `Range`-перемоткой.
3. **caddy** — единая точка входа с автоматическим HTTPS (Let's Encrypt).

---

## 1. Запуск на своём сервере (VPS)

```bash
cd server
IZONA_DOMAIN=stream.yourdomain.com docker compose up -d --build
```

Локально (без домена, на порту 80):
```powershell
cd server
docker compose up -d --build
```

Проверка: `http://localhost/echo` (или `https://stream.yourdomain.com/echo`).

---

## 2. Сборка приложения для всех платформ

Когда адрес сервера вшит через `--dart-define=TORRSERVER_URL=...`, приложение скрывает технические настройки сервера — пользователи просто открывают `.torrent` и жмут «Смотреть»:

```powershell
# Веб-версия (iPhone Safari / любой браузер без установки приложения)
flutter build web --dart-define=TORRSERVER_URL=https://stream.yourdomain.com

# Android APK
flutter build apk --dart-define=TORRSERVER_URL=https://stream.yourdomain.com

# Windows
flutter build windows --dart-define=TORRSERVER_URL=https://stream.yourdomain.com
```
