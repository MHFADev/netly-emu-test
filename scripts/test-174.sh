#!/usr/bin/env bash
# Tes manual Netly 1.74.0 via adb (540x960@240): welcome -> workspace ->
# katalog Cari 2650XM -> taruh manual -> inspector Config -> verdict
# Simpan Hostname (kosong / spasi / Router-Lab1). Tanpa import .npt.
set -u
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > "shots/$1.xml" 2>/dev/null; echo "DUMP $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
# tap_text "teks": cari bounds node berteks itu di dump terakhir, tap tengahnya
tap_text() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if label.lower() in m.group(1).lower():
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = (int(m.group(3)) + int(m.group(5))) // 2
        print(x, y); break
PY
)
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep 2; }
key() { adb shell input keyevent "$1"; sleep "${2:-1}"; }

echo "== install =="
adb install -r netly.apk
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2

echo "== launch =="
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome

tap_text "Lewati" 3
shot 02-workspace; dump 02-workspace
tap_text "Nanti saja" 3
shot 02b-workspace-bersih; dump 02b-workspace-bersih
tap_text "Buang" 2

echo "== katalog cari 2650XM =="
tap_text "Cari" 3
shot 03-katalog; dump 03-katalog
tap_text "Cari:" 2
type_text "2650XM"
sleep 2
shot 04-cari-2650xm; dump 04-cari-2650xm
key 4 2
shot 04b-keyboard-tutup; dump 04b-keyboard-tutup
tap_text "+ Tambah" 3
shot 05-pilih-2650xm; dump 05-pilih-2650xm

echo "== taruh di kanvas =="
tap 270 380 3
shot 06-2650xm-di-kanvas; dump 06-2650xm-di-kanvas

echo "== inspector =="
tap 270 380 3
shot 07-inspector; dump 07-inspector
tap_text "Config" 3
shot 08-config; dump 08-config

echo "== verdict hostname kosong =="
tap_text "Hostname" 2
key 123 1
for i in $(seq 1 12); do key 67 0; done
sleep 1
tap_text "Simpan Hostname" 3
shot 09-verdict-kosong; dump 09-verdict-kosong

echo "== verdict hostname spasi =="
tap_text "Hostname" 2
type_text "Router Lab"
tap_text "Simpan Hostname" 3
shot 10-verdict-spasi; dump 10-verdict-spasi

echo "== verdict hostname sukses =="
tap_text "Hostname" 2
key 123 1
for i in $(seq 1 16); do key 67 0; done
sleep 1
type_text "Router-Lab1"
tap_text "Simpan Hostname" 3
shot 11-verdict-sukses; dump 11-verdict-sukses

echo "== selesai =="
ls -lh shots/
