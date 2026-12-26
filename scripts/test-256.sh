# Tes Netly 2.5.6: pemrograman MCU/SBC manual TANPA .npt (SBC-PT baru + Motion Sensor + Smart Lamp).
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > "shots/$1.xml" 2>/dev/null; echo "DUMP $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
key() { adb shell input keyevent "$1"; sleep "${2:-1}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep 2; }

# Ketuk teks/content-desc pertama yang cocok (persis didahulukan).
tap_text() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1), m.group(2), m))
nodes.sort(key=lambda n: 0 if label.lower() in (n[0].strip().lower(), n[1].strip().lower()) else 1)
for text, desc, m in nodes:
    if label.lower() in text.lower() or label.lower() in desc.lower():
        print((int(m.group(3)) + int(m.group(5))) // 2, (int(m.group(4)) + int(m.group(6))) // 2)
        break
PY
)
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}

# Tutup pill langkah "Berikutnya/Terkabel" lewat tombol x di ujungnya.
close_nextstep() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).startswith(('Terkabel', 'Berikutnya')):
        print(int(m.group(4)) - 24, (int(m.group(3)) + int(m.group(5))) // 2)
        break
PY
)
  if [ -n "$coords" ]; then echo "TUTUP banner langkah -> $coords"; adb shell input tap $coords; else echo "banner langkah tidak ketemu"; fi
  sleep 2
}

# Ketuk "+ Tambah" sebaris model di hasil Cari katalog.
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

# Taruh model manual: Cari -> + Tambah -> ketuk kanvas di (x,y).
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

check_bounds() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, path, maxx = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(path, encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print(f"HASIL bounds '{label}' x{x1}..{x2}/{maxx} y{y1}..{y2} lebar{x2-x1}px",
              "OK" if x2 <= maxx else "GAGAL keluar layar")
        break
else:
    print(f"HASIL bounds '{label}' TIDAK KETEMU di dump CEK MANUAL screenshot")
PYEOF
}

# Baca label persen zoom mentah dari dump; nilai apa adanya.
zoom_value() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
vals = [int(v) for v in re.findall(r'text="(\d+)%"', xml)]
print(vals[0] if vals else -1)
PYEOF
}

# $1=xml $2=tahap $3=min $4=maks -> HASIL OK/GAGAL/CEK MANUAL jujur.
check_zoom_range() {
  python3 - "$1" "$2" "$3" "$4" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
tahap, lo, hi = sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
vals = [int(v) for v in re.findall(r'text="(\d+)%"', xml)]
print(f"CEK zoom {tahap}: label persen mentah={vals} target {lo}-{hi}%")
if not vals:
    print(f"HASIL zoom {tahap} CEK MANUAL label persen tidak ketemu, nilai dari screenshot")
elif lo <= vals[0] <= hi:
    print(f"HASIL zoom {tahap} OK {vals[0]}%")
else:
    print(f"HASIL zoom {tahap} GAGAL {vals[0]}% di luar {lo}-{hi}% CEK MANUAL screenshot")
PYEOF
}

# Perkecil (tombol zoom-, x0,85/ketuk, lantai app 45%) sampai <=45%.
zoom_out_to_floor() {
  local i z
  for i in 1 2 3 4 5 6 7 8; do
    dump "zoom-step-$i"
    z=$(zoom_value "shots/zoom-step-$i.xml")
    echo "zoom sebelum Perkecil ke-$i: ${z}%"
    if [ "$z" -ge 0 ] && [ "$z" -le 45 ]; then break; fi
    tap_text "Perkecil" 2
  done
  shot 05-zoom-mungil; dump 05-zoom-mungil
  check_zoom_range shots/05-zoom-mungil.xml "sebelum restore (mungil)" 0 45
}


# Ketuk kolom input CLI (EditText pertama di dump) supaya keyboard naik.
tap_cli_input() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'class="android\.widget\.EditText"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    print((int(m.group(1)) + int(m.group(3))) // 2, (int(m.group(2)) + int(m.group(4))) // 2)
    break
PY
)
  if [ -n "$coords" ]; then echo "TAP_CLI_INPUT -> $coords"; adb shell input tap $coords; else echo "TAP_CLI_INPUT GAGAL EditText tidak ketemu"; fi
  sleep 2
}

# Grid zoom: nilai PUSAT tombol (bounds dump = ikon, bukan tombol
# 44dp) + ukuran ikon 24dp=36px sesudah 2.4.92 (dulu 18dp=27px).
check_zoom_grid() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
found = {}
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    label = m.group(2).strip() or m.group(1).strip()
    if label in ('Perkecil', 'Perbesar', 'Pas ke Layar') or re.fullmatch(r'\d+%', label):
        found[label] = tuple(map(int, m.groups()[2:]))
print("CEK grid zoom bounds ikon mentah:", found)
def c(b): return ((b[0]+b[2])//2, (b[1]+b[3])//2)
minus, plus, fit = found.get('Perkecil'), found.get('Perbesar'), found.get('Pas ke Layar')
pct = next((v for k, v in found.items() if k.endswith('%')), None)
if minus and plus and pct and fit:
    cm, cp, cpc, cf = c(minus), c(plus), c(pct), c(fit)
    susunan = abs(cm[1]-cp[1]) <= 4 and cp[0]-cm[0] >= 55 and cpc[1]-cm[1] >= 55 and abs(cpc[1]-cf[1]) <= 6
    ikon = minus[2]-minus[0]
    print("HASIL grid zoom 2x2 pusat", cm, cp, cpc, cf, "OK" if susunan else "GAGAL susunan CEK MANUAL")
    print(f"HASIL ikon zoom {ikon}px", "OK 24dp" if ikon >= 33 else "GAGAL masih kecil CEK MANUAL screenshot")
else:
    print("HASIL grid zoom 2x2 CEK MANUAL tombol tidak lengkap di dump")
PYEOF
}

# Tutup dialog donasi bila tampil (memblokir inspector run#199).
close_donation() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Dukung Pengembang' /tmp/ui.xml; then
    echo "dialog donasi TAMPIL, tutup via Nanti saja"
    tap_text "Nanti saja" 3
  else
    echo "dialog donasi tidak tampil"
  fi
}


# Ketik perintah CLI lalu Enter keyboard (keyevent 66).
cli_enter() {
  tap_cli_input
  type_text "$1"
  key 66 3
}
# Ketik perintah CLI lalu tombol Kirim.
cli_kirim() {
  tap_cli_input
  type_text "$1"
  tap_text "Kirim" 3
}


# Ketuk ikon perangkat (35px di atas label nama).
tap_device() {
  local name="$1" wait_s="${2:-3}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PYEOF'
import re, sys
name = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = int(m.group(3)) - 35
        print(x, max(y, 160)); break
PYEOF
)
  if [ -n "$coords" ]; then echo "TAP_DEVICE '$name' -> $coords"; adb shell input tap $coords; else echo "TAP_DEVICE GAGAL '$name' tidak ketemu"; fi
  sleep "$wait_s"
}


# Ekstrak semua MAC dari dump XML, cetak unik terurut.
macs_in() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
print(' '.join(sorted(set(re.findall(r'(?:[0-9A-F]{2}:){5}[0-9A-F]{2}', xml)))))
PYEOF
}




# Ketuk Switch IoT di header inspector (di kanan teks IoT OFF/ON).
tap_iot_switch() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PYEOF'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="(IoT (?:OFF|ON))"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    print(m.group(1), int(m.group(4)) + 40, (int(m.group(3)) + int(m.group(5))) // 2)
    break
PYEOF
)
  echo "IOT SWITCH: $coords"
  set -- $coords
  if [ -n "$3" ]; then adb shell input tap "$3" "$4"; fi
  sleep 2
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
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; fi
close_donation
place_model "Motion Sensor" "Motion Sensor" 150 320 "03"
close_donation
close_nextstep
shot 04-motion; dump 04-motion
tap_device "MotionSensor0" 3
close_donation
shot 05-motion-inspector; dump 05-motion-inspector
tap_iot_switch
shot 06-motion-on; dump 06-motion-on
if grep -q 'IoT ON' shots/06-motion-on.xml; then echo "HASIL motion sensor ON OK"; else echo "HASIL motion sensor CEK MANUAL screenshot 06"; fi
key 4 2
place_model "Smart Lamp" "Smart Lamp" 390 320 "07"
close_donation
close_nextstep
place_model "SBC-PT" "SBC-PT" 270 520 "08"
close_donation
close_nextstep
shot 09-topologi; dump 09-topologi
tap_device "SBC0" 3
close_donation
shot 10-sbc-inspector; dump 10-sbc-inspector
tap_text "Program" 3
shot 11-programming; dump 11-programming
if grep -q 'Contoh Blink' shots/11-programming.xml; then echo "HASIL tab Programming OK"; else echo "HASIL tab Programming CEK MANUAL screenshot 11"; fi
tap_text "Jalankan" 3
shot 12-blink-jalan; dump 12-blink-jalan
if grep -q 'Program selesai' shots/12-blink-jalan.xml; then echo "HASIL blink verdict OK"; else echo "HASIL blink CEK MANUAL screenshot 12"; fi
tap_text "Contoh Sensor" 2
tap_text "Jalankan" 3
shot 13-sensor-jalan; dump 13-sensor-jalan
if grep -q 'Program selesai' shots/13-sensor-jalan.xml; then echo "HASIL sensor verdict OK"; else echo "HASIL sensor CEK MANUAL screenshot 13"; fi
# Gulir panel ke bawah buat lihat pin+log
adb shell input swipe 270 700 270 300 400; sleep 2
shot 14-pin-log; dump 14-pin-log
if grep -q 'Pin 13 OUTPUT' shots/14-pin-log.xml; then echo "HASIL pin 13 OUTPUT OK"; else echo "HASIL pin CEK MANUAL screenshot 14"; fi
if grep -q 'Sensor gerak = 1' shots/14-pin-log.xml; then echo "HASIL log sensor=1 OK"; else echo "HASIL log sensor CEK MANUAL screenshot 14"; fi
echo "SELESAI"
