#!/bin/sh
# Etat du RAID md0 -> Home Assistant (cree les entites via API)
# v4.1 (02/12/2026) : calcul Go/%% via df -P uniquement (df -k variable selon busybox/GNU) + attribut raw_df de diagnostic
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
ROW=""
if df "$MNT" >/dev/null 2>&1; then
  ROW=$(df -P "$MNT" 2>/dev/null | tail -n 1)
  KB=$(echo "$ROW" | awk '{print $4}' | tr -dc '0-9')
  P=$(echo "$ROW" | awk '{print $5}' | tr -dc '0-9')
  [ -z "$KB" ] && KB=0
  L=$((KB / 1048576))
  [ -z "$P" ] && P=0
else
  MNT=""
fi
RAW=$(echo "$ROW" | cut -c1-80)
post() { curl -s -m 10 -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "$2" "$HA/api/states/$1" >/dev/null 2>&1; }
post binary_sensor.raid_md0_sante "{\"state\":\"$SANTE\",\"attributes\":{\"friendly_name\":\"Raid md0 sain\",\"icon\":\"mdi:nas\",\"point_montage\":\"$MNT\",\"disques\":\"$ETAT\"}}"
post sensor.raid_md0_disques "{\"state\":\"$ETAT\",\"attributes\":{\"friendly_name\":\"Raid md0 disques\",\"icon\":\"mdi:harddisk\"}}"
post sensor.stockage_raid_libre "{\"state\":\"$L\",\"attributes\":{\"friendly_name\":\"Stockage raid libre\",\"unit_of_measurement\":\"Go\",\"state_class\":\"measurement\",\"icon\":\"mdi:harddisk-plus\",\"point_montage\":\"$MNT\",\"raw_df\":\"$RAW\"}}"
post sensor.stockage_raid_utilisation "{\"state\":\"$P\",\"attributes\":{\"friendly_name\":\"Stockage raid utilise\",\"unit_of_measurement\":\"%\",\"state_class\":\"measurement\",\"icon\":\"mdi:chart-donut\",\"point_montage\":\"$MNT\",\"raw_df\":\"$RAW\"}}"
