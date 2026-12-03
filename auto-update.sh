#!/usr/bin/env bash
#
# Обновление пакетов ОС (Ubuntu 24.04) без интерактивных вопросов.
# После обновления перезагружает сервер ТОЛЬКО если обновления
# этого требуют (наличие флага /var/run/reboot-required).
# Запускается по cron от root.
#
set -uo pipefail

export DEBIAN_FRONTEND=noninteractive
LOG_FILE="/var/log/sigur-auto-update.log"
LOCKFILE="/run/lock/sigur-auto-update.lock"
REBOOT_FLAG="/var/run/reboot-required"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# Защита от параллельного запуска
exec 9>"$LOCKFILE"
flock -n 9 || { log "ОШИБКА: скрипт уже запущен"; exit 1; }

log "Начинаю обновление..."

# apt-get стабильнее для скриптов, чем apt;
# force-confold — при конфликте конфигов оставляем текущую версию
apt-get update >>"$LOG_FILE" 2>&1 || { log "ОШИБКА: apt-get update завершился с ошибкой"; exit 1; }

apt-get upgrade -y \
    -o Dpkg::Options::="--force-confold" >>"$LOG_FILE" 2>&1 || \
    { log "ОШИБКА: apt-get upgrade завершился с ошибкой"; exit 1; }

apt-get autoremove -y >>"$LOG_FILE" 2>&1
apt-get autoclean   >>"$LOG_FILE" 2>&1

log "Обновление пакетов завершено"

# Перезагрузка только если она требуется
if [[ -f "$REBOOT_FLAG" ]]; then
    log "Требуется перезагрузка (обновлено ядро или системные компоненты). Перезагружаю..."
    if systemctl reboot; then
        log "Команда перезагрузки отправлена"
    else
        log "ОШИБКА: не удалось отправить команду перезагрузки"
        exit 1
    fi
else
    log "Перезагрузка не требуется"
fi

log "Готово."
