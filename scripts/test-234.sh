# Tes manual Netly 2.3.4 (540x960@240): target sentuh sidebar WinBox 32dp + status bar pendek, presisi tap Queues/Hotspot/Identity/Log/Manual/New Terminal + sapu Desktop PC (CMD ipconfig/IP Configuration/Browser/Email/FTP). Tanpa import .npt.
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
place_model "RB750Gr3" "RB750Gr3 (hEX)" 160 400 "03"
place_model "PC-PT" "PC-PT" 380 400 "04"
tap 380 400 3
shot 05-pc-inspector; dump 05-pc-inspector
tap_text "Desktop" 3
shot 06-pc-desktop; dump 06-pc-desktop
tap_text "Winbox" 4
shot 07-winbox-loader; dump 07-winbox-loader
tap_text "RB750Gr3" 2
tap_text "Connect" 4
shot 08-winbox-login; dump 08-winbox-login
if grep -q 'Mem 18 MiB' shots/08-winbox-login.xml; then echo "HASIL status bar pendek OK"; else echo "HASIL status bar pendek GAGAL"; fi
if grep -q 'Uptime' shots/08-winbox-login.xml; then echo "HASIL status bar masih ada Uptime"; else echo "HASIL status bar tanpa Uptime OK"; fi
# Presisi sidebar: tiap tap harus membuka jendela yang benar
tap_text "Queues" 3
shot 09-winbox-queues; dump 09-winbox-queues
if grep -q 'text="Queues"' shots/09-winbox-queues.xml && grep -q 'Belum ada queue' shots/09-winbox-queues.xml; then echo "HASIL tap Queues presisi OK"; else echo "HASIL tap Queues GAGAL"; fi
tap_text "▸ IP" 3
tap_text "Hotspot" 3
shot 10-winbox-hotspot; dump 10-winbox-hotspot
tap_text "menu lain" 3
shot 11-winbox-sidebar-bawah; dump 11-winbox-sidebar-bawah
tap_text "▸ System" 3
tap_text "Identity" 3
shot 12-winbox-identity; dump 12-winbox-identity
tap_text "menu lain" 3
tap_text "Log" 3
shot 13-winbox-log; dump 13-winbox-log
tap_text "menu lain" 3
tap_text "Manual" 3
shot 14-winbox-manual; dump 14-winbox-manual
if grep -q 'Manual WinBox' shots/14-winbox-manual.xml; then echo "HASIL tap Manual presisi OK"; else echo "HASIL tap Manual GAGAL"; fi
tap_text "✕" 2
tap_text "menu lain" 3
tap_text "New Terminal" 3
shot 15-winbox-terminal; dump 15-winbox-terminal
key 4 3
shot 16-sesudah-winbox; dump 16-sesudah-winbox
# Sapu Desktop PC: CMD, IP Configuration, Web Browser, Email, FTP
tap 380 400 3
tap_text "Desktop" 3
tap_text "Command Prompt" 3
shot 17-pc-cmd; dump 17-pc-cmd
tap_text "C:" 2
type_text "ipconfig"
key 66 3
shot 18-pc-cmd-ipconfig; dump 18-pc-cmd-ipconfig
key 4 2
tap_text "Desktop" 3
tap_text "IP Configuration" 3
shot 19-pc-ipconfig; dump 19-pc-ipconfig
key 4 2
tap_text "Desktop" 3
tap_text "Web Browser" 3
shot 20-pc-browser; dump 20-pc-browser
key 4 2
tap_text "Desktop" 3
tap_text "Email" 3
shot 21-pc-email; dump 21-pc-email
key 4 2
tap_text "Desktop" 3
tap_text "FTP Client" 3
shot 22-pc-ftp; dump 22-pc-ftp
key 4 2
shot 23-akhir; dump 23-akhir
echo "SELESAI"
