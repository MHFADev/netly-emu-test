# Tes Netly 2.4.38: dialog panjang (Activity Wizard, Pengaturan Tampilan, menu cepat) isi digulir, tombol tetap di layar landscape. Manual, tanpa .npt.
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
# Buka Katalog Aset portrait
tap_text "Cari" 4
shot 03-katalog-portrait; dump 03-katalog-portrait
check_bounds "Tutup" shots/03-katalog-portrait.xml 540
check_bounds_y "Tutup" shots/03-katalog-portrait.xml 960
# Rotasi landscape: dialog wajib menyusut, Tutup tetap terjangkau
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 04-katalog-landscape; dump 04-katalog-landscape
check_bounds "Tutup" shots/04-katalog-landscape.xml 960
check_bounds_y "Tutup" shots/04-katalog-landscape.xml 540
check_bounds "Katalog Aset &amp; Hardware 1:1" shots/04-katalog-landscape.xml 960
# Daftar perangkat wajib terlihat di landscape (temuan run#133: kosong)
check_bounds_y "1841" shots/04-katalog-landscape.xml 540
python3 - <<'PYEOF'
xml=open('shots/04-katalog-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL chip kategori landscape disembunyikan','OK' if 'Hubs &amp; Repeaters' not in xml else 'CHIP MASIH TAMPIL')
print('HASIL baris perangkat landscape terlihat','OK' if '+ Tambah' in xml else 'DAFTAR KOSONG')
PYEOF
# Tab Kabel di landscape
tap_text "Kabel" 3
shot 05-katalog-kabel-landscape; dump 05-katalog-kabel-landscape
check_bounds_y "Tutup" shots/05-katalog-kabel-landscape.xml 540
# Balik portrait: tidak boleh melebar keluar layar
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 06-katalog-portrait-lagi; dump 06-katalog-portrait-lagi
check_bounds "Tutup" shots/06-katalog-portrait-lagi.xml 540
check_bounds_y "Tutup" shots/06-katalog-portrait-lagi.xml 960
# Kembali tab Perangkat, cari 1941, taruh manual
tap_text "Perangkat" 3
tap_text "Cari:" 2
type_text "1941"
sleep 2
shot 07-cari-1941; dump 07-cari-1941
key 4 2
tap_add_for "1941"
shot 08-pill-1941; dump 08-pill-1941
tap 270 400 3
shot 09-router-ditaruh; dump 09-router-ditaruh
close_nextstep
tap_device "Router0" 3
shot 10-inspector-router; dump 10-inspector-router
python3 - <<'PYEOF'
xml=open('shots/10-inspector-router.xml',encoding='utf-8',errors='ignore').read()
print('HASIL inspector Router0 sesudah katalog rotasi','OK' if 'Physical' in xml else 'CEK SCREENSHOT 10')
PYEOF
echo "SELESAI"

long_press_device() {
  local name="$1"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PYEOF'
import re, sys
name=sys.argv[1]
xml=open('/tmp/ui.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()==name:
        x1,y1,x2,y2=map(int,m.groups()[1:])
        print((x1+x2)//2, max(y1-35,160)); break
PYEOF
)
  if [ -n "$coords" ]; then echo "LONG_PRESS '$name' -> $coords"; adb shell input swipe $coords $coords 900; else echo "LONG_PRESS GAGAL '$name'"; fi
  sleep 3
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
place_model "1941" "1941" 270 400 03
close_nextstep
shot 04-router; dump 04-router
# Activity Wizard portrait
tap_text "Menu Lainnya" 3
tap_text "Activity Wizard / Cek Hasil" 3
shot 05-activity-portrait; dump 05-activity-portrait
check_bounds "Tutup" shots/05-activity-portrait.xml 540
check_bounds_y "Tutup" shots/05-activity-portrait.xml 960
# Rotasi landscape: Tutup wajib tetap di layar, isi digulir
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 06-activity-landscape; dump 06-activity-landscape
check_bounds "Tutup" shots/06-activity-landscape.xml 960
check_bounds_y "Tutup" shots/06-activity-landscape.xml 540
check_bounds_y "Activity Wizard" shots/06-activity-landscape.xml 540
adb shell input swipe 480 380 480 220 400; sleep 2
shot 07-activity-landscape-gulir; dump 07-activity-landscape-gulir
python3 - <<'PYEOF'
xml=open('shots/07-activity-landscape-gulir.xml',encoding='utf-8',errors='ignore').read()
print('HASIL skor Activity terlihat sesudah gulir','OK' if 'Skor Kelengkapan' in xml else 'CEK SCREENSHOT 07')
PYEOF
check_bounds_y "Tutup" shots/07-activity-landscape-gulir.xml 540
tap_text "Tutup" 3
shot 08-workspace-landscape; dump 08-workspace-landscape
# Pengaturan Tampilan landscape
tap_text "Pengaturan Tampilan" 3
shot 09-pengaturan-landscape; dump 09-pengaturan-landscape
check_bounds "Selesai" shots/09-pengaturan-landscape.xml 960
check_bounds_y "Selesai" shots/09-pengaturan-landscape.xml 540
adb shell input swipe 480 380 480 220 400; sleep 2
shot 10-pengaturan-landscape-gulir; dump 10-pengaturan-landscape-gulir
check_bounds_y "Selesai" shots/10-pengaturan-landscape-gulir.xml 540
tap_text "Selesai" 3
# Balik portrait
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 11-workspace-portrait-lagi; dump 11-workspace-portrait-lagi
# Menu cepat tekan lama portrait lalu landscape
long_press_device "Router0"
shot 12-menu-cepat-portrait; dump 12-menu-cepat-portrait
check_bounds_y "Tutup" shots/12-menu-cepat-portrait.xml 960
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 13-menu-cepat-landscape; dump 13-menu-cepat-landscape
check_bounds "Tutup" shots/13-menu-cepat-landscape.xml 960
check_bounds_y "Tutup" shots/13-menu-cepat-landscape.xml 540
python3 - <<'PYEOF'
xml=open('shots/13-menu-cepat-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL menu cepat landscape ada aksi','OK' if 'Duplikat Perangkat' in xml else 'CEK SCREENSHOT 13')
PYEOF
tap_text "Tutup" 3
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 3
shot 14-akhir; dump 14-akhir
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
# Katalog portrait -> landscape: wajib kompak, daftar terlihat (regresi run#135)
tap_text "Cari" 4
shot 03-katalog-portrait; dump 03-katalog-portrait
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 04-katalog-landscape; dump 04-katalog-landscape
check_bounds "Tutup" shots/04-katalog-landscape.xml 960
check_bounds_y "Tutup" shots/04-katalog-landscape.xml 540
check_bounds_y "1841" shots/04-katalog-landscape.xml 540
python3 - <<'PYEOF'
xml=open('shots/04-katalog-landscape.xml',encoding='utf-8',errors='ignore').read()
print('HASIL chip kategori landscape disembunyikan','OK' if 'Hubs &amp; Repeaters' not in xml else 'CHIP MASIH TAMPIL')
print('HASIL baris perangkat landscape terlihat','OK' if '+ Tambah' in xml else 'DAFTAR KOSONG')
PYEOF
# Balik portrait, taruh 1941 manual
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 5
shot 05-katalog-portrait-lagi; dump 05-katalog-portrait-lagi
check_bounds "Tutup" shots/05-katalog-portrait-lagi.xml 540
tap_text "Cari:" 2
type_text "1941"
sleep 2
key 4 2
tap_add_for "1941"
tap 270 400 3
shot 06-router-ditaruh; dump 06-router-ditaruh
close_nextstep
# Activity Wizard landscape: Tutup di layar, isi digulir sampai skor
tap_text "Menu Lainnya" 3
tap_text "Activity Wizard / Cek Hasil" 3
shot 07-activity-portrait; dump 07-activity-portrait
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 5
shot 08-activity-landscape; dump 08-activity-landscape
check_bounds_y "Tutup" shots/08-activity-landscape.xml 540
adb shell input swipe 480 380 480 220 400; sleep 2
adb shell input swipe 480 380 480 220 400; sleep 2
shot 09-activity-landscape-gulir; dump 09-activity-landscape-gulir
python3 - <<'PYEOF'
xml=open('shots/09-activity-landscape-gulir.xml',encoding='utf-8',errors='ignore').read()
print('HASIL skor Activity terlihat sesudah gulir','OK' if 'Skor Kelengkapan' in xml else 'CEK SCREENSHOT 09')
PYEOF
check_bounds_y "Tutup" shots/09-activity-landscape-gulir.xml 540
tap_text "Tutup" 3
adb shell settings put system user_rotation 0
adb shell settings put system accelerometer_rotation 1
sleep 3
shot 10-akhir; dump 10-akhir
echo "SELESAI"
