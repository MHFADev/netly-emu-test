# Tes Netly 2.4.65: penanda gulir kanan chip kategori hilang di IoT (kategori terakhir) dock samping landscape, tetap tampil saat masih ada chip tersembunyi. Manual, tanpa .npt.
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


check_bounds() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, path, maxx = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(path, encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print(f"BOUNDS '{label}' x{x1}..{x2}/{maxx} y{y1}..{y2}", "OK" if x2 <= maxx else "KELUAR LAYAR")
        break
else:
    print(f"BOUNDS '{label}' TIDAK KETEMU")
PYEOF
}
check_bounds_y() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, path, maxy = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(path, encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print(f"BOUNDS_Y '{label}' x{x1}..{x2} y{y1}..{y2}/{maxy}", "OK" if y2 <= maxy else "KELUAR LAYAR")
        break
else:
    print(f"BOUNDS_Y '{label}' TIDAK KETEMU")
PYEOF
}
check_hint() {
  python3 - "$1" "$2" <<'PYEOF'
import re, sys
path, expect = sys.argv[1], sys.argv[2]
xml = open(path, encoding='utf-8', errors='ignore').read()
hint = None; ok_y = None
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1)
    if 'Masih ada isi di bawah' in t:
        hint = tuple(map(int, m.groups()[1:]))
    if t.strip() == 'OK':
        ok_y = int(m.group(3))
present = hint is not None
print('HASIL petunjuk gulir', 'TAMPIL' if present else 'TIDAK TAMPIL', 'harap', expect,
      'OK' if present == (expect == 'tampil') else 'TIDAK SESUAI', 'bounds', hint)
if present and ok_y is not None:
    print('HASIL petunjuk tidak menutupi OK', 'OK' if hint[3] <= ok_y else 'MENUTUPI OK', 'hint_y2', hint[3], 'ok_y1', ok_y)
if present:
    print('HASIL pill ramping pojok kanan', 'OK' if (hint[3]-hint[1]) <= 40 else 'CEK BOUNDS', 'x1', hint[0], 'tinggi_px', hint[3]-hint[1])
PYEOF
}



check_devices_above_panel() {
  python3 - "$1" <<'PYEOF'
import re, sys
path=sys.argv[1]
xml=open(path,encoding='utf-8',errors='ignore').read()
found={}
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    t=m.group(1).strip()
    if t in ('PC0','PC1') and t not in found:
        found[t]=tuple(map(int,m.groups()[1:]))
    if 'Event List' in t and 'panel' not in found:
        found['panel']=tuple(map(int,m.groups()[1:]))
print('BOUNDS sesudah Buka', found)
ok=('PC0' in found and 'PC1' in found and 'panel' in found
    and found['PC0'][3] < found['panel'][1]
    and found['PC1'][3] < found['panel'][1])
print('HASIL kedua PC utuh di atas panel sesudah Buka', 'OK' if ok else 'TERTELAN PANEL/CEK MANUAL')
PYEOF
}

# Penanda gulir kanan baris chip KATEGORI saja (baris chip
# cepat y-nya di atasnya): landscape kategori y>300,
# portrait y>640. $1 file xml, $2 harap tampil/hilang, $3 ymin.
check_category_more_hint() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
path, expect, ymin = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(path, encoding='utf-8', errors='ignore').read()
hits = []
for m in re.finditer(r'text="([\u203a\u2039])"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if int(m.group(3)) > ymin:
        hits.append((m.group(1), tuple(map(int, m.groups()[1:]))))
present = any(h[0] == '\u203a' for h in hits)
print('HASIL penanda kanan kategori', 'TAMPIL' if present else 'HILANG',
      'harap', expect, 'OK' if present == (expect == 'tampil') else 'TIDAK SESUAI', hits)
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
close_nextstep
place_model "2950-24" "2950-24" 270 470 "04"
close_nextstep
shot 05-pc-switch; dump 05-pc-switch
echo "== portrait regresi: dock Switches, Kabel pin, penanda kiri =="
tap_text "ketuk buka" 3
shot 06-dock-switches; dump 06-dock-switches
check_bounds "Kabel" shots/06-dock-switches.xml 540
check_bounds "Switches" shots/06-dock-switches.xml 540
check_category_more_hint shots/06-dock-switches.xml tampil 640
echo "== rotasi landscape dock samping =="
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 4
shot 07-landscape-switches; dump 07-landscape-switches
check_bounds "Kabel" shots/07-landscape-switches.xml 348
check_bounds "Switches" shots/07-landscape-switches.xml 333
check_category_more_hint shots/07-landscape-switches.xml tampil 300
echo "== geser chip ke IoT: irisan ASA (SA run#169) wajib tertelan gradasi =="
for i in 1 2 3 4 5 6 7 8; do adb shell input swipe 300 355 170 355 300; sleep 1; done
sleep 2
shot 08a-landscape-chip-geser; dump 08a-landscape-chip-geser
tap_text "IoT" 3
shot 08b-landscape-iot; dump 08b-landscape-iot
check_bounds "IoT" shots/08b-landscape-iot.xml 333
check_category_more_hint shots/08b-landscape-iot.xml hilang 300
check_bounds "Kabel" shots/08b-landscape-iot.xml 348
python3 - <<'PYEOF'
import re
xml=open('shots/08b-landscape-iot.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()=='IoT':
        x1,y1,x2,y2=map(int,m.groups()[1:])
        # Jendela chip mulai sesudah chip Kabel pin (~x150px);
        # chip IoT sejajar sesudah gradasi kiri: teksnya di
        # kiri jendela, bukan menempel tepi kanan (run#169
        # teks IoT x261..287, irisan SA x185..205).
        print(f"HASIL IoT landscape teks x{x1}..{x2} sejajar kiri jendela chip", 'OK' if x2<=260 else 'MASIH MENEMPEL KANAN/CEK MANUAL')
        break
else: print('HASIL IoT landscape TIDAK KETEMU')
PYEOF
echo "== geser balik ke Hubs: chip sempit lain juga sejajar kiri =="
adb shell input swipe 180 355 310 355 300; sleep 2
adb shell input swipe 180 355 310 355 300; sleep 2
shot 09a-landscape-chip-balik; dump 09a-landscape-chip-balik
tap_text "Hubs" 3
shot 09b-landscape-hubs; dump 09b-landscape-hubs
check_bounds "Hubs" shots/09b-landscape-hubs.xml 333
check_category_more_hint shots/09b-landscape-hubs.xml tampil 300
echo "== MikroTik RB landscape: chip lebar teks tetap terbaca utuh =="
adb shell input swipe 180 355 310 355 300; sleep 2
shot 10a-landscape-chip-mikrotik; dump 10a-landscape-chip-mikrotik
tap_text "MikroTik RB" 3
shot 10b-landscape-mikrotik; dump 10b-landscape-mikrotik
check_bounds "MikroTik RB" shots/10b-landscape-mikrotik.xml 333
echo "== Wireless landscape regresi run#167 =="
adb shell input swipe 180 355 310 355 300; sleep 2
shot 11a-landscape-chip-wireless; dump 11a-landscape-chip-wireless
tap_text "Wireless" 3
shot 11b-landscape-wireless; dump 11b-landscape-wireless
check_bounds "Wireless" shots/11b-landscape-wireless.xml 333
echo "== balik portrait End Devices utuh =="
adb shell settings put system user_rotation 0
sleep 4
shot 12-portrait-lagi; dump 12-portrait-lagi
adb shell input swipe 160 685 460 685 300; sleep 2
adb shell input swipe 160 685 460 685 300; sleep 2
shot 12a-chip-balik; dump 12a-chip-balik
tap_text "End Devices" 3
shot 13-dock-enddevices; dump 13-dock-enddevices
check_bounds "End Devices" shots/13-dock-enddevices.xml 540
check_category_more_hint shots/13-dock-enddevices.xml tampil 640
check_bounds "Kabel" shots/13-dock-enddevices.xml 540
echo "SELESAI"
