# Tes manual Netly 2.3.7 (540x960@240): CMD auto-scroll ipconfig+help, IP Configuration, Text Editor, Traffic, VPN, MIB, IP Communicator label Indonesia. Tanpa import .npt.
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
# Ketuk IKON perangkat dari bounds label namanya, sadar label
# samping (2.1.2/2.1.3): coba atas label, kanan label (label
# samping kiri), kiri label (label samping kanan), bawah label.
# Berhenti begitu inspector kebuka (tab Physical ada).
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
# Ketuk "+ Tambah" pada baris model persis (hasil cari bisa >1).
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
# Baris hasil: teks model persis di bawah kolom cari (y > 400)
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

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
shot 02-workspace-awal; dump 02-workspace-awal
place_model "PC-PT" "PC-PT" 270 400 "03"
tap 270 400 3
shot 04-pc-inspector; dump 04-pc-inspector
tap_text "Desktop" 3
shot 05-pc-desktop; dump 05-pc-desktop
# Balik ke grid Desktop: back pertama bisa cuma menutup keyboard
# (temuan run#85), jadi cek grid, back lagi bila perlu.
back_to_desktop() {
  local i
  for i in 1 2 3; do
    key 4 2
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="Command Prompt"' /tmp/ui.xml && grep -q 'text="IP Configuration"' /tmp/ui.xml; then echo "grid Desktop kelihatan (back ke-$i)"; return; fi
  done
  tap_text "Desktop" 3
}
# CMD: chip ipconfig, IPv4 harus KELIHATAN di screenshot (auto-scroll
# + kotak 300dp 2.3.7), bukan cuma ada di dump.
tap_text "Command Prompt" 3
shot 06-pc-cmd; dump 06-pc-cmd
tap_text "ipconfig" 3
shot 07-pc-cmd-chip-ipconfig; dump 07-pc-cmd-chip-ipconfig
if grep -q 'IPv4 Address' shots/07-pc-cmd-chip-ipconfig.xml; then echo "HASIL chip ipconfig OK"; else echo "HASIL chip ipconfig GAGAL"; fi
tap_text "help" 3
shot 08-pc-cmd-help; dump 08-pc-cmd-help
back_to_desktop
shot 09-grid-desktop; dump 09-grid-desktop
tap_text "IP Configuration" 3
shot 10-pc-ipconfig; dump 10-pc-ipconfig
if grep -q 'Static' shots/10-pc-ipconfig.xml || grep -qi 'gateway' shots/10-pc-ipconfig.xml; then echo "HASIL IP Configuration OK"; else echo "HASIL IP Configuration CEK MANUAL"; fi
back_to_desktop
tap_text "Text Editor" 3
shot 11-pc-texteditor; dump 11-pc-texteditor
if grep -q 'text="Catatan"' shots/11-pc-texteditor.xml; then echo "HASIL Text Editor label Catatan OK"; else echo "HASIL Text Editor label GAGAL"; fi
back_to_desktop
tap_text "Traffic Generator" 3
shot 12-pc-traffic; dump 12-pc-traffic
if grep -q 'IP Tujuan' shots/12-pc-traffic.xml && grep -q 'Kirim Trafik' shots/12-pc-traffic.xml; then echo "HASIL Traffic label Indonesia OK"; else echo "HASIL Traffic label GAGAL"; fi
tap_text "Kirim Trafik" 3
shot 13-pc-traffic-kirim; dump 13-pc-traffic-kirim
back_to_desktop
tap_text "VPN" 3
shot 14-pc-vpn; dump 14-pc-vpn
if grep -q 'IP Server VPN' shots/14-pc-vpn.xml && grep -q 'Hubungkan VPN' shots/14-pc-vpn.xml; then echo "HASIL VPN label Indonesia OK"; else echo "HASIL VPN label GAGAL"; fi
back_to_desktop
# MIB + IP Communicator di bawah lipatan grid: gulir grid ke bawah
adb shell input swipe 270 700 270 350 400; sleep 2
shot 15-grid-bawah; dump 15-grid-bawah
tap_text "MIB Browser" 3
shot 16-pc-mib; dump 16-pc-mib
if grep -q 'IP Agen SNMP' shots/16-pc-mib.xml; then echo "HASIL MIB label Indonesia OK"; else echo "HASIL MIB label GAGAL"; fi
back_to_desktop
adb shell input swipe 270 700 270 350 400; sleep 2
tap_text "IP Communicator" 3
shot 17-pc-ipcomm; dump 17-pc-ipcomm
if grep -q 'text="Panggil"' shots/17-pc-ipcomm.xml; then echo "HASIL IP Communicator label OK"; else echo "HASIL IP Communicator label GAGAL"; fi
back_to_desktop
shot 18-akhir; dump 18-akhir
echo "SELESAI"
