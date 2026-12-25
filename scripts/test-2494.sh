# Tes Netly 2.4.94: chip Masih ada isi inspector memudar sesudah diam + 2621XM manual inspector/CLI + dock kategori. Manual, TANPA .npt.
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

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
echo "== sapuan tab Welcome terlama: Tujuan Privasi Developer =="
tap_text "Tujuan" 3
shot 02-welcome-tujuan; dump 02-welcome-tujuan
tap_text "Privasi" 3
shot 03-welcome-privasi; dump 03-welcome-privasi
tap_text "Developer" 3
shot 04-welcome-developer; dump 04-welcome-developer
tap_text "Aplikasi" 3
shot 05-welcome-aplikasi; dump 05-welcome-aplikasi
echo "== workspace kosong: pill kompak bebas grid zoom =="
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 06-workspace-kosong; dump 06-workspace-kosong
if grep -q 'Lanjut' shots/06-workspace-kosong.xml; then tap_text "Lewati" 3; shot 06-workspace-kosong; dump 06-workspace-kosong; fi
close_donation
shot 06-workspace-kosong; dump 06-workspace-kosong
python3 - <<'PYEOF'
import re
xml = open('shots/06-workspace-kosong.xml', encoding='utf-8', errors='ignore').read()
pill = zoom = realtime = None
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    text, desc = m.group(1).strip(), m.group(2).strip()
    b = tuple(map(int, m.groups()[2:]))
    if 'buka katalog' in text: pill = b
    if desc == 'Perkecil': zoom = b
    if text == 'Realtime': realtime = b
print("CEK pill kanvas kosong bounds teks:", pill, "ikon Perkecil:", zoom, "Realtime:", realtime)
if pill and zoom:
    # Pill tombol 44dp=66px, teks di tengah: dasar pill kira-kira
    # pusat teks + 33px. Ikon Perkecil 24dp di sel 44dp: atas sel
    # kira-kira atas ikon - 15px.
    pill_bottom = (pill[1] + pill[3]) // 2 + 33
    zoom_top = zoom[1] - 15
    print(f"HASIL pill dasar~{pill_bottom}px atas grid zoom~{zoom_top}px",
          "OK bebas tumpang tindih" if pill_bottom < zoom_top else "GAGAL masih tumpang tindih CEK MANUAL screenshot 06")
else:
    print("HASIL pill kanvas kosong CEK MANUAL screenshot 06")
PYEOF
echo "== ketuk pill: katalog kebuka =="
tap_text "buka katalog" 3
shot 07-katalog-dari-pill; dump 07-katalog-dari-pill
key 4 2
shot 08-balik-workspace; dump 08-balik-workspace
close_donation
echo "== PC-PT manual =="
place_model "PC-PT" "PC-PT" 270 400 "09"
close_donation
close_nextstep
shot 10-pc-ditaruh; dump 10-pc-ditaruh
check_bounds "PC0" shots/10-pc-ditaruh.xml 540
check_zoom_grid shots/10-pc-ditaruh.xml
echo "== 2620XM manual (model terlama berikutnya) + inspector + CLI =="
place_model "2620XM" "2620XM" 270 560 "11"
sleep 3
shot 12-router-ditaruh; dump 12-router-ditaruh
close_donation
close_nextstep
shot 13-router-bersih; dump 13-router-bersih
check_bounds "Router0" shots/13-router-bersih.xml 540
check_bounds "2620XM" shots/13-router-bersih.xml 540
tap_text "Router0" 3
close_donation
shot 14-inspector-2620xm-physical; dump 14-inspector-2620xm-physical
if grep -q 'Physical' shots/14-inspector-2620xm-physical.xml; then echo "HASIL inspector 2620XM Physical OK"; else echo "HASIL inspector 2620XM Physical CEK MANUAL screenshot 14"; fi
tap_text "CLI" 3
shot 15-inspector-2620xm-cli; dump 15-inspector-2620xm-cli
tap_cli_input
type_text "enable"
tap_text "Kirim" 3
shot 16-cli-2620xm-enable; dump 16-cli-2620xm-enable
if grep -q 'Router0#' shots/16-cli-2620xm-enable.xml; then echo "HASIL CLI 2620XM enable prompt # OK"; else echo "HASIL CLI 2620XM enable CEK MANUAL screenshot 16"; fi
key 4 2
tap_text "Tutup" 2
close_donation
shot 17-akhir; dump 17-akhir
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
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; fi
close_donation
echo "== dock kategori: End Devices lalu Routers =="
tap_text "End Devices" 3
shot 03-dock-enddevices; dump 03-dock-enddevices
tap_text "Routers" 3
shot 04-dock-routers; dump 04-dock-routers
echo "== 2621XM manual (model terlama berikutnya) =="
place_model "2621XM" "2621XM" 270 430 "05"
close_donation
close_nextstep
shot 06-router-bersih; dump 06-router-bersih
check_bounds "Router0" shots/06-router-bersih.xml 540
check_bounds "2621XM" shots/06-router-bersih.xml 540
echo "== inspector Physical: chip tampil lalu memudar =="
tap_text "Router0" 1
shot 07-inspector-chip-tampil; dump 07-inspector-chip-tampil
if grep -q 'Masih ada isi' shots/07-inspector-chip-tampil.xml; then echo "HASIL chip inspector tampil awal OK"; else echo "HASIL chip inspector awal CEK MANUAL screenshot 07"; fi
sleep 6
shot 08-inspector-chip-pudar; dump 08-inspector-chip-pudar
if grep -q 'Masih ada isi' shots/08-inspector-chip-pudar.xml; then echo "HASIL chip inspector GAGAL masih tampil sesudah diam 6 dtk CEK MANUAL screenshot 08"; else echo "HASIL chip inspector memudar sesudah diam OK"; fi
if grep -q 'Power masih ON' shots/08-inspector-chip-pudar.xml; then echo "HASIL teks peringatan modul terbaca di dump OK"; else echo "HASIL teks peringatan modul CEK MANUAL screenshot 08"; fi
echo "== gulir inspector: chip muncul lagi =="
adb shell input swipe 270 700 270 500 300
sleep 1
shot 09-inspector-gulir; dump 09-inspector-gulir
if grep -q 'Masih ada isi' shots/09-inspector-gulir.xml; then echo "HASIL chip inspector muncul lagi saat digulir OK"; else echo "HASIL chip sesudah gulir CEK MANUAL screenshot 09 (mungkin sudah dekat ujung)"; fi
adb shell input swipe 270 500 270 700 300
sleep 2
echo "== CLI 2621XM =="
tap_text "CLI" 3
shot 10-inspector-cli; dump 10-inspector-cli
tap_cli_input
type_text "enable"
tap_text "Kirim" 3
shot 11-cli-enable; dump 11-cli-enable
if grep -q 'Router0#' shots/11-cli-enable.xml; then echo "HASIL CLI 2621XM enable prompt # OK"; else echo "HASIL CLI 2621XM enable CEK MANUAL screenshot 11"; fi
key 4 2
tap_text "Tutup" 2
close_donation
shot 12-akhir; dump 12-akhir
echo "SELESAI"
