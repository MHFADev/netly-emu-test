# Tes manual Netly 2.1.1 (540x960@240): mode kanvas eksklusif (temuan run#42 ketuk menaruh kena Hapus, dua mode aktif). Batch Server-Web/FTP/Email/Syslog-PT inspector+Desktop. Tanpa import .npt.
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

inspect_by_prefix() {
  local prefix="$1" tag="$2"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local name
  name=$(python3 - "$prefix" <<'PYEOF'
import re, sys
prefix = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
cands = []
for m in re.finditer(r'text="([^"]*)"', xml):
    t = m.group(1).strip()
    if t.startswith(prefix) and t[len(prefix):].isdigit():
        cands.append((int(t[len(prefix):]), t))
if cands:
    print(max(cands)[1])
PYEOF
)
  echo "INSPECT prefix $prefix -> nama '$name'"
  if [ -n "$name" ]; then
    tap_device "$name" 3
    shot "$tag-inspector-$name"; dump "$tag-inspector-$name"
    tap_text "Desktop" 3
    shot "$tag-desktop-$name"; dump "$tag-desktop-$name"
    tap_text "Tutup" 2
  fi
}

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
shot 02-workspace-awal; dump 02-workspace-awal
# Batch tertunda: Server-Web-PT inspector+Desktop
place_model "Server-Web-PT" "Server-Web-PT" 130 320 "03"
inspect_by_prefix "Server" "04"
# Uji mode eksklusif 2.1.1: pilih Server-FTP-PT (pill menaruh),
# lalu ketuk Mode Hapus klaster HUD -> penempatan wajib batal,
# ketuk kanvas sesudahnya TIDAK boleh menaruh perangkat.
tap_text "Cari" 3
tap_text "Cari:" 2
type_text "Server-FTP-PT"
sleep 2
key 4 2
tap_add_for "Server-FTP-PT"
shot 05-pill-menaruh-ftp; dump 05-pill-menaruh-ftp
tap_text "Mode Hapus" 3
shot 06-mode-hapus-batal-menaruh; dump 06-mode-hapus-batal-menaruh
if grep -q "dibatalkan" shots/06-mode-hapus-batal-menaruh.xml; then echo "HASIL: pesan pembatalan penempatan tampil"; else echo "HASIL: pesan pembatalan TIDAK ketemu di XML"; fi
tap 410 520 3
shot 07-ketuk-kanvas-mode-hapus; dump 07-ketuk-kanvas-mode-hapus
if grep -q "Server1" shots/07-ketuk-kanvas-mode-hapus.xml; then echo "HASIL GAGAL: perangkat tetap ditaruh saat Mode Hapus"; else echo "HASIL: tidak ada perangkat baru saat Mode Hapus (eksklusif OK)"; fi
tap_text "Mode Hapus" 2
# Batch server berikutnya
place_model "Server-FTP-PT" "Server-FTP-PT" 410 320 "08"
inspect_by_prefix "Server" "09"
place_model "Server-Email-PT" "Server-Email-PT" 270 540 "10"
inspect_by_prefix "Server" "11"
place_model "Server-Syslog-PT" "Server-Syslog-PT" 130 700 "12"
inspect_by_prefix "Server" "13"
sleep 3
shot 14-akhir; dump 14-akhir
echo "== selesai =="
ls -lh shots/
