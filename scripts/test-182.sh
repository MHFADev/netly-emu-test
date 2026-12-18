#!/usr/bin/env bash
# Tes manual Netly 1.82.0 (540x960@240): 2821+2851 manual -> kabel
# Otomatis Gi0/0 -> Pas ke Layar (Fit) WAJIB menyisakan ruang
# label di atas ikon: label Router0/Router1 tidak ketutup banner
# langkah berikutnya / toggle Realtime (perbaikan 1.81, temuan
# 1.80) -> tutup banner langkah berikutnya (X) -> Batal ->
# inspector/CLI 2821+2851 -> batch 2901/2911/2921 manual +
# inspector. Tanpa import .npt.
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

echo "== taruh 2821 + 2851 manual, kabeli Otomatis =="
place_model "2821" 150 340 "03"
place_model "2851" 390 340 "04"
sleep 4
tap_text "Perangkat:" 3
tap_text "Kabel" 3
tap_text "Automatically Choose" 3
shot 05-mode-kabel; dump 05-mode-kabel
tap 150 340 3
shot 06-sumber; dump 06-sumber
tap 390 340 3
shot 07-tujuan; dump 07-tujuan
tap_text "Gi0/0" 3
shot 08-kabel-terpasang; dump 08-kabel-terpasang
sleep 10
shot 09-sebelum-fit; dump 09-sebelum-fit

echo "== Pas ke Layar: kedua router WAJIB kelihatan utuh =="
tap_text "Pas ke Layar" 3
shot 10-sesudah-fit; dump 10-sesudah-fit
sleep 7
shot 11-fit-banner-habis; dump 11-fit-banner-habis

echo "== tutup banner langkah berikutnya, keluar mode kabel =="
close_nextstep
shot 11b-banner-ditutup; dump 11b-banner-ditutup
tap_text "Batal" 3
shot 12-keluar-kabel; dump 12-keluar-kabel

echo "== inspector+CLI 2821 =="
tap_text "Router0" 3
shot 13-inspector-2821; dump 13-inspector-2821
tap_text "CLI" 3
shot 14-cli-2821; dump 14-cli-2821
tap 220 756 2
type_text "enable"
key 66 3
shot 15-cli-enable-2821; dump 15-cli-enable-2821
key 4 2
tap_text "Tutup" 2
shot 16-tutup-inspector; dump 16-tutup-inspector

echo "== inspector 2851 =="
tap_text "Router1" 3
shot 17-inspector-2851; dump 17-inspector-2851
tap_text "CLI" 3
shot 18-cli-2851; dump 18-cli-2851
key 4 2
tap_text "Tutup" 2

echo "== batch model baru: 2901, 2911, 2921 =="
place_model "2901" 120 430 "19"
place_model "2911" 270 430 "20"
place_model "2921" 420 430 "21"
sleep 4
tap_text "Pas ke Layar" 3
sleep 5
shot 22-lima-router-fit; dump 22-lima-router-fit
tap_text "Router2" 3
shot 23-inspector-2901; dump 23-inspector-2901
tap_text "Tutup" 2
tap_text "Router3" 3
shot 24-inspector-2911; dump 24-inspector-2911
tap_text "Tutup" 2
tap_text "Router4" 3
shot 25-inspector-2921; dump 25-inspector-2921
tap_text "Tutup" 2
shot 26-akhir; dump 26-akhir

echo "== selesai =="
ls -lh shots/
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

echo "== taruh 2821 + 2851 manual, kabeli Otomatis =="
place_model "2821" 150 340 "03"
place_model "2851" 390 340 "04"
sleep 4
tap_text "Perangkat:" 3
tap_text "Kabel" 3
tap_text "Automatically Choose" 3
shot 05-mode-kabel; dump 05-mode-kabel
tap 150 340 3
shot 06-sumber; dump 06-sumber
tap 390 340 3
shot 07-tujuan; dump 07-tujuan
tap_text "Gi0/0" 3
shot 08-kabel-terpasang; dump 08-kabel-terpasang
sleep 10
shot 09-sebelum-fit; dump 09-sebelum-fit

echo "== Pas ke Layar saat dock mengembang: dock WAJIB melipat, ikon utuh =="
tap_text "Pas ke Layar" 3
shot 10-sesudah-fit; dump 10-sesudah-fit
sleep 7
shot 11-fit-banner-habis; dump 11-fit-banner-habis
close_nextstep
shot 11b-banner-ditutup; dump 11b-banner-ditutup
tap_text "Batal" 3
shot 12-keluar-kabel; dump 12-keluar-kabel

echo "== batch model baru: 2951, 3825, 3845 =="
tap_text "Perangkat:" 3
place_model "2951" 120 430 "13"
tap_text "Perangkat:" 3
place_model "3825" 270 430 "14"
tap_text "Perangkat:" 3
place_model "3845" 420 430 "15"
sleep 4
tap_text "Pas ke Layar" 3
sleep 5
shot 16-lima-router-fit; dump 16-lima-router-fit
tap_text "Router2" 3
shot 17-inspector-2951; dump 17-inspector-2951
tap_text "CLI" 3
shot 18-cli-2951; dump 18-cli-2951
key 4 2
tap_text "Tutup" 2
tap_text "Router3" 3
shot 19-inspector-3825; dump 19-inspector-3825
tap_text "Tutup" 2
tap_text "Router4" 3
shot 20-inspector-3845; dump 20-inspector-3845
tap_text "Tutup" 2
shot 21-akhir; dump 21-akhir

echo "== selesai =="
ls -lh shots/
