# Tes manual Netly 2.0.5 (540x960@240): kartu kanvas kosong kompak (bukan pill kosong) + jeda donasi 20 dtk dari perangkat pertama. Batch PT-Bridge/PT-Empty-Switch/Hub-PT + kabel Otomatis. Tanpa import .npt.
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
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
# 2.0.4: dialog donasi TIDAK boleh memblokir aksi pertama.
shot 02-workspace-awal-tanpa-donasi; dump 02-workspace-awal-tanpa-donasi
tap_text "Buang Draft" 2
shot 02b-setelah-draft; dump 02b-setelah-draft
place_model "IE-2000-8TC" "IE-2000-8TC" 130 300 "03"
# Sesudah perangkat pertama + >12 detik, donasi boleh muncul.
sleep 14
shot 04-donasi-sesudah-aksi-pertama; dump 04-donasi-sesudah-aksi-pertama
tap_text "Nanti saja" 3
place_model "IE-3000-4TC" "IE-3000-4TC" 390 300 "05"
place_model "PT-Switch" "PT-Switch" 270 520 "07"
inspect_cli "Switch0" "09"
inspect_cli "Switch1" "10"
inspect_cli "Switch2" "11"
echo "== kabel Otomatis =="
tap_text "Switches" 3
tap_text "Kabel" 3
tap_text "Otomatis" 3
shot 13-mode-kabel; dump 13-mode-kabel
tap_device "Switch0" 4
shot 14-pill-sumber; dump 14-pill-sumber
tap_device "Switch1" 4
shot 15-kabel-terpasang; dump 15-kabel-terpasang
sleep 6
shot 17-akhir; dump 17-akhir
echo "== selesai =="
ls -lh shots/
echo "== install =="
adb install -r netly.apk
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
# 2.0.5: kartu kanvas kosong harus terbaca (judul+tombol), bukan pill kosong.
shot 02-workspace-awal-kartu-kosong; dump 02-workspace-awal-kartu-kosong
tap_text "Buang Draft" 2
shot 02b-setelah-draft; dump 02b-setelah-draft
place_model "PT-Bridge" "PT-Bridge" 130 300 "03"
# 2.0.5: donasi TIDAK boleh muncul persis sesudah perangkat pertama.
shot 04-sesudah-perangkat-pertama-tanpa-donasi; dump 04-sesudah-perangkat-pertama-tanpa-donasi
sleep 22
shot 04b-donasi-sesudah-20-detik; dump 04b-donasi-sesudah-20-detik
tap_text "Nanti saja" 3
place_model "PT-Empty-Switch" "PT-Empty-Switch" 390 300 "05"
place_model "Hub-PT" "Hub-PT" 270 520 "07"
inspect_cli "Bridge0" "09"
inspect_cli "Switch0" "10"
inspect_cli "Hub0" "11"
echo "== kabel Otomatis =="
tap_text "Kabel" 3
tap_text "Otomatis" 3
shot 13-mode-kabel; dump 13-mode-kabel
tap_device "Bridge0" 4
shot 14-pill-sumber; dump 14-pill-sumber
tap_device "Switch0" 4
shot 15-kabel-terpasang; dump 15-kabel-terpasang
sleep 6
shot 17-akhir; dump 17-akhir
echo "== selesai =="
ls -lh shots/
