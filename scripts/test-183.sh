#!/usr/bin/env bash
# Tes manual Netly 1.83.0 (540x960@240): 2951 manual -> inspector
# CLI, keyboard naik: output WAJIB beberapa baris utuh (chrome
# kompak 1.83.0, temuan Actions 1.81.0 sebaris kepotong) +
# placeholder bukan prompt -> batch 3825/3845/3925 renggang,
# inspector satu-satu langsung sesudah ditaruh (temuan 1.82.0
# tumpang tindih sesudah Fit). Tanpa import .npt.
set -u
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

echo "== 2951 manual + inspector CLI keyboard =="
place_model "2951" 150 320 "03"
sleep 5
tap 150 320 3
shot 04-inspector-2951; dump 04-inspector-2951
tap_text "CLI" 3
shot 05-cli-2951; dump 05-cli-2951
tap 220 756 2
shot 06-cli-kb-kosong; dump 06-cli-kb-kosong
type_text "enable"
key 66 3
type_text "show ip interface brief"
key 66 4
shot 07-cli-kb-output; dump 07-cli-kb-output
key 4 2
shot 08-cli-tanpa-kb; dump 08-cli-tanpa-kb
tap_text "Tutup" 2
shot 09-tutup-2951; dump 09-tutup-2951

echo "== batch renggang: 3825, 3845, 3925 inspector satu-satu =="
place_model "3825" 400 320 "10"
sleep 5
tap 400 320 3
shot 11-inspector-3825; dump 11-inspector-3825
tap_text "CLI" 3
shot 12-cli-3825; dump 12-cli-3825
tap_text "Tutup" 2

place_model "3845" 150 540 "13"
sleep 5
tap 150 540 3
shot 14-inspector-3845; dump 14-inspector-3845
tap_text "CLI" 3
shot 15-cli-3845; dump 15-cli-3845
tap_text "Tutup" 2

place_model "3925" 400 540 "16"
sleep 5
tap 400 540 3
shot 17-inspector-3925; dump 17-inspector-3925
tap_text "CLI" 3
shot 18-cli-3925; dump 18-cli-3925
tap_text "Tutup" 2
sleep 4
tap_text "Pas ke Layar" 3
sleep 6
shot 19-empat-router-fit; dump 19-empat-router-fit
shot 20-akhir; dump 20-akhir

echo "== selesai =="
ls -lh shots/
