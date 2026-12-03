#!/usr/bin/env bash
#
# Резервное копирование баз MariaDB (СКУД Sigur) со сжатием,
# проверкой целостности архива и ротацией старых копий.
# Запускается по cron от root.
#
set -euo pipefail

BACKUP_DIR="/backup/mariadb"
RETENTION_DAYS=10
CONFIG_FILE="/etc/sigur-automation/mariadb.cnf"
DATABASES=(TC-DB-MAIN TC-DB-LOG AUTH EVENTS NOTIFICATION VISITREQUEST)
LOG_FILE="/var/log/sigur-backup.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# Защита от параллельного запуска
exec 9>/run/lock/sigur-backup.lock
flock -n 9 || { log "ОШИБКА: скрипт уже запущен"; exit 1; }

if [[ ! -r "$CONFIG_FILE" ]]; then
    log "ОШИБКА: не найден или нечитаем файл конфигурации: $CONFIG_FILE"
    exit 1
fi

mkdir -p "$BACKUP_DIR"

STAMP=$(date +%F_%H-%M-%S)
OUT="$BACKUP_DIR/sigur_${STAMP}.sql.gz"

log "Начинаю создание дампа: $OUT"

# pipefail гарантирует: если упал mysqldump — упадёт и весь пайп,
# даже если gzip отработал нормально
if mysqldump --defaults-extra-file="$CONFIG_FILE" \
        --databases "${DATABASES[@]}" \
        --single-transaction \
        --routines \
        --events \
        --triggers 2>>"$LOG_FILE" | gzip -c > "$OUT"; then

    if gzip -t "$OUT" 2>>"$LOG_FILE"; then
        SIZE=$(du -h "$OUT" | cut -f1)
        log "Бэкап успешно создан: $OUT ($SIZE)"
    else
        log "ОШИБКА: архив повреждён, удаляю: $OUT"
        rm -f "$OUT"
        exit 1
    fi
else
    log "ОШИБКА: mysqldump завершился с ошибкой, дамп неполный: $OUT"
    rm -f "$OUT"
    exit 1
fi

# Ротация: удаляем копии старше RETENTION_DAYS дней
find "$BACKUP_DIR" -name "sigur_*.sql.gz" -mtime +"$RETENTION_DAYS" -delete

log "Ротация выполнена. Готово."
