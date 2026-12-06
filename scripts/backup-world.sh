#!/usr/bin/env bash
set -euo pipefail

# Para o servidor durante a copia pra o map.sqlite nao sair inconsistente.
# Inclui mods/ porque parte dos mods proprios so existe na VPS.
# Rode pelo cron da VPS, ex.: 0 5 * * * /root/mineleo/scripts/backup-world.sh
cd "$(dirname "$0")/.."

BACKUP_DIR="${BACKUP_DIR:-/root/mineleo-backups}"
# Quantos backups manter (os mais novos). Cada um tem ~1 GB e o disco ja
# lotou guardando por idade.
KEEP="${KEEP:-2}"
FILE="$BACKUP_DIR/mineleo-$(date +%Y%m%d-%H%M%S).tar.gz"

mkdir -p "$BACKUP_DIR"

# Se o tar falhar no meio (ex.: disco cheio), apaga o arquivo pela metade
# (senao ele contaria como um dos backups mantidos) e religa o servidor.
trap 'rm -f "$FILE"; docker compose start' EXIT
docker compose stop -t 180
tar -czf "$FILE" world mods minetest.conf
trap - EXIT
docker compose start

# Apaga so depois do novo pronto, para nunca ficar sem backup.
ls -1t "$BACKUP_DIR"/mineleo-*.tar.gz | tail -n +"$((KEEP + 1))" | xargs -r rm -f --
echo "Backup salvo em $FILE"
