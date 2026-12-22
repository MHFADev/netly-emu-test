# Tes Netly 2.4.29: chip kategori terpilih bebas gradasi+penanda kiri (temuan run#122 MikroTik RB pudar) + verifikasi penanda kiri chip cepat (swipe y chip dock) + sapuan dock fokus menaruh. Manual, tanpa .npt.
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
if grep -q 'Lanjut' shots/01-workspace.xml; then tap_text "Lewati" 3; shot 01-workspace; dump 01-workspace; fi
# Taruh RB750Gr3 manual: kategori dock ikut MikroTik RB.
place_model "RB750Gr3" "RB750Gr3" 270 320 "02"
close_nextstep
sleep 2
tap_text "ketuk buka" 3
shot 03-dock-mikrotik; dump 03-dock-mikrotik
python3 - <<'PYEOF'
import re
xml=open('shots/03-dock-mikrotik.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()=='MikroTik RB':
        x1,y1,x2,y2=map(int,m.groups()[1:])
        print('CHIP MikroTik RB bounds',x1,y1,x2,y2)
        # padding dock 16dp=24px + gradasi 40dp=60px + jarak 8dp=12px -> tepi kiri chip >= ~96px
        print('HASIL chip MikroTik bebas gradasi','OK' if x1>=84 else 'CEK SCREENSHOT 03')
        break
else:
    print('HASIL chip MikroTik bebas gradasi CEK MANUAL tidak ketemu')
PYEOF
# Geser baris kategori ke kiri lalu ketuk IoT: chip terpilih jauh juga harus bebas gradasi.
CATY=$(python3 - <<'PYEOF'
import re
xml=open('shots/03-dock-mikrotik.xml',encoding='utf-8',errors='ignore').read()
ys=[]
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip() in ('Hubs','WAN','ASA','MikroTik RB'):
        ys.append((int(m.group(3))+int(m.group(5)))//2)
print(ys[0] if ys else '')
PYEOF
)
echo "CATY=$CATY"
if [ -n "$CATY" ]; then adb shell input swipe 450 "$CATY" 90 "$CATY" 400; sleep 2; fi
shot 04-kategori-digeser; dump 04-kategori-digeser
tap_text "IoT" 3
shot 05-dock-iot; dump 05-dock-iot
python3 - <<'PYEOF'
import re
xml=open('shots/05-dock-iot.xml',encoding='utf-8',errors='ignore').read()
found=False
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()=='IoT':
        x1,y1,x2,y2=map(int,m.groups()[1:])
        print('CHIP IoT bounds',x1,y1,x2,y2)
        print('HASIL chip IoT bebas gradasi','OK' if x1>=84 and x2<=540 else 'CEK SCREENSHOT 05')
        found=True
        break
if not found: print('HASIL chip IoT CEK MANUAL tidak ketemu')
print('HEADER IoT', 'OK' if 'IoT &amp; Smart Home' in xml or 'IoT & Smart Home' in xml else 'CEK MANUAL')
PYEOF
# Isi chip Terakhir: 5 model lagi manual supaya baris chip cepat meluber.
place_model "1941" "1941" 120 300 "06"
close_nextstep
place_model "PC-PT" "PC-PT" 420 300 "07"
close_nextstep
place_model "Server-PT" "Server-PT" 120 480 "08"
close_nextstep
place_model "2960-24TT" "2960-24TT" 270 480 "09"
close_nextstep
place_model "Laptop-PT" "Laptop-PT" 420 480 "10"
close_nextstep
sleep 2
tap_text "ketuk buka" 3
shot 11-dock-chip-cepat; dump 11-dock-chip-cepat
python3 - <<'PYEOF'
import re
xml=open('shots/11-dock-chip-cepat.xml',encoding='utf-8',errors='ignore').read()
marks=[m.group(1) for m in re.finditer(r'text="([›‹])"',xml)]
print('PENANDA chip cepat awal',marks)
print('HASIL penanda kanan chip cepat','OK' if '›' in marks else 'CEK SCREENSHOT 11')
PYEOF
# Geser baris chip cepat: y dari chip model di baris dock (y terbesar), bukan label kanvas.
CHIPY=$(python3 - <<'PYEOF'
import re
xml=open('shots/11-dock-chip-cepat.xml',encoding='utf-8',errors='ignore').read()
best=None
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip() in ('1941','PC-PT','Server-PT','2960-24TT','Laptop-PT','RB750Gr3','2950-24'):
        cy=(int(m.group(3))+int(m.group(5)))//2
        if best is None or cy>best: best=cy
print(best if best else '')
PYEOF
)
echo "CHIPY=$CHIPY"
if [ -n "$CHIPY" ]; then adb shell input swipe 450 "$CHIPY" 90 "$CHIPY" 400; sleep 2; fi
shot 12-chip-digeser; dump 12-chip-digeser
python3 - <<'PYEOF'
import re
xml=open('shots/12-chip-digeser.xml',encoding='utf-8',errors='ignore').read()
marks=[m.group(1) for m in re.finditer(r'text="([›‹])"',xml)]
print('PENANDA sesudah geser chip cepat',marks)
print('HASIL penanda kiri chip cepat','OK' if '‹' in marks else 'CEK SCREENSHOT 12')
PYEOF
# Sapuan dock fokus: ketuk chip cepat 1941 -> pill menaruh -> ketuk kanvas.
tap_text "1941" 3
shot 13-dock-fokus-pill; dump 13-dock-fokus-pill
if grep -qi 'ketuk kanvas\|menaruh\|Batal' shots/13-dock-fokus-pill.xml; then echo "HASIL dock fokus pill OK"; else echo "HASIL dock fokus pill CEK SCREENSHOT 13"; fi
tap 270 240 3
shot 14-dock-fokus-ditaruh; dump 14-dock-fokus-ditaruh
if grep -q 'Router1' shots/14-dock-fokus-ditaruh.xml; then echo "HASIL dock fokus menaruh OK"; else echo "HASIL dock fokus menaruh CEK SCREENSHOT 14"; fi
close_nextstep
shot 15-akhir; dump 15-akhir
echo "SELESAI"
