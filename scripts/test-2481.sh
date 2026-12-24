# Tes Netly 2.4.81: banner hasil PDU pindah kanan-tengah sempit di kanvas Simulation pendek (tidak menelan ikon PC0), pesan tanpa total Event List, durasi 4,5 dtk. Manual, tanpa .npt.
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
        print(f"BOUNDS '{label}' x{x1}..{x2}/{maxx} y{y1}..{y2} lebar{x2-x1}px", "OK" if x2 <= maxx else "KELUAR LAYAR")
        break
else:
    print(f"BOUNDS '{label}' TIDAK KETEMU")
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
    if 'Event List' in t or t in ('Auto Play','Lipat','End Devices','Kabel') or 'ICMP' in t or t in ('PC0','PC1') or (t.endswith('s') and t[:1].isdigit()):
        print(f"BOUNDS {tag} '{t}' x{x1}..{x2} y{y1}..{y2}")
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

check_label_gap() {
  # $1=xml $2=tag: label PC0/PC1 harus di celah kiri (pusat x 140..255),
  # bebas klaster zoom kiri (x<=158 tepi) dan toolbar kanan (x>=265).
  python3 - "$1" "$2" <<'PYEOF3'
import re, sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for name in ('PC0','PC1'):
    m=None
    for mm in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
        if mm.group(1).strip()==name: m=mm; break
    if not m: print(f"HASIL label {name} {sys.argv[2]} TIDAK KETEMU CEK MANUAL"); continue
    x1,y1,x2,y2=map(int,m.groups()[1:]); cx=(x1+x2)//2
    ok = 140 <= cx <= 255
    print(f"BOUNDS label {name} {sys.argv[2]} x{x1}..{x2} y{y1}..{y2} pusat{cx}")
    print(f"HASIL label {name} {sys.argv[2]} celah-kiri {'OK' if ok else 'CEK MANUAL'}")
zm=re.search(r'text="(\d+)%"',xml)
if zm: print(f"BOUNDS zoom {sys.argv[2]} {zm.group(1)}%")
PYEOF3
}

check_banner_right() {
  # $1=xml $2=tag: banner PDU harus di sisi kanan (teks x1>=230)
  # dan label PC0+PC1 tetap ketemu selama banner tampil.
  python3 - "$1" "$2" <<'PYEOF4'
import re, sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
nodes=[(m.group(1),)+tuple(map(int,m.groups()[1:])) for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml)]
banner=[n for n in nodes if n[0].startswith('PDU berhasil')]
if not banner:
    print(f"HASIL banner {sys.argv[2]} TIDAK KETEMU CEK MANUAL")
else:
    t,x1,y1,x2,y2=banner[0]
    print(f"BOUNDS banner {sys.argv[2]} x{x1}..{x2} y{y1}..{y2} teks='{t}'")
    print(f"HASIL banner {sys.argv[2]} kanan-sempit {'OK' if x1>=230 else 'CEK MANUAL'}")
    print(f"HASIL banner {sys.argv[2]} tanpa-total-event {'OK' if 'Event List:' not in t else 'CEK MANUAL'}")
for name in ('PC0','PC1'):
    found=any(n[0].strip()==name for n in nodes)
    print(f"HASIL label {name} {sys.argv[2]} selama-banner {'OK' if found else 'TIDAK KETEMU CEK MANUAL'}")
PYEOF4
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
echo "== kabel Otomatis PC0 -> PC1 =="
tap_text "End Devices" 3
tap_text "Kabel" 3
shot 07-katalog-kabel; dump 07-katalog-kabel
tap_text "Otomatis" 3
tap_icon_smart "PC0" "ketuk tujuan"
shot 08-kabel-sumber; dump 08-kabel-sumber
tap_label "PC1" 4
shot 09-terkabel; dump 09-terkabel
if grep -q "Terhubung" shots/09-terkabel.xml; then echo "HASIL kabel OK"; else echo "HASIL kabel CEK MANUAL"; fi
sleep 6
echo "== PDU 1: PC0 -> PC1, badge SUMBER PDU utuh =="
tap_text "Realtime" 4
tap_text "Kirim Simple PDU" 3
shot 10-pdu-pill-sumber; dump 10-pdu-pill-sumber
tap_icon "PC0" 3
shot 11-pdu-sumber-dipilih; dump 11-pdu-sumber-dipilih
check_bounds "SUMBER PDU" shots/11-pdu-sumber-dipilih.xml 540
if grep -q "SUMBER PDU" shots/11-pdu-sumber-dipilih.xml; then echo "HASIL badge SUMBER PDU OK"; else echo "HASIL badge SUMBER PDU CEK MANUAL"; fi
tap_label "PC1" 2
shot 14-pdu-1-event; dump 14-pdu-1-event
measure_panel shots/14-pdu-1-event.xml "1-event"
check_label_gap shots/14-pdu-1-event.xml "1-event"
check_banner_right shots/14-pdu-1-event.xml "1-event"
if grep -q "Event List (1)" shots/14-pdu-1-event.xml; then echo "HASIL Event List (1) OK"; else echo "HASIL Event List (1) CEK MANUAL"; fi
if grep -q "lanjutkan" shots/14-pdu-1-event.xml; then echo "HASIL banner PDU masih panjang CEK MANUAL"; else echo "HASIL banner PDU pendek OK"; fi
grep -o 'PDU berhasil[^"]*' shots/14-pdu-1-event.xml | head -1
echo "== PDU 2: PC1 -> PC0, event MENUMPUK jadi 2 (2.4.78) =="
tap_text "Kirim Simple PDU" 3
tap_label "PC1" 3
shot 15-pdu2-sumber; dump 15-pdu2-sumber
check_bounds "SUMBER PDU" shots/15-pdu2-sumber.xml 540
tap_icon "PC0" 2
shot 16-pdu-2-event; dump 16-pdu-2-event
measure_panel shots/16-pdu-2-event.xml "2-event"
check_label_gap shots/16-pdu-2-event.xml "2-event"
check_banner_right shots/16-pdu-2-event.xml "2-event"
if grep -q "Event List (2)" shots/16-pdu-2-event.xml; then echo "HASIL Event List (2) MENUMPUK OK"; else echo "HASIL Event List (2) CEK MANUAL"; fi
echo "== PDU 3: PC0 -> PC1 lagi, jadi 3 =="
tap_text "Kirim Simple PDU" 3
tap_icon "PC0" 3
tap_label "PC1" 2
shot 17-pdu-3-event; dump 17-pdu-3-event
measure_panel shots/17-pdu-3-event.xml "3-event"
if grep -q "Event List (3)" shots/17-pdu-3-event.xml; then echo "HASIL Event List (3) MENUMPUK OK"; else echo "HASIL Event List (3) CEK MANUAL"; fi
check_label_gap shots/17-pdu-3-event.xml "3-event"
check_banner_right shots/17-pdu-3-event.xml "3-event"
echo "== tunggu banner PDU pudar (durasi 4,5 dtk 2.4.81) =="
sleep 6
shot 17b-pdu-3-banner-hilang; dump 17b-pdu-3-banner-hilang
check_label_gap shots/17b-pdu-3-banner-hilang.xml "3-event-banner-hilang"
if grep -q "PDU berhasil" shots/17b-pdu-3-banner-hilang.xml; then echo "HASIL banner masih tampil CEK MANUAL"; else echo "HASIL banner pudar OK"; fi
echo "== Reset mengosongkan Event List =="
tap_text "Reset Simulation" 4
shot 18-sesudah-reset; dump 18-sesudah-reset
if grep -q "belum ada event" shots/18-sesudah-reset.xml; then echo "HASIL Reset kosong OK"; else echo "HASIL Reset CEK MANUAL"; fi
sleep 7
shot 19-sesudah-reset-banner-hilang; dump 19-sesudah-reset-banner-hilang
measure_panel shots/19-sesudah-reset-banner-hilang.xml "sesudah-reset"
if grep -q "Tes koneksi pakai" shots/19-sesudah-reset-banner-hilang.xml; then echo "HASIL pill tes-koneksi BASI masih tampil CEK MANUAL"; else echo "HASIL pill tes-koneksi tidak balik OK"; fi
echo "SELESAI"
