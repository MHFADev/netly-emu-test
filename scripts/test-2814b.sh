# Tes Netly 2.8.14: WAN Frame Relay spoke-ke-spoke lewat hub, manual TANPA .npt.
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
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; sleep "$wait_s"; return 0; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; sleep "$wait_s"; return 1; fi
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





# Ketuk ISI field berlabel (bukan labelnya): tap_text pada label
# "Password Peer (bila ada)" yang membungkus 2 baris mendarat di
# label, fokus tetap di field IP sebelumnya sehingga password
# terketik menempel di IP (temuan run#239: 127.0.0.1rahasia).
# tap_field mengetuk titik di dalam field dekat dasar label
# (run#240: y2+36 mendarat 12px di bawah field, fokus tak pindah).
tap_field() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PYEOF'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if label.lower() in m.group(1).lower():
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print((x1 + x2) // 2, y2 - 10)
        break
PYEOF
)
  if [ -n "$coords" ]; then echo "TAP_FIELD '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_FIELD GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}

# Gulir isi dialog Multiuser (kontennya panjang, portrait 540x960).

# Tutup keyboard HANYA bila sedang tampil (back saat keyboard tutup
# menutup dialog -> temuan run#231: sesudah itu skrip nyasar ke home).
hide_keyboard() {
  if adb shell dumpsys input_method 2>/dev/null | grep -q "mInputShown=true"; then
    echo "keyboard tampil, tutup via back"; key 4 2
  else
    echo "keyboard tidak tampil, back dilewati"
  fi
}
# Pastikan dialog Multiuser terbuka; buka lagi lewat menu bila tertutup
# (sesi Listen/Connect dipegang controller, tidak ikut putus).
ensure_dialog() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q "Multiuser (Peer)" /tmp/ui.xml && grep -q "Tutup" /tmp/ui.xml; then
    echo "dialog Multiuser masih terbuka"
  else
    echo "dialog tertutup, buka lagi lewat menu"
    tap 497 82 2
    adb shell input swipe 360 300 360 750 400; sleep 2
    adb shell input swipe 360 300 360 750 400; sleep 2
    tap_text "Multiuser (Peer)" 3
  fi
}

scroll_dialog() { adb shell input swipe 270 680 270 320 400; sleep 2; }
scroll_dialog_up() { adb shell input swipe 270 450 270 730 500; sleep 2; }

# Cek teks ada di dump terakhir: HASIL OK/GAGAL jujur.
check_text() {
  local xml="$1" needle="$2" label="$3"
  if grep -qF "$needle" "shots/$xml.xml"; then echo "HASIL $label OK"; else echo "HASIL $label GAGAL teks '$needle' tidak ketemu CEK MANUAL screenshot $xml"; fi
}



open_inspector() {
  local name="$1" tag="$2"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Simpan Panjang' /tmp/ui.xml; then echo "dialog kabel terbuka, tutup dulu"; tap_text "Tutup" 3; fi
  tap_device "$name" 3
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if ! grep -q 'text="Physical"' /tmp/ui.xml; then
    echo "inspector $name belum kebuka, ketuk label lagi"
    tap_text "$name" 3
  fi
  shot "$tag"; dump "$tag"
  check_text "$tag" "Physical" "inspector $name kebuka"
}
close_inspector() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Physical"' /tmp/ui.xml; then key 4 2; else echo "inspector tidak terbuka, jangan tekan back"; fi
}

# Ketuk teks; bila belum tampil, gulir dialog ke atas lalu coba lagi.
tap_scroll() {
  # Ketuk hanya bila pusat tombol di zona aman (y 150-680): tombol di
  # bawah lipatan ketutup pesan nempel bawah (run#282 macet di Kupas).
  local label="$1" i coords x y prev_y=0
  for i in 1 2 3 4 5 6; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    coords=$(python3 - "$label" <<'PYEOF'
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
PYEOF
)
    if [ -z "$coords" ]; then echo "TAP_SCROLL '$label' belum tampil, gulir"; scroll_dialog; continue; fi
    x=${coords% *}; y=${coords#* }
    if [ "$y" -ge 150 ] && [ "$y" -le 680 ]; then echo "TAP_SCROLL '$label' -> $coords"; adb shell input tap "$x" "$y"; sleep 3; return 0; fi
    if [ "$y" -eq "$prev_y" ] && [ "$y" -le 800 ]; then echo "TAP_SCROLL '$label' mentok di y=$y (sudah dasar gulir), ketuk apa adanya"; adb shell input tap "$x" "$y"; sleep 3; return 0; fi
    prev_y=$y
    echo "TAP_SCROLL '$label' di y=$y luar zona aman, gulir"
    if [ "$y" -gt 680 ]; then scroll_dialog; else scroll_dialog_up; fi
  done
  echo "TAP_SCROLL GAGAL '$label'"; return 1
}


tap_exact_scroll() {
  local label="$1" i coords x y
  for i in 1 2 3 4 5 6; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    coords=$(python3 - "$label" <<'PYEOF'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        print((int(m.group(2))+int(m.group(4)))//2, (int(m.group(3))+int(m.group(5)))//2); break
PYEOF
)
    if [ -z "$coords" ]; then echo "TAP_EXACT '$label' belum tampil, gulir"; scroll_dialog_up; continue; fi
    x=${coords% *}; y=${coords#* }
    if [ "$y" -ge 120 ] && [ "$y" -le 800 ]; then echo "TAP_EXACT '$label' -> $coords"; adb shell input tap "$x" "$y"; sleep 3; return 0; fi
    echo "TAP_EXACT '$label' di y=$y, gulir"; scroll_dialog_up
  done
  echo "TAP_EXACT GAGAL '$label'"; return 1
}


tap_exact_down() {
  local label="$1" i coords x y prev_y=0
  for i in 1 2 3 4 5 6; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    coords=$(python3 - "$label" <<'PYEOF'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        print((int(m.group(2))+int(m.group(4)))//2, (int(m.group(3))+int(m.group(5)))//2); break
PYEOF
)
    if [ -z "$coords" ]; then echo "TAP_EXACT_DOWN '$label' belum tampil, gulir turun"; scroll_dialog; continue; fi
    x=${coords% *}; y=${coords#* }
    if [ "$y" -ge 120 ] && [ "$y" -le 790 ]; then echo "TAP_EXACT_DOWN '$label' -> $coords"; adb shell input tap "$x" "$y"; sleep 3; return 0; fi
    if [ "$y" -eq "$prev_y" ]; then echo "TAP_EXACT_DOWN '$label' mentok y=$y ketuk apa adanya"; adb shell input tap "$x" "$y"; sleep 3; return 0; fi
    prev_y=$y
    echo "TAP_EXACT_DOWN '$label' di y=$y, gulir turun"; scroll_dialog
  done
  echo "TAP_EXACT_DOWN GAGAL '$label'"; return 1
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

echo "== taruh hub Router0, cloud, spoke Router1+Router2 manual =="
place_model "PT-Router" "PT-Router" 90 380 "03"
place_model "FrameRelay" "Cloud-PT (FrameRelay)" 250 380 "04"
place_model "PT-Router" "PT-Router" 420 340 "05"
place_model "PT-Router" "PT-Router" 420 520 "06"
shot 07-empat-perangkat; dump 07-empat-perangkat
check_text 07-empat-perangkat "Router0" "hub tampil"
check_text 07-empat-perangkat "Router2" "spoke2 tampil"

cable_serial() {
  # $1 dari $2 port-dari $3 ke $4 port-ke $5 tag
  tap_text "ketuk buka" 3
  tap_text "Kabel" 3
  tap_text "Serial DCE" 3
  tap_device "$1" 3
  shot "$5-port-dari"; dump "$5-port-dari"
  tap_text "$2" 3
  tap_device "$3" 3
  shot "$5-port-ke"; dump "$5-port-ke"
  tap_text "$4" 3
  shot "$5-terkabel"; dump "$5-terkabel"
  tap_text "Batal" 2
  close_nextstep
}
echo "== kabel hub-cloud, cloud-spoke1, cloud-spoke2 =="
cable_serial "Router0" "Se2/0" "FrameRelay0" "Se0" "08"
cable_serial "FrameRelay0" "Se1" "Router1" "Se2/0" "09"
cable_serial "FrameRelay0" "Se2" "Router2" "Se2/0" "10"
shot 11-workspace-terkabel; dump 11-workspace-terkabel

echo "== CLI hub multipoint map dua spoke =="
open_inspector "Router0" "12-inspector-hub"
tap_text "CLI" 3
cli_enter "enable"
cli_enter "configure terminal"
cli_enter "interface Serial2/0"
cli_enter "encapsulation frame-relay"
cli_enter "no frame-relay inverse-arp"
cli_enter "no shutdown"
cli_enter "exit"
cli_enter "interface Serial2/0.1 multipoint"
cli_enter "ip address 10.0.0.1 255.255.255.0"
cli_enter "frame-relay map ip 10.0.0.2 102 broadcast"
cli_enter "frame-relay map ip 10.0.0.3 103 broadcast"
cli_enter "end"
shot 13-cli-hub; dump 13-cli-hub
hide_keyboard
close_inspector

spoke_config() {
  # $1 nama $2 ip
  open_inspector "$1" "14-inspector-$1"
  tap_text "CLI" 3
  cli_enter "enable"
  cli_enter "configure terminal"
  cli_enter "interface Serial2/0"
  cli_enter "ip address $2 255.255.255.0"
  cli_enter "encapsulation frame-relay"
  cli_enter "no frame-relay inverse-arp"
}
echo "== CLI spoke1 map hub saja (DLCI 201) =="
spoke_config "Router1" "10.0.0.2"
cli_enter "frame-relay map ip 10.0.0.1 201 broadcast"
cli_enter "no shutdown"
cli_enter "end"
hide_keyboard
close_inspector
echo "== CLI spoke2 map hub saja (DLCI 301) =="
spoke_config "Router2" "10.0.0.3"
cli_enter "frame-relay map ip 10.0.0.1 301 broadcast"
cli_enter "no shutdown"
cli_enter "end"
hide_keyboard
close_inspector

echo "== dua PVC di Config cloud: Se0/102-Se1/201 dan Se0/103-Se2/301 =="
open_inspector "FrameRelay0" "15-inspector-cloud"
tap_text "Config" 3
shot 16-config-cloud; dump 16-config-cloud
check_text 16-config-cloud "PVC Frame Relay" "seksi PVC tampil"
tap_scroll "DLCI lokal router sisi A"
type_text "102"
hide_keyboard
tap_scroll "DLCI lokal router sisi B"
type_text "201"
hide_keyboard
tap_scroll "Tambah PVC"
shot 17-pvc1; dump 17-pvc1
check_text 17-pvc1 "DLCI 102" "PVC pertama ditambah"
echo "-- PVC kedua: port B diganti Se2 --"
scroll_dialog_up
scroll_dialog_up
scroll_dialog_up
shot 18-form-pvc2; dump 18-form-pvc2
# Chip port sisi B: ketuk Se2 yang tampil sesudah label Port cloud sisi B.
python3 - <<'PYEOF'
import re
xml=open('shots/18-form-pvc2.xml',encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    nodes.append((m.group(1).strip(),(int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2))
label_y=[y for t,x,y in nodes if t=='Port cloud sisi B']
se2=[(x,y) for t,x,y in nodes if t=='Se2' and (not label_y or y>label_y[0])]
print(se2[0][0],se2[0][1]) if se2 else print('')
PYEOF
SE2XY=$(python3 - <<'PYEOF'
import re
xml=open('shots/18-form-pvc2.xml',encoding='utf-8',errors='ignore').read()
nodes=[]
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    nodes.append((m.group(1).strip(),(int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2))
label_y=[y for t,x,y in nodes if t=='Port cloud sisi B']
se2=[(x,y) for t,x,y in nodes if t=='Se2' and (not label_y or y>label_y[0])]
print(se2[0][0],se2[0][1]) if se2 else print('')
PYEOF
)
echo "chip Se2 sisi B -> $SE2XY"
if [ -n "$SE2XY" ]; then adb shell input tap $SE2XY; sleep 2; fi
tap_scroll "DLCI lokal router sisi A"
type_text "103"
hide_keyboard
tap_scroll "DLCI lokal router sisi B"
type_text "301"
hide_keyboard
shot 19-pvc2-terisi; dump 19-pvc2-terisi
tap_scroll "Tambah PVC"
shot 20-pvc2; dump 20-pvc2
check_text 20-pvc2 "DLCI 103" "PVC kedua DLCI 103 tampil"
check_text 20-pvc2 "DLCI 301" "PVC kedua DLCI 301 tampil"
close_inspector

echo "== ping spoke1 ke hub jalan, ke spoke2 GAGAL tanpa map peer =="
open_inspector "Router1" "21-inspector-r1"
tap_text "CLI" 3
cli_enter "ping 10.0.0.1"
sleep 4
shot 22-ping-hub; dump 22-ping-hub
check_text 22-ping-hub "100 percent" "ping spoke1 ke hub sukses"
cli_enter "ping 10.0.0.3"
sleep 4
shot 23-ping-spoke-tanpa-map; dump 23-ping-spoke-tanpa-map
check_text 23-ping-spoke-tanpa-map "belum punya frame-relay map ip 10.0.0.3" "ping antar-spoke ditolak beralasan map peer"
hide_keyboard
close_inspector

echo "== tambah map peer via DLCI hub di dua spoke =="
open_inspector "Router1" "24-inspector-r1-map"
tap_text "CLI" 3
cli_enter "configure terminal"
cli_enter "interface Serial2/0"
cli_enter "frame-relay map ip 10.0.0.3 201 broadcast"
cli_enter "end"
cli_enter "show frame-relay map"
shot 25-map-r1; dump 25-map-r1
check_text 25-map-r1 "10.0.0.3" "map peer tampil di show frame-relay map spoke1"
hide_keyboard
close_inspector
open_inspector "Router2" "26-inspector-r2-map"
tap_text "CLI" 3
cli_enter "configure terminal"
cli_enter "interface Serial2/0"
cli_enter "frame-relay map ip 10.0.0.2 301 broadcast"
cli_enter "end"
hide_keyboard
close_inspector

echo "== ping antar-spoke lewat hub sekarang sukses dua arah =="
open_inspector "Router1" "27-inspector-r1-ping"
tap_text "CLI" 3
cli_enter "ping 10.0.0.3"
sleep 4
shot 28-ping-spoke-sukses; dump 28-ping-spoke-sukses
check_text 28-ping-spoke-sukses "100 percent" "ping spoke1 ke spoke2 lewat hub sukses"
hide_keyboard
close_inspector
open_inspector "Router2" "29-inspector-r2-ping"
tap_text "CLI" 3
cli_enter "ping 10.0.0.2"
sleep 4
shot 30-ping-balik; dump 30-ping-balik
check_text 30-ping-balik "100 percent" "ping spoke2 ke spoke1 lewat hub sukses"
hide_keyboard
close_inspector
shot 31-workspace-akhir; dump 31-workspace-akhir
adb logcat -d 2>/dev/null | grep -A 25 -iE "FATAL EXCEPTION" | head -40 || true
echo "SELESAI"
