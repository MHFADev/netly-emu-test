# Tes manual Netly 2.3.0 (540x960@240): sidebar WinBox portrait (Queues/System terjangkau + petunjuk geser) + Wireless tanpa Wi-Fi tanpa form + batch model partial 1941W/2650XM/2811/3945/4321/2950C-24 inspector+CLI + WinBox Queues/Firewall/Hotspot/System/Files/Log/Tools/New Terminal. Tanpa import .npt.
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

inspect_cli() {
  local x="$1" y="$2" tag="$3"
  tap "$x" "$y" 3
  shot "$tag-inspector"; dump "$tag-inspector"
  if grep -q 'text="Physical"' "shots/$tag-inspector.xml"; then echo "HASIL inspector $tag OK"; else echo "HASIL inspector $tag GAGAL"; fi
  tap_text "CLI" 3
  shot "$tag-cli"; dump "$tag-cli"
  tap_text "Tutup" 2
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
# Batch model partial lama: inspector+CLI
place_model "1941W" "1941W" 110 330 "03"
inspect_cli 110 330 "04-1941w"
place_model "2650XM" "2650XM" 270 330 "05"
inspect_cli 270 330 "06-2650xm"
place_model "2811" "2811" 430 330 "07"
inspect_cli 430 330 "08-2811"
place_model "3945" "3945" 110 500 "09"
inspect_cli 110 500 "10-3945"
place_model "4321" "4321" 270 500 "11"
inspect_cli 270 500 "12-4321"
place_model "2950C" "2950C-24" 430 500 "13"
inspect_cli 430 500 "14-2950c"
shot 15-akhir-model; dump 15-akhir-model
# WinBox RB750Gr3: sidebar portrait harus menjangkau Queues/System
place_model "RB750Gr3" "RB750Gr3 (hEX)" 110 640 "16"
place_model "PC-PT" "PC-PT" 270 640 "17"
tap 270 640 3
shot 18-pc-inspector; dump 18-pc-inspector
tap_text "Desktop" 3
tap_text "Winbox" 4
shot 19-winbox-loader; dump 19-winbox-loader
tap_text "RB750Gr3" 2
tap_text "Connect" 4
shot 20-winbox-login; dump 20-winbox-login
if grep -q 'text="Queues"' shots/20-winbox-login.xml; then echo "HASIL sidebar Queues kelihatan OK"; else echo "HASIL sidebar Queues TIDAK kelihatan"; fi
if grep -q 'menu lain' shots/20-winbox-login.xml; then echo "HASIL petunjuk geser OK"; else echo "HASIL petunjuk geser tidak ada"; fi
tap_text "Wireless" 3
shot 21-winbox-wireless-tanpa-wifi; dump 21-winbox-wireless-tanpa-wifi
if grep -q 'tidak memiliki antarmuka Wi-Fi' shots/21-winbox-wireless-tanpa-wifi.xml; then echo "HASIL wireless tanpa form OK"; else echo "HASIL wireless GAGAL"; fi
tap_text "Queues" 3
shot 22-winbox-queues; dump 22-winbox-queues
tap_text "IP" 3
shot 23-winbox-ip-terbuka; dump 23-winbox-ip-terbuka
tap_text "Firewall" 3
shot 24-winbox-firewall; dump 24-winbox-firewall
tap_text "Hotspot" 3
shot 25-winbox-hotspot; dump 25-winbox-hotspot
# Gulir sidebar ke bawah untuk System/Files/Log/Tools/New Terminal
adb shell input swipe 80 800 80 350 400; sleep 2
shot 26-winbox-sidebar-bawah; dump 26-winbox-sidebar-bawah
tap_text "System" 3
shot 27-winbox-system; dump 27-winbox-system
tap_text "Identity" 3
shot 28-winbox-identity; dump 28-winbox-identity
adb shell input swipe 80 800 80 350 400; sleep 2
tap_text "Files" 3
shot 29-winbox-files; dump 29-winbox-files
tap_text "Log" 3
shot 30-winbox-log; dump 30-winbox-log
adb shell input swipe 80 800 80 350 400; sleep 2
tap_text "Tools" 3
shot 31-winbox-tools; dump 31-winbox-tools
tap_text "New Terminal" 3
shot 32-winbox-terminal; dump 32-winbox-terminal
key 4 2
shot 33-sesudah-winbox; dump 33-sesudah-winbox
echo "SELESAI"
