# Consist

Личная операционная система на каждый день: задачи, привычки, спорт, рост. Всё хранится на телефоне, интернет не нужен.

Стек: Flutter, Riverpod, SQLite (sqflite). APK собирается в облаке через GitHub Actions.

## Как получить APK

1. Загрузить этот проект в репозиторий GitHub (ветка `main`).
2. Один раз сохранить ключ подписи (см. ниже), иначе обновления поверх старой версии не установятся.
3. Открыть вкладку **Actions**, выбрать **Build APK**, при необходимости нажать **Run workflow**.
4. После зелёной галочки открыть запуск и скачать файл **consist-apk** внизу страницы (Artifacts). Внутри `app-release.apk`.
5. Перенести APK на телефон и установить (разрешить установку из этого источника).

## Ключ подписи (один раз)

В терминале Codespace:

    keytool -genkey -v -keystore debug.keystore -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
    base64 -w0 debug.keystore

Скопировать длинную строку и сохранить в GitHub: Settings → Secrets and variables → Actions → New repository secret. Имя: `DEBUG_KEYSTORE_B64`. Файл `debug.keystore` сохранить у себя в надёжном месте и не коммитить.

## Фазы

См. `PROGRESS.md`.
