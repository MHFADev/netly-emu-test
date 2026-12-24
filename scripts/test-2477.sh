# Tes Netly 2.4.77: pill PDU menyebut sumber + badge SUMBER PDU, PDU-diri ditolak, ketuk LABEL PC1 jadi tujuan, PDU kedua = 2 event. Manual, tanpa .npt.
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

measure_panel() {
  python3 - "$1" "$2" <<'PYEOF'
import re, sys
path, tag = sys.argv[1], sys.argv[2]
xml=open(path,encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'text="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    nodes.append((m.group(1).strip(),)+tuple(map(int,m.groups()[1:])))
for t,x1,y1,x2,y2 in nodes:
    if 'Event List' in t or t in ('Auto Play','Lipat','End Devices','Kabel') or 'ICMP' in t or 'PC0'==t or 'PC1'==t:
        print(f"BOUNDS {tag} '{t}' x{x1}..{x2} y{y1}..{y2}")
events=[n for n in nodes if 'ICMP' in n[0]]
dock=[n for n in nodes if n[0]=='End Devices']
if events and dock:
    gap=dock[0][2]-max(e[4] for e in events)
    print(f"HASIL {tag} jarak baris event terbawah ke dock {gap}px", "OK ramping" if gap<90 else "MASIH RUANG KOSONG")
PYEOF
}

tap_icon_smart() {
  local name="$1" expect="$2"
  local attempt
  for attempt in atas bawah; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q "$expect" /tmp/ui.xml; then echo "TAP_ICON_SMART '$name' harapan sudah ada"; return; fi
    local coords
    coords=$(python3 - "$name" "$attempt" <<'PYEOF2'
import re, sys
name, attempt = sys.argv[1], sys.argv[2]
xml=open('/tmp/ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()==name:
        x1,y1,x2,y2=map(int,m.groups()[1:])
        if attempt=='atas': print((x1+x2)//2, max(y1-35,160))
        else: print((x1+x2)//2, y2+55)
        break
PYEOF2
)
    if [ -n "$coords" ]; then echo "TAP_ICON_SMART '$name' $attempt -> $coords"; adb shell input tap $coords; else echo "TAP_ICON_SMART GAGAL '$name'"; return; fi
    sleep 1
  done
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q "$expect" /tmp/ui.xml; then echo "TAP_ICON_SMART '$name' OK"; else echo "TAP_ICON_SMART '$name' harapan '$expect' belum ketemu"; fi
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
place_model "PC-PT" "PC-PT" 270 470 "04"
close_nextstep
set_ip "PC0" "192.168.1.2" "05"
set_ip "PC1" "192.168.1.3" "06"
echo "== kabel Otomatis PC0 -> PC1 (ketuk label PC1) =="
tap_text "End Devices" 3
tap_text "Kabel" 3
shot 07-katalog-kabel; dump 07-katalog-kabel
tap_text "Otomatis" 3
tap_icon_smart "PC0" "ketuk tujuan"
shot 08-kabel-sumber; dump 08-kabel-sumber
tap_label "PC1" 4
shot 09-terkabel; dump 09-terkabel
if grep -q "Terhubung" shots/09-terkabel.xml; then echo "HASIL kabel via label PC1 OK"; else echo "HASIL kabel CEK MANUAL"; fi
sleep 6
echo "== PDU: pill sumber + badge + diri ditolak =="
tap_text "Realtime" 4
tap_text "Kirim Simple PDU" 3
shot 10-pdu-pill-sumber; dump 10-pdu-pill-sumber
if grep -q "ketuk perangkat sumber" shots/10-pdu-pill-sumber.xml; then echo "HASIL pill tahap sumber OK"; else echo "HASIL pill tahap sumber CEK MANUAL"; fi
tap_icon "PC0" 3
shot 11-pdu-sumber-dipilih; dump 11-pdu-sumber-dipilih
if grep -q "SUMBER PDU" shots/11-pdu-sumber-dipilih.xml; then echo "HASIL badge SUMBER PDU OK"; else echo "HASIL badge SUMBER PDU CEK MANUAL"; fi
sleep 8
shot 12-pdu-pill-tujuan; dump 12-pdu-pill-tujuan
if grep -q "PDU dari PC0" shots/12-pdu-pill-tujuan.xml; then echo "HASIL pill menyebut sumber PC0 OK"; else echo "HASIL pill menyebut sumber CEK MANUAL"; fi
tap_icon "PC0" 4
shot 13-pdu-diri; dump 13-pdu-diri
if grep -q "sendiri" shots/13-pdu-diri.xml; then echo "HASIL PDU-diri ditolak OK"; else echo "HASIL PDU-diri CEK MANUAL"; fi
echo "== lanjut: ketuk LABEL PC1 jadi tujuan =="
tap_label "PC1" 5
shot 14-pdu-1-event; dump 14-pdu-1-event
measure_panel shots/14-pdu-1-event.xml "1-event"
if grep -qE "PDU berhasil|PDU gagal" shots/14-pdu-1-event.xml; then echo "HASIL PDU lanjut via label PC1 OK"; else echo "HASIL PDU lanjut CEK MANUAL"; fi
echo "== PDU kedua PC1 -> PC0: daftar 2 event =="
tap_text "Kirim Simple PDU" 3
tap_label "PC1" 3
tap_icon "PC0" 5
shot 15-pdu-2-event; dump 15-pdu-2-event
measure_panel shots/15-pdu-2-event.xml "2-event"
if grep -q "Event List (2)" shots/15-pdu-2-event.xml; then echo "HASIL daftar 2 event OK"; else echo "HASIL daftar 2 event CEK MANUAL"; fi
echo "SELESAI"
