# Tes Netly 2.5.2: DMVPN mGRE+NHRP. 2x 1941 manual hub+spoke, show ip nhrp/dmvpn, ping tunnel dua arah, destination multipoint ditolak, running-config. Manual, TANPA .npt.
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
place_model "1941" "1941" 160 380 "03"
close_donation
close_nextstep
place_model "1941" "1941" 380 380 "04"
close_donation
close_nextstep
shot 05-topologi; dump 05-topologi

echo "== HUB Router0: WAN 1.1.1.1 tunnel 172.16.0.1 map multicast dynamic =="
tap_device "Router0" 3
close_donation
tap_text "CLI" 3
shot 06-cli-hub; dump 06-cli-hub
cli_enter "enable"
cli_enter "terminal length 0"
cli_enter "show ip nhrp"
sleep 2
shot 07-nhrp-kosong; dump 07-nhrp-kosong
if grep -q "Belum ada tunnel DMVPN" shots/07-nhrp-kosong.xml; then echo "HASIL show ip nhrp kosong berpetunjuk OK"; else echo "HASIL nhrp kosong CEK MANUAL screenshot 07"; fi
cli_enter "configure terminal"
cli_enter "interface Gi0/0"
cli_enter "ip address 1.1.1.1 255.255.255.0"
cli_enter "no shutdown"
cli_enter "exit"
cli_enter "interface tunnel 0"
cli_enter "ip address 172.16.0.1 255.255.255.0"
cli_enter "tunnel source Gi0/0"
cli_enter "tunnel mode gre multipoint"
sleep 2
shot 08-hub-mgre; dump 08-hub-mgre
if grep -q "DMVPN mGRE aktif" shots/08-hub-mgre.xml; then echo "HASIL catatan mGRE hub OK"; else echo "HASIL catatan mGRE CEK MANUAL screenshot 08"; fi
cli_enter "ip nhrp network-id 1"
cli_enter "ip nhrp map multicast dynamic"
sleep 2
shot 09-hub-dynamic; dump 09-hub-dynamic
if grep -q "jadi HUB DMVPN" shots/09-hub-dynamic.xml; then echo "HASIL hub dynamic OK"; else echo "HASIL hub dynamic CEK MANUAL screenshot 09"; fi
cli_enter "tunnel destination 2.2.2.2"
sleep 2
shot 10-destination-ditolak; dump 10-destination-ditolak
if grep -q "tidak pakai tunnel destination" shots/10-destination-ditolak.xml; then echo "HASIL destination multipoint ditolak OK"; else echo "HASIL destination ditolak CEK MANUAL screenshot 10"; fi
cli_enter "end"
key 4 2
tap_text "Tutup" 2
close_donation
shot 11-balik-kanvas; dump 11-balik-kanvas

echo "== SPOKE Router1: WAN 2.2.2.2 tunnel 172.16.0.2 map+nhs hub =="
tap_device "Router1" 3
close_donation
tap_text "CLI" 3
cli_enter "enable"
cli_enter "terminal length 0"
cli_enter "configure terminal"
cli_enter "interface Gi0/0"
cli_enter "ip address 2.2.2.2 255.255.255.0"
cli_enter "no shutdown"
cli_enter "exit"
cli_enter "interface tunnel 0"
cli_enter "ip address 172.16.0.2 255.255.255.0"
cli_enter "tunnel source Gi0/0"
cli_enter "tunnel mode gre multipoint"
cli_enter "ip nhrp network-id 1"
cli_enter "ip nhrp map 172.16.0.1 1.1.1.1"
cli_enter "ip nhrp map multicast 1.1.1.1"
cli_enter "ip nhrp nhs 172.16.0.1"
cli_enter "end"
cli_enter "show ip nhrp"
sleep 2
shot 12-nhrp-spoke; dump 12-nhrp-spoke
if grep -q "172.16.0.1 via 1.1.1.1" shots/12-nhrp-spoke.xml && grep -q "type nhs" shots/12-nhrp-spoke.xml; then echo "HASIL show ip nhrp spoke NHS OK"; else echo "HASIL nhrp spoke CEK MANUAL screenshot 12"; fi
cli_enter "show dmvpn"
sleep 2
shot 13-dmvpn-spoke; dump 13-dmvpn-spoke
if grep -q "Type:Spoke" shots/13-dmvpn-spoke.xml; then echo "HASIL show dmvpn spoke OK"; else echo "HASIL show dmvpn CEK MANUAL screenshot 13"; fi
cli_enter "ping 172.16.0.1"
sleep 3
shot 14-ping-hub; dump 14-ping-hub
if grep -q "Success rate is 100" shots/14-ping-hub.xml; then echo "HASIL ping spoke ke hub tunnel 100% OK"; else echo "HASIL ping hub CEK MANUAL screenshot 14"; fi
key 4 2
tap_text "Tutup" 2
close_donation

echo "== HUB lagi: peer dynamic + ping spoke + running-config =="
tap_device "Router0" 3
close_donation
tap_text "CLI" 3
cli_enter "enable"
cli_enter "terminal length 0"
cli_enter "show ip nhrp"
sleep 2
shot 15-nhrp-hub; dump 15-nhrp-hub
if grep -q "172.16.0.2 via 2.2.2.2" shots/15-nhrp-hub.xml && grep -q "type dynamic" shots/15-nhrp-hub.xml; then echo "HASIL show ip nhrp hub dynamic OK"; else echo "HASIL nhrp hub CEK MANUAL screenshot 15"; fi
cli_enter "ping 172.16.0.2"
sleep 3
shot 16-ping-spoke; dump 16-ping-spoke
if grep -q "Success rate is 100" shots/16-ping-spoke.xml; then echo "HASIL ping hub ke spoke tunnel 100% OK"; else echo "HASIL ping spoke CEK MANUAL screenshot 16"; fi
cli_enter "show running-config"
sleep 2
shot 17-running-config; dump 17-running-config
if grep -q "tunnel mode gre multipoint" shots/17-running-config.xml; then echo "HASIL running-config DMVPN OK"; else echo "HASIL running-config CEK MANUAL screenshot 17"; fi
key 4 2
tap_text "Tutup" 2
close_donation
shot 18-akhir; dump 18-akhir
echo "SELESAI"
