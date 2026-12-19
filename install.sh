#!/usr/bin/env bash
# NiceRice for CachyOS. Run as the user who will log into Umbriel.
set -euo pipefail

usage() {
    cat <<'HELP'
NiceRice для CachyOS
  bash install.sh                 Проверить зависимости и предложить установку
  bash install.sh --check         Проверить пакеты и показать изменения без записи
  bash install.sh --doctor        Проверить конфиг и открытый рабочий стол без изменений
  bash install.sh --repair        Восстановить файлы и запустить NiceRice в текущем Umbriel
  bash install.sh --yes           Применить настройки, только если пакеты уже есть
  bash install.sh --restore ПУТЬ  Откатить один снимок настроек
  bash install.sh --help          Показать справку
HELP
}

die() { printf '%s\n' "$*" >&2; exit 1; }

mode=ask
case "$#:${1:-}" in
    0:) ;;
    1:--help|1:-h) usage; exit 0 ;;
    1:--check) mode=check ;;
    1:--doctor) mode=doctor ;;
    1:--repair) mode=repair ;;
    1:--yes) mode=yes ;;
    2:--restore) mode=restore ;;
    *) usage >&2; exit 2 ;;
esac
(( EUID != 0 )) || die "Запусти установщик от своего пользователя, без sudo."
umask 077
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
[[ -r "$here/install.py" && -f "$here/assets/dusk.svg" ]] || die "Распакуй весь архив NiceRice в одну папку."
export PYTHONDONTWRITEBYTECODE=1

for name in XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME; do
    if [[ -z "${!name:-}" ]]; then
        unset "$name"
    elif [[ ${!name} != /* ]]; then
        die "$name должен содержать абсолютный путь. Исправь его или убери из окружения."
    fi
done

confirm() {
    local reply
    read -r -p "$1 [y/N] " reply || return 1
    [[ "$reply" =~ ^([Yy]|[Yy][Ee][Ss]|[Дд]|[Дд][Аа])$ ]]
}

reload_units() {
    # Never switch sessions, launch a second panel or restart running apps.
    if [[ -S "${XDG_RUNTIME_DIR:-/run/user/$UID}/bus" ]]; then
        systemctl --user daemon-reload || printf '%s\n' 'Обнови службы при следующем входе в сеанс.' >&2
    fi
}

if [[ $mode == restore ]]; then
    /usr/bin/python3 -B "$here/install.py" restore "$2"
    reload_units
    printf '%s\n' 'Откат завершён. Пакеты остались на месте.'
    exit 0
fi
if [[ $mode == doctor ]]; then
    exec /usr/bin/python3 -B "$here/install.py" --doctor
fi

command -v pacman >/dev/null || die "Нужна система с pacman. Эта сборка рассчитана на CachyOS."
# Keep package names and minimum versions in one place. pacman -T never writes.
packages=(
    'umbriel>=1.1' xdg-desktop-portal-umbriel xdg-desktop-portal-gtk xorg-xwayland
    'waybar>=0.16' 'quickshell>=0.3.2' 'gtklock>=5' swayidle 'awww>=0.12.1'
    'matugen>=4' imagemagick librsvg 'python>=3.11' python-gobject
    xdg-user-dirs xdg-utils xkeyboard-config libxkbcommon glib2
    qt6ct qt6-imageformats qt6-svg adwaita-fonts breeze-icons
    kitty fastfetch fish btop cava playerctl wireplumber
    grim slurp wl-clipboard libnotify gtk3 pkgconf gcc
)
missing=()
check_packages() {
    local result status=0 item
    missing=()
    result=$(LC_ALL=C pacman -T "${packages[@]}") || status=$?
    if (( status != 0 )); then
        [[ $status == 127 && -n "$result" ]] || die "Не удалось проверить зависимости через pacman -T."
        while IFS= read -r item; do
            [[ "$item" =~ ^[a-z0-9][a-z0-9+.-]*(\>=[0-9.]+)?$ ]] || die "Неожиданный ответ pacman."
            missing+=("${item%%>*}")
        done <<< "$result"
    fi
    if pacman -Qq noctalia-qs >/dev/null 2>&1; then
        die "Обнаружен noctalia-qs. Нужен обычный quickshell из репозитория. Установщик не заменяет конфликтующие пакеты."
    fi
}

check_packages
if (( ${#missing[@]} )); then
    printf 'Нужно установить или обновить %s пакетов. Команда обновит и систему.\n' "${#missing[@]}"
    printf 'sudo pacman -Syu --needed'
    printf ' %s' "${missing[@]}"
    printf '\n'
    [[ $mode == ask && -t 0 ]] || exit 3
    confirm 'Запустить эту команду?' || exit 3
    command -v sudo >/dev/null || die "Выполни указанную команду через свой менеджер привилегий и повтори запуск."
    sudo pacman -Syu --needed "${missing[@]}"
    check_packages
    (( ${#missing[@]} == 0 )) || die "Остались недостающие зависимости. Выполни bash install.sh --check."
fi

[[ "$(pacman -Qoq /usr/bin/qs)" == quickshell ]] || die "Нужен /usr/bin/qs из обычного пакета quickshell."
LC_ALL=C grep -aqF 'umbriel/workspaces' /usr/bin/waybar || die "В этой сборке Waybar нет модуля umbriel/workspaces."
for cmd in start-umbriel umbriel qs waybar gtklock awww awww-daemon matugen magick rsvg-convert python3 xkbcli; do
    command -v "$cmd" >/dev/null || die "Команда $cmd недоступна. Проверь установку пакетов и PATH."
done
/usr/bin/python3 -B -c 'from gi.repository import GioUnix' || die "Проверь пакет python-gobject."
for pkg in pipewire-pulse networkmanager bluez; do
    pacman -Qq "$pkg" >/dev/null 2>&1 || printf 'Дополнительная интеграция недоступна без %s.\n' "$pkg"
done

printf '%s\n' 'Зависимости проверены.'
if [[ $mode == check ]]; then
    exec /usr/bin/python3 -B "$here/install.py" --check
fi
deploy=yes
if [[ $mode == ask || $mode == repair ]]; then
    changes=$(/usr/bin/python3 -B "$here/install.py" --check)
    if [[ $changes == 'Уже актуально' ]]; then
        printf '%s\n' "$changes"
        deploy=no
    else
        printf 'Будут созданы или обновлены файлы в домашней папке (%s).\n' "$(wc -l <<< "$changes")"
        printf '%s\n' 'Umbriel, Waybar, Quickshell, gtklock, Kitty, Fish, Fastfetch, btop, GTK, Qt и службы NiceRice.' \
            'Полный список доступен через bash install.sh --check.'
        [[ -t 0 ]] || die "Для подтверждения нужен терминал. С готовыми пакетами доступен --yes."
        if ! confirm 'Сохранить резервную копию и применить настройки NiceRice?'; then
            printf '%s\n' 'Настройки NiceRice не применены. Для установки повтори bash install.sh и ответь y.'
            exit 0
        fi
    fi
fi

if [[ $deploy == yes ]]; then
    /usr/bin/python3 -B "$here/install.py"
fi
reload_units
if [[ $mode == repair && -n ${WAYLAND_DISPLAY:-} ]]; then
    /usr/bin/python3 -B "$here/install.py" --activate
    printf '%s\n' 'NiceRice запущен. Перезаходить в сеанс не нужно.'
else
    /usr/bin/python3 -B "$here/install.py" --verify
    printf '%s\n' 'Файлы проверены. При следующем входе выбери сеанс Umbriel.' \
        'В уже открытом Umbriel можно выполнить bash install.sh --repair.'
fi
printf '%s\n' 'Win + I   Настройки   ·   Win + Space   Поиск'
