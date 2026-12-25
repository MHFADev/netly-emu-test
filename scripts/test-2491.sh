# Tes Netly 2.4.91: grid zoom 2x2 layar sempit 360dp (-/+ kelihatan)
# + verifikasi lantai zoom restore 50% tertunda run#198 + sapuan
# ulang 1941 (Physical+Config+CLI enable). Manual, TANPA .npt.
# Satu badan bersih. APK: netly.apk (diunduh workflow dari apk_url).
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

# Bounds tombol zoom dari dump: -/+ harus ada + di atas baris persen.
check_zoom_grid() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
found = {}
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    label = m.group(2).strip() or m.group(1).strip()
    if label in ('Perkecil', 'Perbesar', 'Pas ke Layar') or re.fullmatch(r'\d+%', label):
        found[label] = tuple(map(int, m.groups()[2:]))
print("CEK grid zoom bounds mentah:", found)
minus, plus = found.get('Perkecil'), found.get('Perbesar')
pct = next((v for k, v in found.items() if k.endswith('%')), None)
fit = found.get('Pas ke Layar')
if minus and plus and pct and fit:
    ok = (minus[2] <= plus[0] and minus[3] <= pct[1] + 4
          and plus[3] <= fit[1] + 4
          and minus[2] - minus[0] >= 60 and minus[3] - minus[1] >= 60)
    print("HASIL grid zoom 2x2", "OK -/+ baris atas target besar" if ok
          else "GAGAL susunan/target CEK MANUAL screenshot")
else:
    print("HASIL grid zoom 2x2 CEK MANUAL tombol tidak lengkap di dump")
PYEOF
}

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
echo "== workspace + PC-PT manual + grid zoom =="
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 02-workspace; dump 02-workspace
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; shot 02-workspace; dump 02-workspace; fi
place_model "PC-PT" "PC-PT" 270 400 "03"
close_nextstep
shot 04-pc-ditaruh; dump 04-pc-ditaruh
check_bounds "PC0" shots/04-pc-ditaruh.xml 540
check_zoom_grid shots/04-pc-ditaruh.xml
check_zoom_range shots/04-pc-ditaruh.xml "sesudah taruh PC0" 50 100
echo "== Perbesar lalu Perkecil sekali =="
tap_text "Perbesar" 2
shot 05a-zoom-perbesar; dump 05a-zoom-perbesar
check_zoom_range shots/05a-zoom-perbesar.xml "sesudah Perbesar" 101 160
tap_text "Perkecil" 2
shot 05b-zoom-perkecil; dump 05b-zoom-perkecil
check_zoom_range shots/05b-zoom-perkecil.xml "sesudah Perkecil balik" 85 115
sleep 3
echo "== (a1) zoom mungil via Perkecil, Pulihkan Draft dari menu =="
zoom_out_to_floor
tap_text "Menu Lainnya" 3
shot 06-menu; dump 06-menu
for i in 1 2 3 4; do
  if grep -q 'Pulihkan Draft Otomatis' shots/06-menu.xml; then break; fi
  adb shell input swipe 400 700 400 350 300
  sleep 2
  shot 06-menu; dump 06-menu
done
tap_text "Pulihkan Draft Otomatis" 4
shot 07-sesudah-restore-menu; dump 07-sesudah-restore-menu
check_zoom_range shots/07-sesudah-restore-menu.xml "sesudah restore menu (lantai 50%)" 50 100
check_bounds "PC0" shots/07-sesudah-restore-menu.xml 540
check_bounds "PC-PT" shots/07-sesudah-restore-menu.xml 540
if grep -q 'Draft dipulihkan' shots/07-sesudah-restore-menu.xml; then echo "HASIL banner Draft dipulihkan OK"; else echo "HASIL banner Draft dipulihkan CEK MANUAL screenshot 07"; fi
check_zoom_grid shots/07-sesudah-restore-menu.xml
echo "== (a2) zoom mungil lagi, force-stop, dialog Pulihkan =="
close_nextstep
zoom_out_to_floor
sleep 3
adb shell am force-stop com.netsim.tkj.app
sleep 2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 08-buka-lagi; dump 08-buka-lagi
if grep -q 'Pulihkan pekerjaan terakhir' shots/08-buka-lagi.xml; then echo "HASIL dialog pulihkan draft TAMPIL OK"; else echo "HASIL dialog pulihkan draft CEK MANUAL screenshot 08"; fi
tap_text "Pulihkan" 4
shot 09-sesudah-pulihkan; dump 09-sesudah-pulihkan
check_zoom_range shots/09-sesudah-pulihkan.xml "sesudah Pulihkan force-stop" 50 100
check_bounds "PC0" shots/09-sesudah-pulihkan.xml 540
echo "== (b) sapuan ulang 1941: taruh manual + inspector + CLI =="
close_nextstep
place_model "1941" "1941" 270 560 "10"
close_nextstep
shot 11-router-ditaruh; dump 11-router-ditaruh
check_bounds "Router0" shots/11-router-ditaruh.xml 540
check_bounds "1941" shots/11-router-ditaruh.xml 540
tap_text "Router0" 3
shot 12-inspector-1941-physical; dump 12-inspector-1941-physical
if grep -q 'Physical' shots/12-inspector-1941-physical.xml; then echo "HASIL inspector 1941 Physical OK"; else echo "HASIL inspector 1941 Physical CEK MANUAL screenshot 12"; fi
tap_text "Config" 3
shot 13-inspector-1941-config; dump 13-inspector-1941-config
if grep -q 'Hostname' shots/13-inspector-1941-config.xml; then echo "HASIL inspector 1941 Config OK"; else echo "HASIL inspector 1941 Config CEK MANUAL screenshot 13"; fi
tap_text "CLI" 3
shot 14-inspector-1941-cli; dump 14-inspector-1941-cli
tap_cli_input
shot 15-cli-input-fokus; dump 15-cli-input-fokus
type_text "enable"
shot 16-cli-enable-diketik; dump 16-cli-enable-diketik
tap_text "Kirim" 3
shot 17-cli-1941-enable; dump 17-cli-1941-enable
if grep -q 'Router0#' shots/17-cli-1941-enable.xml; then echo "HASIL CLI 1941 enable prompt # OK"; else echo "HASIL CLI 1941 enable CEK MANUAL screenshot 17"; fi
key 4 2
tap_text "Tutup" 2
shot 18-akhir; dump 18-akhir
check_zoom_grid shots/18-akhir.xml
echo "SELESAI"
