# Tes manual Netly 2.4.1 (540x960@240): baris port ASA polos ringkas + chip gulir ramping, terminal RouterOS CLI, WinBox System/Identity+Files+Log. Tanpa import .npt.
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
place_model "ASA-5506" "ASA-5506-X" 150 430 "03"
tap_device "ASA0" 3
shot 04-asa-inspector; dump 04-asa-inspector
tap_text "Config" 3
for i in 1 2 3 4 5; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'ASA Firewall' /tmp/ui.xml; then echo "ASA Firewall kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 05-asa-firewall; dump 05-asa-firewall
if grep -q 'belum diberi nameif' shots/05-asa-firewall.xml; then echo "HASIL baris port ASA OK"; else echo "HASIL baris port ASA CEK MANUAL"; fi
adb shell input swipe 270 750 270 350 400; sleep 2
shot 06-asa-langkah; dump 06-asa-langkah
if grep -q 'nameif inside' shots/05-asa-firewall.xml shots/06-asa-langkah.xml; then echo "HASIL langkah ASA OK"; else echo "HASIL langkah ASA CEK MANUAL"; fi
key 4 2
shot 07-balik-kanvas; dump 07-balik-kanvas
place_model "WLC-2504" "WLC-2504" 390 430 "08"
shot 09-wlc-ditaruh; dump 09-wlc-ditaruh
if grep -q 'text="WLC0"' shots/09-wlc-ditaruh.xml; then echo "HASIL nama WLC0 OK"; else echo "HASIL nama WLC0 CEK MANUAL"; fi
tap_device "WLC0" 3
shot 10-wlc-inspector; dump 10-wlc-inspector
tap_text "Config" 3
for i in 1 2 3 4 5; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Wireless Controller' /tmp/ui.xml; then echo "Wireless Controller kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 11-wlc-panel; dump 11-wlc-panel
if grep -q 'Wireless Controller' shots/11-wlc-panel.xml; then echo "HASIL panel WLC OK"; else echo "HASIL panel WLC CEK MANUAL"; fi
adb shell input swipe 270 750 270 350 400; sleep 2
shot 12-wlc-langkah; dump 12-wlc-langkah
if grep -q 'join WLC' shots/11-wlc-panel.xml shots/12-wlc-langkah.xml; then echo "HASIL langkah WLC OK"; else echo "HASIL langkah WLC CEK MANUAL"; fi
key 4 2
place_model "LAP-PT" "LAP-PT (Lightweight)" 270 680 "13"
tap_device "LAP0" 3
shot 14-lap-inspector; dump 14-lap-inspector
tap_text "Config" 3
for i in 1 2 3 4 5; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Wireless Controller' /tmp/ui.xml; then echo "Panel LAP kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 15-lap-panel; dump 15-lap-panel
adb shell input swipe 270 750 270 350 400; sleep 2
shot 16-lap-langkah; dump 16-lap-langkah
if grep -q 'Belum join' shots/15-lap-panel.xml shots/16-lap-langkah.xml; then echo "HASIL langkah LAP OK"; else echo "HASIL langkah LAP CEK MANUAL"; fi
shot 17-akhir; dump 17-akhir
echo "SELESAI"

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
shot 02-workspace-awal; dump 02-workspace-awal
# --- ASA ringkas ---
place_model "ASA-5506" "ASA-5506-X" 150 400 "03"
tap_device "ASA0" 3
tap_text "Config" 3
for i in 1 2 3 4 5; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'ASA Firewall' /tmp/ui.xml; then echo "ASA Firewall kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 04-asa-ringkas; dump 04-asa-ringkas
if grep -q 'Gi1/1, Gi1/2' shots/04-asa-ringkas.xml; then echo "HASIL baris ASA ringkas OK"; else echo "HASIL baris ASA ringkas CEK MANUAL"; fi
if grep -q 'Masih ada isi di bawah' shots/04-asa-ringkas.xml; then echo "HASIL chip gulir MASIH PANJANG"; else echo "HASIL chip gulir ramping OK"; fi
adb shell input swipe 270 750 270 350 400; sleep 2
shot 05-asa-langkah; dump 05-asa-langkah
if grep -q 'nameif inside' shots/04-asa-ringkas.xml shots/05-asa-langkah.xml; then echo "HASIL langkah ASA dekat OK"; else echo "HASIL langkah ASA CEK MANUAL"; fi
key 4 2
# --- Terminal RouterOS CLI ---
place_model "RB750Gr3" "RB750Gr3 (hEX)" 390 400 "06"
tap_device "MikroTik0" 3
shot 07-mikrotik-inspector; dump 07-mikrotik-inspector
tap_text "CLI" 3
shot 08-routeros-cli; dump 08-routeros-cli
tap_text "Ketik" 2
type_text "/ip address print"
key 66 3
shot 09-routeros-ip-print; dump 09-routeros-ip-print
if grep -qi '192.168.88.1' shots/09-routeros-ip-print.xml; then echo "HASIL RouterOS ip print OK"; else echo "HASIL RouterOS ip print CEK MANUAL"; fi
type_text "/ip adress print"
key 66 3
key 4 1
shot 10-routeros-typo; dump 10-routeros-typo
key 4 2
# --- WinBox System/Files/Log lewat PC ---
place_model "PC-PT" "PC-PT" 270 650 "11"
tap_device "PC0" 3
tap_text "Desktop" 3
shot 12-pc-desktop; dump 12-pc-desktop
tap_text "Winbox" 4
shot 13-winbox-loader; dump 13-winbox-loader
tap_text "RB750Gr3" 2
tap_text "Connect" 4
shot 14-winbox-login; dump 14-winbox-login
tap_text "menu lain" 3
tap_text "▸ System" 3
shot 15-system-dibuka; dump 15-system-dibuka
tap_text "Identity" 3
shot 16-winbox-identity; dump 16-winbox-identity
if grep -qi 'identity' shots/16-winbox-identity.xml; then echo "HASIL WinBox Identity OK"; else echo "HASIL WinBox Identity CEK MANUAL"; fi
tap_text "Files" 3
shot 17-winbox-files; dump 17-winbox-files
if grep -qi 'file' shots/17-winbox-files.xml; then echo "HASIL WinBox Files OK"; else echo "HASIL WinBox Files CEK MANUAL"; fi
tap_text "Log" 3
shot 18-winbox-log; dump 18-winbox-log
if grep -qi 'log' shots/18-winbox-log.xml; then echo "HASIL WinBox Log OK"; else echo "HASIL WinBox Log CEK MANUAL"; fi
shot 19-akhir; dump 19-akhir
echo "SELESAI"

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Lewati" 3
place_model "RB750Gr3" "RB750Gr3 (hEX)" 160 400 "02"
tap_device "MikroTik0" 3
tap_text "CLI" 3
shot 03-routeros-cli; dump 03-routeros-cli
# Ketuk kotak input langsung (tap_text "Ketik" kena banner CLI)
tap 200 756 2
type_text "/ip address print"
shot 04-routeros-diketik; dump 04-routeros-diketik
key 66 3
shot 05-routeros-ip-print; dump 05-routeros-ip-print
if grep -q '192.168.88.1' shots/05-routeros-ip-print.xml; then echo "HASIL RouterOS ip print OK"; else echo "HASIL RouterOS ip print CEK MANUAL"; fi
tap 200 756 2
type_text "/ip adress print"
key 66 3
shot 06-routeros-typo; dump 06-routeros-typo
key 4 1
# Tutup inspector lewat X kanan atas, jangan back (keluar app)
tap 492 130 3
shot 07-balik-kanvas; dump 07-balik-kanvas
place_model "PC-PT" "PC-PT" 380 400 "08"
tap_device "PC0" 3
tap_text "Desktop" 3
shot 09-pc-desktop; dump 09-pc-desktop
tap_text "Winbox" 4
shot 10-winbox-loader; dump 10-winbox-loader
tap_text "RB750Gr3" 2
tap_text "Connect" 4
shot 11-winbox-login; dump 11-winbox-login
tap_text "menu lain" 3
tap_text "▸ System" 3
shot 12-system-dibuka; dump 12-system-dibuka
tap_text "Identity" 3
shot 13-winbox-identity; dump 13-winbox-identity
if grep -qi 'identity' shots/13-winbox-identity.xml; then echo "HASIL WinBox Identity OK"; else echo "HASIL WinBox Identity CEK MANUAL"; fi
tap_text "Files" 3
shot 14-winbox-files; dump 14-winbox-files
tap_text "Log" 3
shot 15-winbox-log; dump 15-winbox-log
shot 16-akhir; dump 16-akhir
echo "SELESAI"
