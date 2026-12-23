# Tes Netly 2.4.41: dialog port picker kompak (Dialog+Surface, chrome layar pendek) — landscape 3 baris utuh, tanpa ruang kosong di bawah Batal. Manual, tanpa .npt.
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


# Cek bounds teks persis masih di dalam lebar layar saat ini.
check_bounds() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, xmlfile, width = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(xmlfile, encoding='utf-8', errors='ignore').read()
found = False
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        x1, x2 = int(m.group(2)), int(m.group(4))
        print(f"HASIL bounds '{label}' x={x1}..{x2} lebar={width}", 'OK' if 0 <= x1 and x2 <= width else 'DI LUAR LAYAR')
        found = True
        break
if not found:
    print(f"HASIL bounds '{label}' TIDAK KETEMU")
PYEOF
}

# Cek bounds teks persis di dalam tinggi layar saat ini.
check_bounds_y() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, xmlfile, height = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(xmlfile, encoding='utf-8', errors='ignore').read()
found=False
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        y1,y2=int(m.group(3)),int(m.group(5))
        print(f"HASIL bounds-y '{label}' y={y1}..{y2} tinggi={height}", 'OK' if 0 <= y1 and y2 <= height else 'DI LUAR LAYAR')
        found=True; break
if not found: print(f"HASIL bounds-y '{label}' TIDAK KETEMU")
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
place_model "1941" "1941" 180 350 03
place_model "2960-24TT" "2960-24TT" 380 350 04
close_nextstep
shot 05-dua-perangkat; dump 05-dua-perangkat
echo "== kabel Copper manual -> port picker portrait =="
close_nextstep
tap_text "ketuk buka" 3
shot 06a-dock-kebuka; dump 06a-dock-kebuka
# Chip Kabel di kiri Switches, di luar layar: geser baris chip ke kanan
adb shell input swipe 120 700 460 700 300; sleep 2
adb shell input swipe 120 700 460 700 300; sleep 2
shot 06b-chip-digeser; dump 06b-chip-digeser
tap_text "Kabel" 3
shot 06-dock-kabel; dump 06-dock-kabel
tap_text "Copper Straight" 3
tap 180 350 3
shot 07-picker-portrait; dump 07-picker-portrait
check_bounds "Batal" shots/07-picker-portrait.xml 540
check_bounds_y "Batal" shots/07-picker-portrait.xml 960
python3 - <<'PYEOF'
xml=open('shots/07-picker-portrait.xml',encoding='utf-8',errors='ignore').read()
print('HASIL picker portrait kebuka','OK' if 'Pilih Port' in xml else 'PICKER TIDAK KEBUKA')
PYEOF
echo "== rotasi landscape saat picker kebuka =="
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 08-picker-landscape; dump 08-picker-landscape
check_bounds "Batal" shots/08-picker-landscape.xml 960
check_bounds_y "Batal" shots/08-picker-landscape.xml 540
python3 - <<'PYEOF'
xml=open('shots/08-picker-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL picker landscape tetap kebuka','OK' if 'Pilih Port' in xml else 'PICKER HILANG')
print('HASIL baris port landscape terlihat','OK' if 'Gi0/0' in xml else 'BARIS PORT HILANG')
PYEOF
echo "== balik portrait, pilih Gi0/0 lalu tujuan switch =="
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 09-picker-portrait-lagi; dump 09-picker-portrait-lagi
check_bounds "Batal" shots/09-picker-portrait-lagi.xml 540
check_bounds_y "Batal" shots/09-picker-portrait-lagi.xml 960
tap_text "Gi0/0" 3
shot 10-sumber-dipilih; dump 10-sumber-dipilih
tap 380 350 3
shot 11-picker-tujuan; dump 11-picker-tujuan
tap_text "Fa0/1" 3
sleep 4
shot 12-terkabel; dump 12-terkabel
close_nextstep
python3 - <<'PYEOF'
xml=open('shots/12-terkabel.xml',encoding='utf-8',errors='ignore').read()
print('HASIL kabel manual terpasang','OK' if ('Terkabel' in xml or 'Terhubung' in xml or 'Router0' in xml) else 'CEK SCREENSHOT 12')
PYEOF
echo "== panel CLI inspector rotasi =="
tap_device "Router0" 3
tap_text "CLI" 3
shot 13-cli-portrait; dump 13-cli-portrait
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 14-cli-landscape; dump 14-cli-landscape
python3 - <<'PYEOF'
xml=open('shots/14-cli-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL CLI landscape tetap tampil','OK' if 'CLI' in xml else 'CEK SCREENSHOT 14')
PYEOF
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 15-cli-portrait-lagi; dump 15-cli-portrait-lagi
shot 16-akhir; dump 16-akhir
echo "SELESAI"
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
place_model "1941" "1941" 180 350 03
place_model "2960-24TT" "2960-24TT" 380 350 04
close_nextstep
shot 05-dua-perangkat; dump 05-dua-perangkat
echo "== kabel Copper manual -> port picker portrait =="
close_nextstep
tap_text "ketuk buka" 3
shot 06a-dock-kebuka; dump 06a-dock-kebuka
adb shell input swipe 120 700 460 700 300; sleep 2
adb shell input swipe 120 700 460 700 300; sleep 2
shot 06b-chip-digeser; dump 06b-chip-digeser
tap_text "Kabel" 3
shot 06-dock-kabel; dump 06-dock-kabel
tap_text "Copper Straight" 3
tap 180 350 3
shot 07-picker-portrait; dump 07-picker-portrait
check_bounds "Batal" shots/07-picker-portrait.xml 540
check_bounds_y "Batal" shots/07-picker-portrait.xml 960
python3 - <<'PYEOF'
xml=open('shots/07-picker-portrait.xml',encoding='utf-8',errors='ignore').read()
print('HASIL picker portrait kebuka','OK' if 'Pilih Port' in xml else 'PICKER TIDAK KEBUKA')
print('HASIL 4 baris portrait terlihat','OK' if all(t in xml for t in ['Gi0/0','Gi0/1','Console','Auxiliary']) else 'BARIS KURANG')
print('HASIL ringkasan pendek','OK' if 'ketuk port:' in xml else 'RINGKASAN LAMA')
PYEOF
echo "== rotasi landscape saat picker kebuka: 3 baris utuh =="
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 08-picker-landscape; dump 08-picker-landscape
check_bounds "Batal" shots/08-picker-landscape.xml 960
check_bounds_y "Batal" shots/08-picker-landscape.xml 540
python3 - <<'PYEOF'
import re
xml=open('shots/08-picker-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL picker landscape tetap kebuka','OK' if 'Pilih Port' in xml else 'PICKER HILANG')
# Baris ke-3 (Console) harus terlihat utuh di landscape 2.4.41
m=re.search(r'text="Console"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml)
if m:
    y1,y2=int(m.group(2)),int(m.group(4))
    print(f'HASIL baris Console landscape y={y1}..{y2}', 'OK' if y2<=540 else 'KEPOTONG')
else:
    print('HASIL baris Console landscape TIDAK TERLIHAT')
PYEOF
echo "== ketuk luar dialog menutup picker =="
tap 60 270 3
shot 09-picker-ditutup-luar; dump 09-picker-ditutup-luar
python3 - <<'PYEOF'
xml=open('shots/09-picker-ditutup-luar.xml',encoding='utf-8',errors='ignore').read()
print('HASIL ketuk luar menutup picker','OK' if 'Pilih Port' not in xml else 'PICKER MASIH KEBUKA')
PYEOF
echo "== balik portrait, kabeli manual sampai tuntas =="
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 10-portrait-lagi; dump 10-portrait-lagi
close_nextstep
tap 180 350 3
shot 11-picker-lagi; dump 11-picker-lagi
python3 - <<'PYEOF'
xml=open('shots/11-picker-lagi.xml',encoding='utf-8',errors='ignore').read()
print('HASIL picker kebuka lagi sesudah ditutup luar','OK' if 'Pilih Port' in xml else 'CEK SCREENSHOT 11')
PYEOF
tap_text "Gi0/0" 3
shot 12-sumber-dipilih; dump 12-sumber-dipilih
tap 380 350 3
shot 13-picker-tujuan; dump 13-picker-tujuan
tap_text "Fa0/1" 3
sleep 4
shot 14-terkabel; dump 14-terkabel
close_nextstep
shot 15-akhir; dump 15-akhir
python3 - <<'PYEOF'
xml=open('shots/14-terkabel.xml',encoding='utf-8',errors='ignore').read()
print('HASIL kabel manual terpasang','OK' if ('Terkabel' in xml or 'Terhubung' in xml) else 'CEK SCREENSHOT 14')
PYEOF
echo "SELESAI"
