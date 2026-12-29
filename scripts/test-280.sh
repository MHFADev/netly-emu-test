# Tes Netly 2.8.0: crimping UTP + panel 2960, manual TANPA .npt.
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
scroll_dialog_up() { adb shell input swipe 270 320 270 680 400; sleep 2; }

# Cek teks ada di dump terakhir: HASIL OK/GAGAL jujur.
check_text() {
  local xml="$1" needle="$2" label="$3"
  if grep -qF "$needle" "shots/$xml.xml"; then echo "HASIL $label OK"; else echo "HASIL $label GAGAL teks '$needle' tidak ketemu CEK MANUAL screenshot $xml"; fi
}



open_inspector() {
  local name="$1" tag="$2"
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
place_model "Printer-PT" "Printer-PT" 120 330 "03"
close_donation; close_nextstep
place_model "AccessPoint-PT-AC" "AccessPoint-PT-AC" 410 330 "04"
close_donation; close_nextstep
place_model "8841" "Cisco 8841 IP Phone" 120 640 "05"
close_donation; close_nextstep
place_model "Smart Lamp" "Smart Lamp" 410 640 "06"
close_donation; close_nextstep
shot 07-empat-perangkat; dump 07-empat-perangkat
open_inspector "Printer0" "08-inspector-printer"
tap_text "Physical" 3
shot 09-panel-printer; dump 09-panel-printer
check_text 09-panel-printer "Kertas" "legenda panel printer tampil"
check_text 09-panel-printer "tray kertas" "catatan tray printer tampil"
close_inspector
open_inspector "AP-AC0" "10-inspector-ap"
tap_text "Physical" 3
shot 11-panel-ap; dump 11-panel-ap
check_text 11-panel-ap "Antena" "legenda panel AP tampil"
check_text 11-panel-ap "PoE" "catatan PoE AP tampil"
close_inspector
open_inspector "IP Phone0" "12-inspector-telepon"
tap_text "Physical" 3
shot 13-panel-telepon; dump 13-panel-telepon
check_text 13-panel-telepon "Gagang" "legenda panel telepon IP tampil"
check_text 13-panel-telepon "port PC" "catatan port PC telepon tampil"
close_inspector
open_inspector "SmartLamp0" "14-inspector-lampu"
tap_text "Physical" 3
shot 15-panel-lampu; dump 15-panel-lampu
check_text 15-panel-lampu "Bodi perangkat IoT" "legenda panel IoT tampil"
check_text 15-panel-lampu "Lampu" "panel lampu menyebut lampu"
close_inspector
shot 16-akhir; dump 16-akhir
adb logcat -d 2>/dev/null | grep -iE "FATAL EXCEPTION|AndroidRuntime.*netsim" | head -5 || true
echo "SELESAI"

# Ketuk teks; bila belum tampil, gulir dialog ke atas lalu coba lagi.
tap_scroll() {
  local label="$1"
  if tap_text "$label" 3; then return 0; fi
  scroll_dialog
  if tap_text "$label" 3; then return 0; fi
  scroll_dialog
  tap_text "$label" 3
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
place_model "2960-24TT" "2960-24TT" 140 340 "03"
close_donation; close_nextstep
place_model "PC-PT" "PC-PT" 400 340 "04"
close_donation; close_nextstep
shot 05-dua-perangkat; dump 05-dua-perangkat

echo "== panel 2960 (antrean visual lama) =="
open_inspector "Switch0" "06-inspector-2960"
tap_text "Physical" 3
shot 07-panel-2960; dump 07-panel-2960
check_text 07-panel-2960 "Panel" "legenda panel 2960 tampil"
close_inspector

echo "== kabel Otomatis PC-Switch =="
tap_text "ketuk buka" 3
tap_text "Kabel" 3
tap_text "Otomatis" 3
tap_device "PC0" 3
tap_device "Switch0" 3
close_donation; close_nextstep
shot 08-terkabel; dump 08-terkabel
check_text 08-terkabel "1 kabel" "satu kabel terbentuk"

echo "== dialog kabel -> Latihan Crimping =="
tap 270 305 3
shot 09-dialog-kabel; dump 09-dialog-kabel
if ! grep -q "Latihan Crimping" shots/09-dialog-kabel.xml; then
  echo "dialog kabel belum kebuka di titik tengah, coba titik lain"
  tap 270 340 3
  shot 09-dialog-kabel; dump 09-dialog-kabel
fi
check_text 09-dialog-kabel "Latihan Crimping" "tombol Latihan Crimping tampil di dialog kabel"
tap_scroll "Latihan Crimping"
shot 10-crimping-setup; dump 10-crimping-setup
check_text 10-crimping-setup "Latihan Crimping UTP" "dialog crimping kebuka"
check_text 10-crimping-setup "Cat6" "pilihan jenis kabel tampil"

echo "== ujung A: Cat6 kupas pisah spline tukar rata masuk crimp =="
tap_scroll "Cat6"
tap_scroll "Mulai Crimping"
shot 11-ujung-a-mulai; dump 11-ujung-a-mulai
tap_scroll "Kupas Jaket"
shot 12-ujung-a-kupas; dump 12-ujung-a-kupas
tap_scroll "Pisahkan Pasangan"
shot 13-ujung-a-pisah; dump 13-ujung-a-pisah
tap_scroll "Potong Spline"
tap_scroll "Putih-Oranye"
tap_scroll "Oranye"
shot 14-ujung-a-urut; dump 14-ujung-a-urut
tap_scroll "Potong Rata"
tap_scroll "Masukkan RJ45"
shot 15-ujung-a-plug; dump 15-ujung-a-plug
tap_scroll "Crimp"
shot 16-ujung-b-mulai; dump 16-ujung-b-mulai
check_text 16-ujung-b-mulai "Ujung B" "lanjut ke ujung B sesudah crimp A"

echo "== ujung B =="
tap_scroll "Kupas Jaket"
tap_scroll "Pisahkan Pasangan"
tap_scroll "Potong Spline"
tap_scroll "Potong Rata"
tap_scroll "Masukkan RJ45"
shot 17-ujung-b-plug; dump 17-ujung-b-plug
tap_scroll "Crimp"
shot 18-siap-tes; dump 18-siap-tes
tap_scroll "Tes Kabel"
shot 19-hasil-tes; dump 19-hasil-tes
scroll_dialog
shot 20-hasil-tes-bawah; dump 20-hasil-tes-bawah
check_text 20-hasil-tes-bawah "Nilai" "nilai hasil tes tampil"
tap_scroll "Tutup"
shot 21-akhir; dump 21-akhir
adb logcat -d 2>/dev/null | grep -iE "FATAL EXCEPTION|AndroidRuntime.*netsim" | head -5 || true
echo "SELESAI"
