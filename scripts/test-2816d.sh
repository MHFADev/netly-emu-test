# Tes Netly 2.8.16: Mode Select terlihat + seret kotak + pindah bersama, manual TANPA .npt.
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


# Pusat ikon perangkat dari label namanya di dump terakhir.
device_xy() {
  python3 - "$1" "$2" <<'PYEOF'
import re, sys
name, path = sys.argv[1], sys.argv[2]
xml = open(path, encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        print((int(m.group(2))+int(m.group(4)))//2, int(m.group(3))-35)
        break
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
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; fi
close_donation
shot 03-chip-select-terlihat; dump 03-chip-select-terlihat
check_text 03-chip-select-terlihat "Select" "chip Select terlihat di dock tanpa overflow"
check_text 03-chip-select-terlihat "Penggaris" "chip Penggaris tetap sejajar"

echo "== taruh 3 PC manual =="
place_model "PC-PT" "PC-PT" 110 340 "04"
place_model "PC-PT" "PC-PT" 380 340 "05"
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
if grep -q "Menaruh:" /tmp/ui.xml; then echo "masih mode menaruh, tutup pill"; tap 265 207 2; fi
close_nextstep
shot 08-empat-pc; dump 08-empat-pc
check_text 08-empat-pc "PC0" "PC0 tampil"
check_text 08-empat-pc "PC1" "PC1 tampil"

echo "== aktifkan chip Select yang terlihat (dock dibuka dulu) =="
tap_text "ketuk buka" 3
shot 08b-dock-terbuka; dump 08b-dock-terbuka
check_text 08b-dock-terbuka "Select" "chip Select terlihat sesudah dock dibuka"
tap_text "Select" 3
tap 495 545 2
shot 09-mode-select; dump 09-mode-select
check_text 09-mode-select "Mode Select: seret kotak" "pill petunjuk Mode Select tampil"
check_text 09-mode-select "Seret kotak atau ketuk perangkat" "bar seleksi petunjuk seret kotak"

echo "== seret kotak memilih PC0+PC1 saja (screenshot tengah seret) =="
BOX=$(python3 - <<'PYEOF'
import re
xml=open('shots/09-mode-select.xml',encoding='utf-8',errors='ignore').read()
pos={}
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip() in ('PC0','PC1'):
        pos[m.group(1).strip()]=((int(m.group(2))+int(m.group(4)))//2,(int(m.group(3))+int(m.group(5)))//2)
import sys; print('POS',pos,file=sys.stderr)
x1=max(10,min(pos['PC0'][0],pos['PC1'][0])-75)
y1=max(150,min(pos['PC0'][1],pos['PC1'][1])-95)
x2=min(530,max(pos['PC0'][0],pos['PC1'][0])+75)
y2=max(pos['PC0'][1],pos['PC1'][1])+12
print(x1,y1,x2,y2)
PYEOF
)
echo "KOTAK $BOX"
set -- $BOX
adb shell input swipe "$1" "$2" "$3" "$4" 5000 &
SWIPE_PID=$!
sleep 3
shot 10-kotak-diseret; dump 10-kotak-diseret
wait $SWIPE_PID
sleep 2
shot 11-seleksi-kotak; dump 11-seleksi-kotak
check_text 11-seleksi-kotak "2 terpilih" "kotak memilih tepat 2 perangkat"

echo "== ketuk PC1 mengurangi, ketuk lagi menambah =="
tap_device "PC1" 3
shot 12-ketuk-tambah; dump 12-ketuk-tambah
check_text 12-ketuk-tambah "1 terpilih" "ketuk perangkat mengurangi seleksi"
tap_device "PC1" 3
shot 13-ketuk-kurang; dump 13-ketuk-kurang
check_text 13-ketuk-kurang "2 terpilih" "ketuk lagi menambah seleksi"

echo "== seret PC0 terpilih: PC0+PC1 pindah bersama =="
PC0_BEFORE=$(device_xy "PC0" shots/13-ketuk-kurang.xml)
PC1_BEFORE=$(device_xy "PC1" shots/13-ketuk-kurang.xml)
PC3_BEFORE=""
echo "sebelum pindah PC0=$PC0_BEFORE PC1=$PC1_BEFORE PC3=$PC3_BEFORE"
set -- $PC0_BEFORE
adb shell input swipe "$1" "$2" $(($1 + 70)) $(($2 + 60)) 900
sleep 2
shot 14-pindah-bersama; dump 14-pindah-bersama
PC0_AFTER=$(device_xy "PC0" shots/14-pindah-bersama.xml)
PC1_AFTER=$(device_xy "PC1" shots/14-pindah-bersama.xml)
PC3_AFTER=""
echo "sesudah pindah PC0=$PC0_AFTER PC1=$PC1_AFTER PC3=$PC3_AFTER"
python3 - "$PC0_BEFORE" "$PC0_AFTER" "$PC1_BEFORE" "$PC1_AFTER" "$PC3_BEFORE" "$PC3_AFTER" <<'PYEOF'
import sys
def xy(s):
    a=s.split(); return (int(a[0]), int(a[1])) if len(a)==2 else (None,None)
pc0b,pc0a,pc1b,pc1a,pc3b,pc3a=[xy(s) for s in sys.argv[1:]]
if None in pc0b+pc0a+pc1b+pc1a:
    print("HASIL pindah bersama CEK MANUAL label PC0/PC1 tidak ketemu di dump")
else:
    d0=(pc0a[0]-pc0b[0], pc0a[1]-pc0b[1]); d1=(pc1a[0]-pc1b[0], pc1a[1]-pc1b[1])
    sama=abs(d0[0]-d1[0])<=6 and abs(d0[1]-d1[1])<=6
    gerak=d0[0]>=35 and d0[1]>=25
    print(f"HASIL pindah bersama delta PC0={d0} PC1={d1}", "OK" if sama and gerak else "GAGAL CEK MANUAL screenshot 14")
if None not in pc3b+pc3a:
    d3=(pc3a[0]-pc3b[0], pc3a[1]-pc3b[1])
    print(f"HASIL PC2 tidak ikut pindah delta={d3}", "OK" if abs(d3[0])<=6 and abs(d3[1])<=6 else "GAGAL PC2 ikut bergerak")
PYEOF
check_text 14-pindah-bersama "2 terpilih" "seleksi tetap sesudah pindah bersama"

echo "== ketuk area kosong mengosongkan, tetap di mode =="
tap 270 500 3
shot 15-ketuk-kosong; dump 15-ketuk-kosong
check_text 15-ketuk-kosong "Seret kotak atau ketuk perangkat" "seleksi kosong sesudah ketuk area kosong"
check_text 15-ketuk-kosong "Mode Select: seret kotak" "tetap di Mode Select sesudah ketuk kosong"

echo "== keluar lewat Selesai di bar seleksi =="
adb shell input swipe 450 205 120 205 400; sleep 2
shot 15b-bar-digeser; dump 15b-bar-digeser
tap_text "Selesai" 3
shot 16-selesai; dump 16-selesai
if grep -q "Mode Select: seret kotak" shots/16-selesai.xml; then echo "HASIL keluar Mode Select GAGAL pill masih tampil"; else echo "HASIL keluar Mode Select OK"; fi
adb logcat -d 2>/dev/null | grep -A 25 -iE "FATAL EXCEPTION" | head -40 || true
echo "SELESAI"
