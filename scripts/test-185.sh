#!/usr/bin/env bash
# Tes manual Netly 1.85.0 (540x960@240): dock kabel baru (Otomatis+Copper
# Straight+Copper Cross kelihatan tanpa geser, label pendek) -> kabel
# Copper MANUAL lewat port picker -> inspector/CLI 3945+4321 -> batch
# 4431/4451/819HGW/829. Tanpa import .npt.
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
place_model() {
  local model="$1" x="$2" y="$3" tag="$4"
  tap_text "Cari" 3
  tap_text "Cari:" 2
  type_text "$model"
  sleep 2
  shot "$tag-cari-$model"; dump "$tag-cari-$model"
  key 4 2
  tap_text "+ Tambah" 3
  tap "$x" "$y" 3
  shot "$tag-$model-ditaruh"; dump "$tag-$model-ditaruh"
}
dismiss_dialogs() {
  tap_text "Nanti saja" 2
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

echo "== 3945 + 4321 manual =="
place_model "3945" 150 320 "03"
place_model "4321" 400 320 "04"
sleep 5
dismiss_dialogs

echo "== dock kabel 1.85: Otomatis+Copper Straight+Copper Cross WAJIB kelihatan tanpa geser =="
tap_text "Perangkat:" 3
tap_text "Kabel" 3
shot 05-dock-kabel; dump 05-dock-kabel
tap_text "Copper Straight" 3
shot 06-mode-kabel-copper; dump 06-mode-kabel-copper
tap 150 320 3
shot 07-port-picker-sumber; dump 07-port-picker-sumber
tap_text "Gi0/0" 3
shot 08-sumber-dipilih; dump 08-sumber-dipilih
tap 400 320 3
shot 09-port-picker-tujuan; dump 09-port-picker-tujuan
tap_text "Gi0/0" 3
sleep 6
shot 10-terkabel-manual; dump 10-terkabel-manual
close_nextstep
tap_text "Batal" 3
dismiss_dialogs
shot 11-keluar-kabel; dump 11-keluar-kabel

echo "== inspector+CLI 3945 dan 4321 (tuntaskan sebagian 1.84) =="
tap 150 320 3
shot 12-inspector-3945; dump 12-inspector-3945
tap_text "CLI" 3
shot 13-cli-3945; dump 13-cli-3945
tap_text "Tutup" 2
tap 400 320 3
shot 14-inspector-4321; dump 14-inspector-4321
tap_text "CLI" 3
shot 15-cli-4321; dump 15-cli-4321
tap_text "Tutup" 2

echo "== batch 4431, 4451 inspector satu-satu =="
place_model "4431" 150 540 "16"
sleep 5
dismiss_dialogs
tap 150 540 3
shot 17-inspector-4431; dump 17-inspector-4431
tap_text "CLI" 3
shot 18-cli-4431; dump 18-cli-4431
tap_text "Tutup" 2

place_model "4451" 400 540 "19"
sleep 5
tap 400 540 3
shot 20-inspector-4451; dump 20-inspector-4451
tap_text "CLI" 3
shot 21-cli-4451; dump 21-cli-4451
tap_text "Tutup" 2

echo "== batch 819HGW, 829 =="
place_model "819HGW" 150 720 "22"
sleep 5
tap 150 720 3
shot 23-inspector-819hgw; dump 23-inspector-819hgw
tap_text "CLI" 3
shot 24-cli-819hgw; dump 24-cli-819hgw
tap_text "Tutup" 2

place_model "829" 400 720 "25"
sleep 5
tap 400 720 3
shot 26-inspector-829; dump 26-inspector-829
tap_text "CLI" 3
shot 27-cli-829; dump 27-cli-829
tap_text "Tutup" 2

sleep 4
tap_text "Pas ke Layar" 3
sleep 8
shot 28-enam-router-fit; dump 28-enam-router-fit
shot 29-akhir; dump 29-akhir

echo "== selesai =="
ls -lh shots/
