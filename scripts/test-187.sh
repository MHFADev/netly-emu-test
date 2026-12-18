#!/usr/bin/env bash
# Tes manual Netly 1.87.0 (540x960@240): sublabel port picker satu
# baris ringkas (Fa0/1 - Fast) -> batch PT-Router/PT-Empty-Router/
# 2950-24/2950T-24 + tuntaskan inspector/CLI ISR4221/CGR1240.
# Ketuk perangkat dari bounds label hasil dump (ikon di atas label),
# bukan koordinat tebak (temuan run#19). Tanpa import .npt.
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > "shots/$1.xml" 2>/dev/null; echo "DUMP $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
tap_text() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes=[]
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1), m.group(2), m))
nodes.sort(key=lambda n: 0 if label.lower() in (n[0].strip().lower(), n[1].strip().lower()) else 1)
for text, desc, m in nodes:
    if label.lower() in text.lower() or label.lower() in desc.lower():
        x = (int(m.group(3)) + int(m.group(5))) // 2
        y = (int(m.group(4)) + int(m.group(6))) // 2
        print(x, y); break
PY
)
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep 2; }
key() { adb shell input keyevent "$1"; sleep "${2:-1}"; }
close_nextstep() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1)
    if t.startswith('Terkabel') or t.startswith('Berikutnya'):
        x2, y1, y2 = int(m.group(4)), int(m.group(3)), int(m.group(5))
        print(x2 - 24, (y1 + y2) // 2); break
PY
)
  if [ -n "$coords" ]; then echo "TUTUP banner langkah -> $coords"; adb shell input tap $coords; else echo "banner langkah tidak ketemu"; fi
  sleep 2
}
# Ketuk IKON perangkat dari bounds label namanya di dump:
# ikon persis di atas label (tengah label x, atas label -35px).
tap_device() {
  local name="$1" wait_s="${2:-3}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PY'
import re, sys
name = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = int(m.group(3)) - 35
        print(x, max(y, 160)); break
PY
)
  if [ -n "$coords" ]; then echo "TAP_DEVICE '$name' -> $coords"; adb shell input tap $coords; else echo "TAP_DEVICE GAGAL '$name' tidak ketemu"; fi
  sleep "$wait_s"
}
# Ketuk "+ Tambah" pada baris model persis (hasil cari bisa >1).
tap_add_for() {
  local model="$1"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$model" <<'PY'
import re, sys
model = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1).strip(), int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5))))
# Baris hasil: teks model persis di bawah kolom cari (y > 400)
rows = [n for n in nodes if n[0] == model and n[2] > 400]
adds = [n for n in nodes if n[0] == '+ Tambah']
if rows and adds:
    ry = (rows[0][2] + rows[0][4]) // 2
    best = min(adds, key=lambda a: abs((a[2] + a[4]) // 2 - ry))
    print((best[1] + best[3]) // 2, (best[2] + best[4]) // 2)
elif adds:
    a = adds[0]
    print((a[1] + a[3]) // 2, (a[2] + a[4]) // 2)
PY
)
  if [ -n "$coords" ]; then echo "TAP_ADD '$model' -> $coords"; adb shell input tap $coords; else echo "TAP_ADD GAGAL '$model'"; fi
  sleep 3
}
place_model() {
  local query="$1" model="$2" x="$3" y="$4" tag="$5"
  tap_text "Cari" 3
  tap_text "Cari:" 2
  type_text "$query"
  sleep 2
  shot "$tag-cari-$model"; dump "$tag-cari-$model"
  key 4 2
  tap_add_for "$model"
  tap "$x" "$y" 3
  shot "$tag-$model-ditaruh"; dump "$tag-$model-ditaruh"
  sleep 5
  tap_text "Nanti saja" 2
}
inspect_cli() {
  local name="$1" tag="$2"
  tap_device "$name" 3
  shot "$tag-inspector-$name"; dump "$tag-inspector-$name"
  tap_text "CLI" 3
  shot "$tag-cli-$name"; dump "$tag-cli-$name"
  tap_text "Tutup" 2
}

echo "== install =="
adb install -r netly.apk
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2

echo "== launch =="
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
tap_text "Nanti saja" 3
tap_text "Buang" 2
shot 02-workspace; dump 02-workspace

echo "== batch PT-Router + PT-Empty-Router =="
place_model "PT-Router" "PT-Router" 140 280 "03"
inspect_cli "Router0" "04"
place_model "PT-Empty" "PT-Empty" 400 280 "05"
inspect_cli "Router1" "06"

echo "== batch 2950-24 + 2950T-24 =="
place_model "2950-24" "2950-24" 140 460 "07"
inspect_cli "Switch0" "08"
place_model "2950T-24" "2950T-24" 400 460 "09"
inspect_cli "Switch1" "10"

echo "== port picker 1.87: sublabel 1 baris, kabel Copper Switch0-Switch1 =="
tap_text "Perangkat:" 3
tap_text "Kabel" 3
shot 11-dock-kabel; dump 11-dock-kabel
tap_text "Copper Straight" 3
tap_device "Switch0" 3
shot 12-port-picker-sumber; dump 12-port-picker-sumber
tap_text "Fa0/1" 3
shot 13-sumber-dipilih; dump 13-sumber-dipilih
tap_device "Switch1" 3
shot 14-port-picker-tujuan; dump 14-port-picker-tujuan
tap_text "Fa0/1" 3
sleep 6
shot 15-terkabel-manual; dump 15-terkabel-manual
close_nextstep
tap_text "Batal" 3
tap_text "Nanti saja" 2

echo "== tuntaskan ISR4221 + CGR1240 (ketuk ikon dari dump) =="
place_model "ISR4221" "ISR4221" 140 600 "16"
inspect_cli "Router2" "17"
place_model "CGR1240" "CGR1240" 400 600 "18"
inspect_cli "Router3" "19"

sleep 4
tap_text "Pas ke Layar" 3
sleep 8
shot 20-enam-perangkat-fit; dump 20-enam-perangkat-fit
shot 21-akhir; dump 21-akhir

echo "== selesai =="
ls -lh shots/
