# Tes Netly 2.4.72: Fit landscape 2 perangkat zoom >=55% + label model tampil. Manual, tanpa .npt.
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

check_pc_below_pill() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
found = {}
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1).strip()
    if t.startswith('Berikutnya') and 'pill' not in found:
        found['pill'] = tuple(map(int, m.groups()[1:]))
    if t in ('PC0', 'Switch0') and t not in found:
        found[t] = tuple(map(int, m.groups()[1:]))
print('BOUNDS pill/perangkat', found)
pill, pc = found.get('pill'), found.get('PC0')
# Ikon PC0 ada di atas labelnya (~90px): label harus mulai
# cukup jauh di bawah pill supaya ikon utuh bebas pill.
ok = bool(pill and pc and pc[1] - pill[3] >= 70)
print('HASIL ikon PC0 bebas pill', 'OK' if ok else 'MASIH KETUTUP/CEK MANUAL',
      'jarak label-pill', (pc[1] - pill[3]) if pill and pc else None)
PYEOF
}

check_switch_above_hud() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
found = {}
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1).strip()
    if t in ('PC0', 'Switch0', '2950-24') and t not in found:
        found[t] = tuple(map(int, m.groups()[1:]))
print('BOUNDS perangkat landscape', found)
sw = found.get('Switch0')
# Ikon Switch0 di atas labelnya, dasar ikon ~ label y1.
# Klaster zoom HUD bawah mulai ~y468 (layar 540): dasar ikon
# harus di atas itu supaya ikon utuh kelihatan + bisa diketuk.
ok = bool(sw and sw[1] <= 462)
print('HASIL ikon Switch0 bebas HUD', 'OK' if ok else 'MASIH KETUTUP/CEK MANUAL',
      'label Switch0 y1', sw[1] if sw else None)
PYEOF
}

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 02-workspace; dump 02-workspace
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; shot 02-workspace; dump 02-workspace; fi
place_model "PC-PT" "PC-PT" 270 300 "03"
place_model "2950-24" "2950-24" 270 470 "04"
shot 05-pc-switch-portrait; dump 05-pc-switch-portrait
check_pc_below_pill shots/05-pc-switch-portrait.xml
echo "== rotasi landscape: PC0 harus ter-reveal bebas pill =="
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 06-landscape; dump 06-landscape
check_pc_below_pill shots/06-landscape.xml
check_switch_above_hud shots/06-landscape.xml
python3 - <<'PYEOF'
import re
xml=open('shots/06-landscape.xml',encoding='utf-8',errors='ignore').read()
texts=[m.group(1).strip() for m in re.finditer(r'text="([^"]*)"',xml)]
zoom=[t for t in texts if re.fullmatch(r'\d+%',t)]
print('ZOOM landscape',zoom)
print('HASIL zoom Fit landscape >=55%', 'OK' if zoom and int(zoom[0][:-1])>=55 else 'MASIH KECIL/CEK MANUAL')
print('HASIL label model PC-PT tampil', 'OK' if 'PC-PT' in texts else 'HILANG/CEK MANUAL')
print('HASIL label model 2950-24 tampil', 'OK' if '2950-24' in texts else 'HILANG/CEK MANUAL')
PYEOF
echo "== ketuk ikon PC0 landscape: inspector harus kebuka =="
tap_device "PC0" 3
shot 07-inspector-pc0-landscape; dump 07-inspector-pc0-landscape
if grep -q 'text="Physical"' shots/07-inspector-pc0-landscape.xml; then echo "HASIL ketuk PC0 landscape OK"; else echo "HASIL ketuk PC0 landscape CEK MANUAL"; fi
key 4 2
echo "== ketuk ikon Switch0 landscape: inspector harus kebuka =="
tap_text "Switch0" 3
shot 07b-inspector-switch0-landscape; dump 07b-inspector-switch0-landscape
if grep -q 'text="Physical"' shots/07b-inspector-switch0-landscape.xml; then echo "HASIL ketuk Switch0 landscape OK"; key 4 2; else echo "HASIL ketuk Switch0 landscape CEK MANUAL"; fi
echo "== balik portrait: PC0 tetap bebas pill =="
adb shell settings put system user_rotation 0
sleep 5
adb shell settings put system accelerometer_rotation 1
shot 08-balik-portrait; dump 08-balik-portrait
check_pc_below_pill shots/08-balik-portrait.xml
echo "SELESAI"
