# sigur-automation

Набор bash-скриптов для автоматизации сопровождения парка серверов
СКУД Sigur (Ubuntu 24.04, MariaDB).

## Состав

| Скрипт | Назначение |
|---|---|
| `backup-mariadb.sh` | Резервное копирование БД MariaDB со сжатием, проверкой целостности архива (`gzip -t`) и ротацией старых копий |
| `check_skud_db.sh` | Проверка и восстановление баз (`mariadb-check --auto-repair`), опциональная оптимизация (`--optimize`) |
| `auto-update.sh` | Обновление пакетов через `apt-get` без интерактивных вопросов; перезагрузка только если она требуется (`/var/run/reboot-required`) |
| `setup-permissions.sh` | Первичная установка прав на скрипты и конфиг |
| `crontab.txt` | Пример расписания cron |

## Требования

- Ubuntu 22.04 / 24.04
- MariaDB (`mariadb-check`, `mysqldump`)
- bash 4.x+

## Установка

1. Разместите скрипты в `/usr/local/bin/` (или запустите `setup-permissions.sh` в папке, куда скачали файлы скрипатов).
2. Создайте конфиг с учётными данными:

```bash
sudo mkdir -p /etc/sigur-automation
sudo cp mariadb.cnf.example /etc/sigur-automation/mariadb.cnf
sudo nano /etc/sigur-automation/mariadb.cnf   # впишите реальный пароль
sudo chmod 600 /etc/sigur-automation/mariadb.cnf
sudo chown root:root /etc/sigur-automation/mariadb.cnf
```

3. Добавьте расписание: `sudo crontab -e` — содержимое `crontab.txt`.

## Замечания по безопасности

- Учётные данные БД хранятся в отдельном конфиг-файле с правами `600`,
  а не внутри скриптов: пароль не попадает в вывод `ps aux`
  и в историю Git.
- Все скрипты имеют права `700` (доступ только у root).
- Параллельный запуск исключён через `flock`.

## Что применено

- `set -euo pipefail` — скрипт останавливается при любой ошибке,
  включая ошибки внутри пайпов (важно для проверки дампа).
- Проверка целостности архива `gzip -t` после создания бэкапа.
- `flock` — защита от параллельного запуска при сбоях cron.
- Условная перезагрузка по флагу `reboot-required` вместо слепой
  перезагрузки по расписанию.
