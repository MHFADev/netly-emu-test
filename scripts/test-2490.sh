# Tes Netly 2.4.90: lantai zoom restore 50% (zoom mungil <=45% sesudah
# Pulihkan draft -> Fit cap 100%, label terbaca lagi) + sapuan ulang
# model terlama 1841/1941 (Physical+Config+CLI) + chip cepat dock
# Favorit+Terakhir. Manual lewat sentuhan, TANPA import .npt.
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

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
echo "== workspace + PC-PT manual =="
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 02-workspace; dump 02-workspace
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; shot 02-workspace; dump 02-workspace; fi
place_model "PC-PT" "PC-PT" 270 400 "03"
close_nextstep
shot 04-pc-ditaruh; dump 04-pc-ditaruh
check_bounds "PC0" shots/04-pc-ditaruh.xml 540
check_zoom_range shots/04-pc-ditaruh.xml "sesudah taruh PC0" 50 100
sleep 4
echo "== (a1) zoom mungil lalu Pulihkan Draft Otomatis dari menu =="
# Jalur ini yang benar-benar menguji lantai 50%: kamera TIDAK reset
# (beda force-stop), decide() melihat zoom <=45% + topologi utuh.
zoom_out_to_floor
tap_text "Menu Lainnya" 3
shot 06-menu; dump 06-menu
# Menu overflow panjang: gulir sampai item Pulihkan kelihatan.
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
check_bounds "PC-PT" shots/09-sesudah-pulihkan.xml 540
echo "== (b) sapuan ulang model terlama: 1841 + 1941 renggang =="
close_nextstep
place_model "1841" "1841" 150 320 "10"
close_nextstep
place_model "1941" "1941" 390 560 "11"
close_nextstep
shot 12-dua-router; dump 12-dua-router
check_bounds "Router0" shots/12-dua-router.xml 540
check_bounds "Router1" shots/12-dua-router.xml 540
# Inspector 1841 (Router0): ketuk label/ikon hasil dump bila ada,
# selain itu titik taruh awal (kamera bisa bergeser reveal/Fit).
tap_text "Router0" 3
shot 13-inspector-1841-physical; dump 13-inspector-1841-physical
if grep -q 'Physical' shots/13-inspector-1841-physical.xml; then echo "HASIL inspector 1841 Physical OK"; else echo "HASIL inspector 1841 Physical CEK MANUAL screenshot 13"; fi
tap_text "Config" 3
shot 14-inspector-1841-config; dump 14-inspector-1841-config
if grep -q 'Hostname' shots/14-inspector-1841-config.xml; then echo "HASIL inspector 1841 Config OK"; else echo "HASIL inspector 1841 Config CEK MANUAL screenshot 14"; fi
tap_text "CLI" 3
shot 15-inspector-1841-cli; dump 15-inspector-1841-cli
tap 270 500 2
type_text "enable"
key 66 3
shot 16-cli-1841-enable; dump 16-cli-1841-enable
if grep -q 'Router0#' shots/16-cli-1841-enable.xml; then echo "HASIL CLI 1841 enable prompt # OK"; else echo "HASIL CLI 1841 enable CEK MANUAL screenshot 16"; fi
key 4 2
tap_text "Tutup" 2
# Inspector 1941 (Router1) tahap sama.
tap_text "Router1" 3
shot 17-inspector-1941-physical; dump 17-inspector-1941-physical
if grep -q 'Physical' shots/17-inspector-1941-physical.xml; then echo "HASIL inspector 1941 Physical OK"; else echo "HASIL inspector 1941 Physical CEK MANUAL screenshot 17"; fi
tap_text "Config" 3
shot 18-inspector-1941-config; dump 18-inspector-1941-config
if grep -q 'Hostname' shots/18-inspector-1941-config.xml; then echo "HASIL inspector 1941 Config OK"; else echo "HASIL inspector 1941 Config CEK MANUAL screenshot 18"; fi
tap_text "CLI" 3
shot 19-inspector-1941-cli; dump 19-inspector-1941-cli
tap 270 500 2
type_text "enable"
key 66 3
shot 20-cli-1941-enable; dump 20-cli-1941-enable
if grep -q 'Router1#' shots/20-cli-1941-enable.xml; then echo "HASIL CLI 1941 enable prompt # OK"; else echo "HASIL CLI 1941 enable CEK MANUAL screenshot 20"; fi
key 4 2
tap_text "Tutup" 2
echo "== (c) sapuan ulang chip cepat dock Favorit+Terakhir =="
shot 21-sebelum-dock; dump 21-sebelum-dock
tap_text "Buka Panel" 3
shot 22-dock-chip-cepat; dump 22-dock-chip-cepat
python3 - <<'PYEOF'
import re
xml = open('shots/22-dock-chip-cepat.xml', encoding='utf-8', errors='ignore').read()
texts = [t.strip() for t in re.findall(r'text="([^"]*)"', xml) if t.strip()]
descs = [d.strip() for d in re.findall(r'content-desc="([^"]*)"', xml) if d.strip()]
print("CEK chip dock teks mentah:", [t for t in texts if t in
      ('PC-PT', '1841', '1941', 'tekan lama = favorit',
       'tekan lama perangkat untuk favorit')])
print("CEK chip dock bintang Favorit:", descs.count('Favorit'))
if '1941' in texts or '1841' in texts:
    print("HASIL chip Terakhir dock OK model terakhir tampil")
else:
    print("HASIL chip Terakhir dock CEK MANUAL screenshot 22")
PYEOF
# Geser baris chip cepat ke kiri buat lihat chip tepi + penanda gulir.
adb shell input swipe 450 760 120 760 300
sleep 2
shot 23-dock-chip-geser; dump 23-dock-chip-geser
echo "SELESAI"
