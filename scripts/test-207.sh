# Tes manual Netly 2.0.7 (540x960@240): kartu kanvas kosong DISEMBUNYIKAN di kanvas sangat pendek (dock mengembang) — tidak ketutup banner/zoom lagi. Batch Hub-PT-8Port/Hub-PT-16Port/Repeater-PT + kabel Otomatis (buka dock dulu). Tanpa import .npt.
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
  # Label bisa di ATAS ikon (perangkat dekat HUD bawah): kalau
  # inspector belum kebuka, ikon ada di bawah label.
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if ! grep -q 'text="Physical"' /tmp/ui.xml; then
    local coords2
    coords2=$(python3 - "$name" <<'PY2'
import re, sys
name = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = int(m.group(5)) + 55
        print(x, y); break
PY2
)
    if [ -n "$coords2" ]; then echo "TAP_DEVICE_BAWAH '$name' -> $coords2"; adb shell input tap $coords2; sleep "$wait_s"; fi
  fi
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
  shot "$tag-pill-$model"; dump "$tag-pill-$model"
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
# Data bersih: gerbang 24 jam donasi reset, biar penundaan
# saat sibuk (2.0.7) benar-benar teruji, bukan ketutup gerbang.
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
tap_text "Buang Draft" 2
shot 02-workspace-awal; dump 02-workspace-awal
# Perangkat pertama: Hub-PT-16Port (gagal ditaruh run#37).
place_model "Hub-PT-16Port" "Hub-PT (16-Port)" 130 300 "03"
shot 04-sesudah-perangkat-pertama; dump 04-sesudah-perangkat-pertama
# UJI INTI 2.0.7: langsung cari perangkat kedua dan BERLAMA-LAMA
# di dock (sibuk) melewati 20+8 detik. Dialog donasi TIDAK boleh
# menyela/mem­blokir Cari (run#37 menyela di sini).
tap_text "Cari" 3
tap_text "Cari:" 2
type_text "Repeater-PT"
sleep 35
shot 05-cari-kedua-tanpa-sela-donasi; dump 05-cari-kedua-tanpa-sela-donasi
if grep -q "Support Creator" shots/05-cari-kedua-tanpa-sela-donasi.xml; then echo "HASIL: donasi MENYELA saat sibuk (GAGAL)"; else echo "HASIL: donasi tidak menyela saat sibuk (LULUS)"; fi
key 4 2
tap_add_for "Repeater-PT"
shot 06-pill-Repeater-PT; dump 06-pill-Repeater-PT
tap 390 300 3
shot 07-Repeater-PT-ditaruh; dump 07-Repeater-PT-ditaruh
# Idle sesudah menaruh: donasi boleh tampil sesudah idle 8 dtk
# (masih dalam jendela 120 dtk) — bukti ditunda, bukan dibunuh.
sleep 12
shot 08-idle-donasi-boleh-tampil; dump 08-idle-donasi-boleh-tampil
if grep -q "Support Creator" shots/08-idle-donasi-boleh-tampil.xml; then echo "HASIL: donasi tampil sesudah idle (LULUS)"; else echo "HASIL: donasi belum tampil sesudah idle (cek jendela)"; fi
tap_text "Nanti saja" 2
# Batch berikut: Repeater-Fiber-PT.
place_model "Repeater-Fiber-PT" "Repeater-Fiber" 270 520 "09"
inspect_cli "Hub0" "11"
inspect_cli "Repeater0" "12"
inspect_cli "Repeater1" "13"
echo "== kabel Otomatis =="
tap_text "Hubs" 3
tap_text "Kabel" 3
tap_text "Otomatis" 3
shot 15-mode-kabel; dump 15-mode-kabel
tap_device "Hub0" 4
shot 16-pill-sumber; dump 16-pill-sumber
tap_device "Repeater0" 4
shot 17-kabel-terpasang; dump 17-kabel-terpasang
sleep 6
shot 19-akhir; dump 19-akhir
echo "== selesai =="
ls -lh shots/
