# Tes manual Netly 2.3.5 (540x960@240): sidebar WinBox auto-scroll submenu + petunjuk gulir satu halaman: Queues via petunjuk, Hotspot sesudah IP dibuka, System Identity; sapu Desktop PC CMD ipconfig/IP Configuration/Browser/Email/FTP tanpa ketuk kanvas. Tanpa import .npt.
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
# Queues kepotong tepi bawah (run#83): petunjuk menu lain
# sekarang gulir SATU HALAMAN, Queues harus masuk pandangan
tap_text "menu lain" 3
shot 09-sidebar-halaman; dump 09-sidebar-halaman
tap_text "Queues" 3
shot 10-winbox-queues; dump 10-winbox-queues
if grep -q 'Belum ada queue' shots/10-winbox-queues.xml; then echo "HASIL Queues via gulir halaman OK"; else echo "HASIL Queues GAGAL"; fi
# Balik ke atas sidebar, buka IP: auto-scroll harus
# memunculkan Hotspot tanpa geser manual (run#83 gagal)
adb shell input swipe 90 300 90 650 300; sleep 2
adb shell input swipe 90 300 90 650 300; sleep 2
shot 11-sidebar-atas; dump 11-sidebar-atas
tap_text "▸ IP" 3
shot 12-ip-dibuka; dump 12-ip-dibuka
if grep -q 'text="Hotspot"' shots/12-ip-dibuka.xml; then echo "HASIL Hotspot kelihatan sesudah IP dibuka OK"; else echo "HASIL Hotspot belum kelihatan GAGAL"; fi
tap_text "Hotspot" 3
shot 13-winbox-hotspot; dump 13-winbox-hotspot
if grep -qi 'hotspot' shots/13-winbox-hotspot.xml; then echo "HASIL jendela Hotspot OK"; else echo "HASIL jendela Hotspot GAGAL"; fi
# System dibuka -> Identity kelihatan (auto-scroll juga)
tap_text "menu lain" 3
tap_text "▸ System" 3
shot 14-system-dibuka; dump 14-system-dibuka
tap_text "Identity" 3
shot 15-winbox-identity; dump 15-winbox-identity
key 4 3
shot 16-sesudah-winbox; dump 16-sesudah-winbox
# Sapu Desktop PC: sesudah WinBox layar masih grid Desktop,
# JANGAN ketuk kanvas (run#83 kena tile Web Browser).
# Back dari tiap aplikasi balik ke grid; bila tab Desktop
# yang kelihatan, ketuk tabnya dulu.
back_to_desktop() {
  key 4 2
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Command Prompt"' /tmp/ui.xml; then echo "grid Desktop kelihatan"; else tap_text "Desktop" 3; fi
}
tap_text "Command Prompt" 3
shot 17-pc-cmd; dump 17-pc-cmd
if grep -q 'Netly Command Prompt' shots/17-pc-cmd.xml; then echo "HASIL CMD terbuka OK"; else echo "HASIL CMD GAGAL"; fi
tap_text "Ketik" 2
type_text "ipconfig"
key 66 3
shot 18-pc-cmd-ipconfig; dump 18-pc-cmd-ipconfig
back_to_desktop
tap_text "IP Configuration" 3
shot 19-pc-ipconfig; dump 19-pc-ipconfig
back_to_desktop
tap_text "Web Browser" 3
shot 20-pc-browser; dump 20-pc-browser
back_to_desktop
tap_text "Email" 3
shot 21-pc-email; dump 21-pc-email
back_to_desktop
tap_text "FTP Client" 3
shot 22-pc-ftp; dump 22-pc-ftp
back_to_desktop
shot 23-akhir; dump 23-akhir
echo "SELESAI"
