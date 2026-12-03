#!/usr/bin/env bash
#
# Установка скриптов автоматизации Sigur: копирование в /usr/local/bin
# и /etc/sigur-automation с нужными правами.
# Скрипт можно запускать из любого каталога — он сам находит файлы
# рядом с собой.
# Запуск: sudo ./setup-permissions.sh
#
set -euo pipefail

# Каталог, в котором лежит этот скрипт и остальные файлы
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

INSTALL_DIR="/usr/local/bin"
CONF_DIR="/etc/sigur-automation"

SCRIPTS=(backup-mariadb.sh check_skud_db.sh auto-update.sh)
CONFIG_SRC="mariadb.cnf.example"

# --- Проверка наличия файлов, ДО любых действий ---
MISSING=0
for f in "${SCRIPTS[@]}" "$CONFIG_SRC"; do
    if [[ ! -f "$SCRIPT_DIR/$f" ]]; then
        echo "ОШИБКА: не найден файл: $SCRIPT_DIR/$f" >&2
        MISSING=1
    fi
done
if [[ $MISSING -eq 1 ]]; then
    echo "" >&2
    echo "Запустите скрипт из каталога, где лежат все файлы проекта," >&2
    echo "например: sudo bash /home/user/Downloads/setup-permissions.sh" >&2
    exit 1
fi

# --- Каталоги ---
install -d -o root -g root -m 755 "$CONF_DIR"
install -d -o root -g root -m 700 /backup/mariadb

# --- Скрипты: только root может читать и запускать (700) ---
for f in "${SCRIPTS[@]}"; do
    install -o root -g root -m 700 "$SCRIPT_DIR/$f" "$INSTALL_DIR/$f"
done

# --- Конфиг с учётными данными: строго 600 ---
# Осторожно: если конфиг уже существует и в него вписан реальный пароль,
# строка ниже ПЕРЕЗАПИШЕТ его шаблоном. В первый раз это нужно,
# при повторных запусках раскомментируйте удаление строки или пропустите её.
install -o root -g root -m 600 "$SCRIPT_DIR/$CONFIG_SRC" "$CONF_DIR/mariadb.cnf"

echo ""
echo "Установка завершена. Проверка:"
for f in "${SCRIPTS[@]}"; do
    ls -l "$INSTALL_DIR/$f"
done
ls -l "$CONF_DIR/mariadb.cnf"

echo ""
echo "Дальнейшие шаги:"
echo "  1. Впишите реальный пароль БД: sudo nano $CONF_DIR/mariadb.cnf"
echo "  2. Проверьте, что пароль вписан: sudo cat $CONF_DIR/mariadb.cnf"
echo "  3. Настройте cron по образцу crontab.txt: sudo crontab -e"
