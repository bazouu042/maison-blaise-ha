#!/bin/sh
# Etat du RAID md0 -> Home Assistant (cree les entites via API)
# v4 (02/12/2026) : compatible conteneur Docker (POSIX sh/busybox, fallback RAID_MOUNT si /dev/md0 absent de /proc/mounts)
TOKEN=$(cat /DATA/.ha-token 2>/dev/null)
[ -z "$TOKEN" ] && exit 0
HA="${HA_URL:-http://192.168.1.187:8123}"
MD=$(cat /proc/mdstat 2>/dev/null)
ETAT=$(echo "$MD" | grep -oE '\[[U_]+\]' | head -n 1)
[ -z "$ETAT" ] && ETAT="[?]"
if echo "$ETAT" | grep -q '_'; then SANTE=off; else SANTE=on; fi
MNT=$(awk '$1=="/dev/md0"{print $2; exit}' /proc/mounts 2>/dev/null)
if [ -z "$MNT" ]; then MNT="${RAID_MOUNT:-/DATA/raid}"; fi
L=0
P=0
if df "$MNT" >/dev/null 2>&1; then
  KB=$(df -k "$MNT" 2>/dev/null | tail -n 1 | awk '{print $4}')
  case "$KB" in ''|*[!0-9]*) KB=0;; esac
  L=$((KB / 1048576))
  P=$(df -P "$MNT" 2>/dev/null | tail -n 1 | awk '{print $5}' | tr -dc '0-9')
else
  MNT=""
fi
[ -z "$L" ] && L=0
[ -z "$P" ] && P=0
post() { curl -s -m 10 -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "$2" "$HA/api/states/$1" >/dev/null 2>&1; }
post binary_sensor.raid_md0_sante "{\"state\":\"$SANTE\",\"attributes\":{\"friendly_name\":\"Raid md0 sain\",\"icon\":\"mdi:nas\",\"point_montage\":\"$MNT\",\"disques\":\"$ETAT\"}}"
post sensor.raid_md0_disques "{\"state\":\"$ETAT\",\"attributes\":{\"friendly_name\":\"Raid md0 disques\",\"icon\":\"mdi:harddisk\"}}"
post sensor.stockage_raid_libre "{\"state\":\"$L\",\"attributes\":{\"friendly_name\":\"Stockage raid libre\",\"unit_of_measurement\":\"Go\",\"state_class\":\"measurement\",\"icon\":\"mdi:harddisk-plus\",\"point_montage\":\"$MNT\"}}"
post sensor.stockage_raid_utilisation "{\"state\":\"$P\",\"attributes\":{\"friendly_name\":\"Stockage raid utilise\",\"unit_of_measurement\":\"%\",\"state_class\":\"measurement\",\"icon\":\"mdi:chart-donut\",\"point_montage\":\"$MNT\"}}"
