# Tes Netly 2.4.22: chip Kabel buka katalog dulu (tidak arm Otomatis) + restore draft Fit/lipat dock + kabeli lewat katalog. Manual, tanpa .npt.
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
# Ketuk IKON perangkat dari bounds label namanya, sadar label
# samping (2.1.2/2.1.3): coba atas label, kanan label (label
# samping kiri), kiri label (label samping kanan), bawah label.
# Berhenti begitu inspector kebuka (tab Physical ada).
tap_device() {
  local name="$1" wait_s="${2:-3}"
  local attempt
  for attempt in atas kanan kiri bawah; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="Physical"' /tmp/ui.xml; then echo "TAP_DEVICE '$name' inspector sudah kebuka"; return; fi
    local coords
    coords=$(python3 - "$name" "$attempt" <<'PY'
import re, sys
name, attempt = sys.argv[1], sys.argv[2]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        if attempt == 'atas': print(cx, max(y1 - 35, 160))
        elif attempt == 'kanan': print(x2 + 55, cy + 10)
        elif attempt == 'kiri': print(max(x1 - 55, 30), cy + 10)
        else: print(cx, y2 + 55)
        break
PY
)
    if [ -n "$coords" ]; then echo "TAP_DEVICE '$name' $attempt -> $coords"; adb shell input tap $coords; else echo "TAP_DEVICE GAGAL '$name' tidak ketemu"; return; fi
    sleep "$wait_s"
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="Physical"' /tmp/ui.xml; then echo "TAP_DEVICE '$name' OK via $attempt"; return; fi
  done
  echo "TAP_DEVICE '$name' GAGAL semua arah"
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
  sleep 2
}

tap_icon() {
  local name="$1" wait_s="${2:-3}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PY'
import re, sys
name=sys.argv[1]
xml=open('/tmp/ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()==name:
        x1,y1,x2,y2=map(int,m.groups()[1:])
        print((x1+x2)//2, max(y1-35,160)); break
PY
)
  if [ -n "$coords" ]; then echo "TAP_ICON '$name' -> $coords"; adb shell input tap $coords; else echo "TAP_ICON GAGAL '$name'"; fi
  sleep "$wait_s"
}
set_ip() {
  local name="$1" ip="$2" tag="$3"
  tap_device "$name" 3
  tap_text "Desktop" 3
  tap_text "IP Configuration" 3
  shot "$tag-ipconfig-$name"; dump "$tag-ipconfig-$name"
  tap_text "IPv4 Address" 2
  type_text "$ip"
  key 4 2
  tap_text "Simpan Static" 3
  shot "$tag-ip-simpan-$name"; dump "$tag-ip-simpan-$name"
  if grep -q "$ip" "shots/$tag-ip-simpan-$name.xml"; then echo "HASIL IP $name $ip OK"; else echo "HASIL IP $name CEK MANUAL"; fi
  tap_text "Kembali" 2
  key 4 2
  shot "$tag-sesudah-ip-$name"; dump "$tag-sesudah-ip-$name"
}


# Ketuk tengah LABEL nama persis (bukan ikon).
tap_label() {
  local name="$1" wait_s="${2:-3}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PYEOF2'
import re, sys
name=sys.argv[1]
xml=open('/tmp/ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()==name:
        x1,y1,x2,y2=map(int,m.groups()[1:])
        print((x1+x2)//2,(y1+y2)//2); break
PYEOF2
)
  if [ -n "$coords" ]; then echo "TAP_LABEL '$name' -> $coords"; adb shell input tap $coords; else echo "TAP_LABEL GAGAL '$name'"; fi
  sleep "$wait_s"
}

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
tap_text "Masuk Workspace" 3
shot 01-workspace; dump 01-workspace
if grep -q 'Lanjut' shots/01-workspace.xml; then tap_text "Lewati" 3; fi
tap_text "Kabel" 3
shot 02-dock-kabel; dump 02-dock-kabel
tap_text "Perangkat" 3
shot 03-dock-perangkat; dump 03-dock-perangkat
place_model "1941" "1941" 270 420 "04"
shot 05-router; dump 05-router
close_nextstep
tap_device "Router0" 3
tap_text "CLI" 3
shot 06-cli; dump 06-cli
tap_text "Ketik perintah" 2
type_text "enable"; key 66 2
type_text "show version"; key 66 3
shot 07-cli-show-version-keyboard; dump 07-cli-show-version-keyboard
if grep -q 'Router0#' shots/07-cli-show-version-keyboard.xml; then echo "HASIL CLI prompt terlihat OK"; else echo "HASIL CLI prompt CEK MANUAL"; fi
type_text "show running-config"; key 66 3
shot 08-cli-running-config; dump 08-cli-running-config
key 4 2
key 4 2
sleep 3
adb shell am force-stop com.netsim.tkj.app
sleep 2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
tap_text "Masuk Workspace" 3
shot 09-dialog-draft; dump 09-dialog-draft
if grep -qi 'Pulihkan' shots/09-dialog-draft.xml; then echo "HASIL dialog draft OK"; tap_text "Pulihkan" 3; else echo "HASIL dialog draft CEK MANUAL"; fi
shot 10-sesudah-draft; dump 10-sesudah-draft
if grep -q 'Router0' shots/10-sesudah-draft.xml; then echo "HASIL draft Router0 pulih OK"; else echo "HASIL draft CEK MANUAL"; fi
echo "SELESAI"
echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
tap_text "Masuk Workspace" 3
shot 01-workspace; dump 01-workspace
if grep -q 'Lanjut' shots/01-workspace.xml; then tap_text "Lewati" 3; fi
# 1) Chip Kabel di kanvas kosong: katalog tampil, mode kabel BELUM aktif
tap_text "Kabel" 3
shot 02-katalog-kabel; dump 02-katalog-kabel
if grep -q 'Otomatis' shots/02-katalog-kabel.xml && ! grep -q 'Mode Kabel' shots/02-katalog-kabel.xml && ! grep -q 'ketuk 2 perangkat' shots/02-katalog-kabel.xml; then echo "HASIL chip Kabel katalog tanpa arm OK"; else echo "HASIL chip Kabel CEK MANUAL"; fi
# 2) Kartu Otomatis diketuk: mode kabel baru aktif
tap_text "Otomatis" 3
shot 03-mode-kabel; dump 03-mode-kabel
if grep -q 'Mode Kabel\|ketuk 2 perangkat\|Kabel: Otomatis' shots/03-mode-kabel.xml; then echo "HASIL kartu Otomatis arm OK"; else echo "HASIL kartu Otomatis CEK MANUAL"; fi
# 3) Chip Kabel lagi: keluar mode + katalog tutup
tap_text "Kabel" 3
shot 04-keluar-kabel; dump 04-keluar-kabel
if ! grep -q 'Mode Kabel' shots/04-keluar-kabel.xml; then echo "HASIL keluar mode kabel OK"; else echo "HASIL keluar mode kabel CEK MANUAL"; fi
# 4) Taruh 2 perangkat manual
place_model "1941" "1941" 360 430 "05"
place_model "PC-PT" "PC-PT" 160 300 "06"
shot 07-dua-perangkat; dump 07-dua-perangkat
close_nextstep
sleep 3
# 5) Force-stop -> draft -> Pulihkan: dock terlipat + Fit, ikon utuh
adb shell am force-stop com.netsim.tkj.app
sleep 2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
tap_text "Masuk Workspace" 3
shot 08-dialog-draft; dump 08-dialog-draft
if grep -qi 'Pulihkan' shots/08-dialog-draft.xml; then echo "HASIL dialog draft OK"; tap_text "Pulihkan" 4; else echo "HASIL dialog draft CEK MANUAL"; fi
shot 09-sesudah-restore; dump 09-sesudah-restore
if grep -q 'Router0' shots/09-sesudah-restore.xml && grep -q 'PC0' shots/09-sesudah-restore.xml; then echo "HASIL restore dua perangkat kelihatan OK"; else echo "HASIL restore CEK MANUAL"; fi
if grep -q 'ketuk buka\|Buka Panel' shots/09-sesudah-restore.xml; then echo "HASIL dock terlipat sesudah restore OK"; else echo "HASIL dock restore CEK MANUAL"; fi
close_nextstep
# 6) Kabeli beneran lewat katalog: buka dock, chip Kabel, kartu Otomatis, ketuk label dua perangkat
tap_text "ketuk buka" 3
shot 10-dock-terbuka; dump 10-dock-terbuka
tap_text "Kabel" 3
shot 11-katalog-lagi; dump 11-katalog-lagi
tap_text "Otomatis" 3
shot 12-arm-kabel; dump 12-arm-kabel
tap_label "Router0" 3
shot 13-sumber-router; dump 13-sumber-router
tap_label "PC0" 4
shot 14-terkabel; dump 14-terkabel
if grep -qi 'Terkabel\|Terhubung\|kabel.*terpasang\|Gi0/0' shots/14-terkabel.xml; then echo "HASIL kabel lewat katalog OK"; else echo "HASIL kabel CEK MANUAL"; fi
echo "SELESAI"
