# Tes Netly 2.4.84: petunjuk gulir Welcome (pill Gulir untuk baca + gradasi) tampil saat kartu terpotong, hilang di dasar, posisi baca per tab selamat. Manual, tanpa .npt.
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

check_label_pos() {
  # $1=xml: bounds label PC0/Switch0 + posisi label Switch0 relatif
  # titik taruh y=700 (label di atas ikon => bounds label berakhir
  # di atas titik itu; kamera reveal bisa menggeser, jadi ini
  # petunjuk saja — garis penunjuknya dinilai dari screenshot).
  python3 - "$1" <<'PYEOF5'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
nodes = [(m.group(1).strip(),) + tuple(map(int, m.groups()[1:]))
         for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)]
for name in ('PC0', 'PC-PT', 'Switch0', '2950-24'):
    hit = [n for n in nodes if n[0] == name]
    if hit:
        t, x1, y1, x2, y2 = hit[0]
        print(f"BOUNDS label '{t}' x{x1}..{x2} y{y1}..{y2}")
        print(f"HASIL label {t} ketemu OK")
    else:
        print(f"HASIL label {name} TIDAK KETEMU CEK MANUAL")
sw = [n for n in nodes if n[0] == 'Switch0']
if sw:
    y1, y2 = sw[0][2], sw[0][4]
    if y2 < 700:
        print("HASIL label Switch0 di atas titik taruh (potensi label-atas) OK")
    elif y1 > 700:
        print("HASIL label Switch0 di bawah titik taruh CEK MANUAL")
    else:
        print("HASIL label Switch0 sejajar titik taruh CEK MANUAL")
print("HASIL garis penunjuk label atas CEK MANUAL dari screenshot 05-switch-rendah")
PYEOF5
}


check_pc0_bebas_pill() {
  # $1=xml sesudah Switch0 ditaruh. Ikon PC0 tidak punya node
  # aksesibilitas sendiri, jadi persegi ikon diperkirakan dari
  # bounds label PC0: ikon di atas label (run#190 label PC0
  # y307..326 tapi ikonnya di balik pill y177..243 karena
  # label digeser turun mesin label; di 04-pc-tengah-atas
  # label y360 ikon y~305..355). Persegi pill = bounds teks
  # pill diperluas ke permukaan aslinya (tombol X di kanan).
  python3 - "$1" <<'PYEOF6'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
nodes = [(m.group(1).strip(),) + tuple(map(int, m.groups()[1:]))
         for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)]
pc = [n for n in nodes if n[0] == 'PC0']
pill = [n for n in nodes if n[0].startswith('Berikutnya')]
if not pc:
    print("CEK ikon PC0 GAGAL label PC0 tidak ketemu")
    raise SystemExit
_, lx1, ly1, lx2, ly2 = pc[0]
cx = (lx1 + lx2) // 2
icon = (cx - 38, ly1 - 80, cx + 38, ly1 - 5)
print(f"CEK label PC0 x{lx1}..{lx2} y{ly1}..{ly2} perkiraan ikon x{icon[0]}..{icon[2]} y{icon[1]}..{icon[3]}")
if not pill:
    print("CEK ikon PC0 bebas pill OK (pill tidak tampil)")
    raise SystemExit
_, px1, py1, px2, py2 = pill[0]
surf = (px1 - 18, py1 - 15, px2 + 72, py2 + 12)
print(f"CEK pill '{pill[0][0]}' teks x{px1}..{px2} y{py1}..{py2} permukaan~x{surf[0]}..{surf[2]} y{surf[1]}..{surf[3]}")
overlap_x = min(icon[2], surf[2]) - max(icon[0], surf[0])
overlap_y = min(icon[3], surf[3]) - max(icon[1], surf[1])
if overlap_x > 0 and overlap_y > 0:
    print(f"CEK ikon PC0 bebas pill GAGAL tumpang tindih {overlap_x}x{overlap_y}px (run#190 terulang)")
else:
    print("CEK ikon PC0 bebas pill OK")
PYEOF6
}


check_hint() {
  # $1=xml $2=label $3=harus-ada|harus-hilang
  if grep -q 'Gulir untuk baca' "$1"; then ada=1; else ada=0; fi
  if [ "$3" = "harus-ada" ] && [ "$ada" = "1" ]; then echo "CEK pill gulir $2 OK tampil";
  elif [ "$3" = "harus-hilang" ] && [ "$ada" = "0" ]; then echo "CEK pill gulir $2 OK hilang";
  else echo "CEK pill gulir $2 GAGAL (ada=$ada, mau $3) CEK MANUAL"; fi
}

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
check_hint shots/01-welcome.xml "halaman Aplikasi awal" harus-ada
echo "== ketuk pill gulir =="
tap_text "Gulir untuk baca" 3
shot 02-sesudah-ketuk-pill; dump 02-sesudah-ketuk-pill
if grep -q 'Winbox v3 Klasik' shots/02-sesudah-ketuk-pill.xml; then echo "CEK ketuk pill menggulir ke kartu berikutnya OK"; else echo "CEK ketuk pill CEK MANUAL dari screenshot 02"; fi
echo "== gulir sampai dasar (swipe naik 3x) =="
adb shell input swipe 270 620 270 320 300; sleep 2
adb shell input swipe 270 620 270 320 300; sleep 2
adb shell input swipe 270 620 270 320 300; sleep 2
shot 03-dasar-aplikasi; dump 03-dasar-aplikasi
check_hint shots/03-dasar-aplikasi.xml "dasar halaman Aplikasi" harus-hilang
if grep -q 'Siap Praktik di Mana Saja' shots/03-dasar-aplikasi.xml; then echo "CEK kartu terakhir Aplikasi terbaca OK"; else echo "CEK kartu terakhir CEK MANUAL dari screenshot 03"; fi
echo "== pindah tab Tujuan: pill harus tampil lagi (state per halaman) =="
tap_text "Tujuan" 3
shot 04-tab-tujuan; dump 04-tab-tujuan
check_hint shots/04-tab-tujuan.xml "tab Tujuan awal" harus-ada
echo "== balik tab Aplikasi: posisi dasar selamat, pill tetap hilang =="
tap_text "Aplikasi" 3
shot 05-balik-aplikasi; dump 05-balik-aplikasi
check_hint shots/05-balik-aplikasi.xml "balik Aplikasi posisi dasar" harus-hilang
echo "== landscape Welcome =="
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 3
shot 06-welcome-landscape; dump 06-welcome-landscape
echo "CEK landscape CEK MANUAL dari screenshot 06"
adb shell settings put system user_rotation 0
sleep 3
adb shell settings put system accelerometer_rotation 1
echo "== masuk workspace, taruh PC-PT manual =="
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 07-workspace; dump 07-workspace
if grep -q 'Lanjut' shots/07-workspace.xml; then tap_text "Lewati" 3; shot 07-workspace; dump 07-workspace; fi
place_model "PC-PT" "PC-PT" 270 400 "08"
close_nextstep
shot 09-pc-ditaruh; dump 09-pc-ditaruh
check_bounds "PC0" shots/09-pc-ditaruh.xml 540
echo "SELESAI"
