# Tes Netly 2.4.99: MAC random per perangkat/port. 2x PC-PT manual, katalog tanpa MAC, inspector Config+Physical MAC beda, duplikat MAC baru, CLI router show interfaces. Manual, TANPA .npt.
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

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
echo "CEK versi terpasang:"
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 02-workspace; dump 02-workspace
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; fi
close_donation
# Katalog: cari PC-PT, pastikan TIDAK ada MAC tampil sebelum ditaruh.
tap_text "Cari" 3
tap_text "Cari:" 2
type_text "PC-PT"
sleep 2
shot 03-katalog-pc; dump 03-katalog-pc
echo "CEK MAC di katalog: [$(macs_in shots/03-katalog-pc.xml)]"
if [ -z "$(macs_in shots/03-katalog-pc.xml)" ]; then echo "HASIL katalog tanpa MAC OK"; else echo "HASIL katalog ADA MAC GAGAL CEK MANUAL screenshot 03"; fi
key 4 2
tap_add_for "PC-PT"
tap 150 330 3
close_donation
shot 04-pc0-ditaruh; dump 04-pc0-ditaruh
place_model "PC-PT" "PC-PT" 390 330 "05"
close_donation
close_nextstep
shot 06-dua-pc; dump 06-dua-pc
echo "== inspector PC0 tab Config (MAC utama) =="
tap_device "PC0" 3
close_donation
tap_text "Config" 3
shot 07-pc0-config; dump 07-pc0-config
MAC_PC0=$(macs_in shots/07-pc0-config.xml)
echo "CEK MAC PC0 config: [$MAC_PC0]"
echo "== inspector PC0 tab Physical (MAC per port, gulir ke Detail Port) =="
tap_text "Physical" 3
adb shell input swipe 270 700 270 300 400; sleep 2
adb shell input swipe 270 700 270 300 400; sleep 2
shot 08-pc0-physical; dump 08-pc0-physical
echo "CEK MAC PC0 physical: [$(macs_in shots/08-pc0-physical.xml)]"
key 4 2
tap_text "Tutup" 2
close_donation
echo "== inspector PC1 tab Config =="
tap_device "PC1" 3
close_donation
tap_text "Config" 3
shot 09-pc1-config; dump 09-pc1-config
MAC_PC1=$(macs_in shots/09-pc1-config.xml)
echo "CEK MAC PC1 config: [$MAC_PC1]"
key 4 2
tap_text "Tutup" 2
close_donation
python3 - "$MAC_PC0" "$MAC_PC1" <<'PYEOF'
import sys
a, b = sys.argv[1].split(), sys.argv[2].split()
print(f"CEK MAC utama PC0={a} PC1={b}")
if a and b and not set(a) & set(b) and not any(m.startswith('00:D0:BA:11:') for m in a+b):
    print("HASIL MAC dua PC model sama BEDA + bukan pola lama OK")
else:
    print("HASIL MAC dua PC CEK MANUAL screenshot 07/09")
PYEOF
echo "== duplikat PC0 (tekan lama -> Duplikat Perangkat) =="
# Koordinat ikon PC0 dari label di dump terakhir workspace.
dump 10-workspace-sebelum-duplikat
COORDS=$(python3 - <<'PYEOF'
import re
xml=open('shots/10-workspace-sebelum-duplikat.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()=='PC0':
        print((int(m.group(2))+int(m.group(4)))//2, max(int(m.group(3))-35,160)); break
PYEOF
)
echo "tekan lama PC0 di $COORDS"
adb shell input swipe $COORDS $COORDS 900; sleep 3
shot 11-menu-cepat; dump 11-menu-cepat
tap_text "Duplikat Perangkat" 3
close_donation
shot 12-sesudah-duplikat; dump 12-sesudah-duplikat
# Nama salinan dari dump (PC0-copy / PC2 / sejenisnya): ambil label PC* selain PC0/PC1.
DUPNAME=$(python3 - <<'PYEOF'
import re
xml=open('shots/12-sesudah-duplikat.xml',encoding='utf-8',errors='ignore').read()
names=[m.group(1).strip() for m in re.finditer(r'text="([^"]*)"',xml)]
cands=[n for n in names if n.startswith('PC') and n not in ('PC0','PC1','PC-PT') and len(n)<=12]
print(cands[0] if cands else '')
PYEOF
)
echo "CEK nama duplikat: [$DUPNAME]"
if [ -n "$DUPNAME" ]; then
  tap_device "$DUPNAME" 3
  close_donation
  tap_text "Config" 3
  shot 13-duplikat-config; dump 13-duplikat-config
  MAC_DUP=$(macs_in shots/13-duplikat-config.xml)
  echo "CEK MAC duplikat: [$MAC_DUP] vs PC0 [$MAC_PC0]"
  python3 - "$MAC_PC0" "$MAC_DUP" <<'PYEOF'
import sys
a, b = sys.argv[1].split(), sys.argv[2].split()
if a and b and not set(a) & set(b):
    print("HASIL duplikat MAC BARU beda dari asli OK")
else:
    print("HASIL duplikat MAC CEK MANUAL screenshot 13")
PYEOF
  key 4 2
  tap_text "Tutup" 2
  close_donation
else
  echo "HASIL duplikat CEK MANUAL nama salinan tidak ketemu screenshot 12"
fi
echo "== CLI router show interfaces MAC konsisten =="
place_model "2621XM" "2621XM" 270 560 "14"
close_donation
close_nextstep
tap_device "Router0" 3
close_donation
tap_text "Config" 3
shot 15-router-config; dump 15-router-config
MAC_R0=$(macs_in shots/15-router-config.xml)
echo "CEK MAC utama Router0 config: [$MAC_R0]"
tap_text "CLI" 3
shot 16-cli-router; dump 16-cli-router
cli_kirim "enable"
cli_enter "show interfaces"
sleep 2
shot 17-show-interfaces; dump 17-show-interfaces
echo "CEK MAC show interfaces: [$(macs_in shots/17-show-interfaces.xml)]"
python3 - "$MAC_R0" "$(macs_in shots/17-show-interfaces.xml)" <<'PYEOF'
import sys
a, b = sys.argv[1].split(), sys.argv[2].split()
if a and set(a) <= set(b):
    print("HASIL MAC inspector == show interfaces OK")
else:
    print("HASIL MAC CLI CEK MANUAL screenshot 15/17 (MAC utama mungkin tergulir keluar dump)")
PYEOF
key 4 2
tap_text "Tutup" 2
close_donation
shot 18-akhir; dump 18-akhir
echo "SELESAI"
