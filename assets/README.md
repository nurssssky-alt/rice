# Значки NiceRice

## Lucide

Набор [Lucide](https://lucide.dev/guide/static) содержит 41 значок из шрифта
`lucide-static` версии 1.94.0 и пять SVG для трея. Шрифт NiceRice Lucide
использует диапазон U+F5200…U+F5228. У SVG изменены цвет и размер.
[Лицензии ISC и MIT](lucide/LICENSE) включены в репозиторий.

Готовый шрифт и SVG лежат в [lucide/](lucide/). Для пересборки нужны
Python, fontTools и [исходный архив](https://registry.npmjs.org/lucide-static/-/lucide-static-1.94.0.tgz).
Скрипт проверяет SHA-256 архива перед чтением.

```sh
python assets/lucide.py /path/to/lucide-static-1.94.0.tgz
```

## Solar

[Иконки Solar](https://github.com/480-Design/Solar-Icon-Set) создал Damir Tuarshe
(480 Design). Лицензия [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Источник контуров — [набор Solar в Iconify](https://github.com/iconify/icon-sets/blob/master/json/solar.json).

Для Waybar и Quickshell отобран 41 значок. Контуры преобразованы в TrueType,
включая пересчёт направления внутренних границ и перевод кривых в квадратичные.
Для пяти значков трея сохранены SVG с изменёнными цветом и размером.
Шрифт использует отдельный диапазон U+F5000…U+F5028.

Для обычной установки готовые ресурсы уже лежат в репозитории. Чтобы изменить
набор, отредактируй `ICONS` в [solar.py](solar.py) и запусти скрипт с Python
и fontTools, передав путь к файлу `solar.json` из Iconify.

```sh
python assets/solar.py /path/to/icon-sets/json/solar.json
```

SHA-256 исходных данных этой версии равен
`5d1d1fa9b92855d6f632bb6d63158cd9aed41754c3c00e9b7f3fe2a2ecf65e7b`.
