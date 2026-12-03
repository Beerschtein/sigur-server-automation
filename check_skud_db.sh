#!/usr/bin/env bash
#
# Обслуживание баз MariaDB (СКУД Sigur): проверка/восстановление,
# опционально — оптимизация таблиц (флаг --optimize).
# Запускается по cron от root.
#
set -uo pipefail

CONFIG_FILE="/etc/sigur-automation/mariadb.cnf"
DATABASES=(TC-DB-MAIN TC-DB-LOG AUTH EVENTS NOTIFICATION VISITREQUEST)
LOGFILE="/var/log/sigur-db-maintenance.log"
LOCKFILE="/run/lock/sigur-db-maintenance.lock"

# Оптимизация - только по явному запросу: она блокирует таблицы
# и на живой БД под нагрузкой нежелательна
DO_OPTIMIZE=0
[[ "${1:-}" == "--optimize" ]] && DO_OPTIMIZE=1

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOGFILE"
}

# Защита от параллельного запуска
exec 9>"$LOCKFILE"
flock -n 9 || { log "ОШИБКА: скрипт уже запущен"; exit 1; }

if [[ ! -r "$CONFIG_FILE" ]]; then
    log "ОШИБКА: не найден или нечитаем файл конфигурации: $CONFIG_FILE"
    exit 1
fi

START_TIME=$(date '+%Y-%m-%d %H:%M:%S')
log "======================================="
log "Запуск обслуживания БД"

FAILED=0

# 1. Проверка и восстановление каждой базы отдельно
for DB in "${DATABASES[@]}"; do
    log "--- Проверка и восстановление базы: $DB"
    if mariadb-check --defaults-extra-file="$CONFIG_FILE" \
            --auto-repair \
            --databases "$DB" >>"$LOGFILE" 2>&1; then
        log "База $DB: проверка успешно завершена"
    else
        log "ВНИМАНИЕ! База $DB: обнаружены проблемы (см. выше)"
        FAILED=1
    fi
done

# 2. Оптимизация (только с флагом --optimize)
if [[ $DO_OPTIMIZE -eq 1 ]]; then
    log "--- Оптимизация всех баз данных"
    for DB in "${DATABASES[@]}"; do
        log "Оптимизация базы: $DB"
        if mariadb-check --defaults-extra-file="$CONFIG_FILE" \
                --optimize \
                --databases "$DB" >>"$LOGFILE" 2>&1; then
            log "База $DB: оптимизация завершена"
        else
            log "ВНИМАНИЕ! База $DB: ошибка оптимизации (см. выше)"
            FAILED=1
        fi
    done
fi

END_TIME=$(date '+%Y-%m-%d %H:%M:%S')
log "Обслуживание завершено: $END_TIME"
log "======================================="

exit "$FAILED"
