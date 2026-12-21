# Tes manual Netly 2.3.8 (540x960@240): chip CMD utuh + ipconfig sebaris, tombol Aktifkan DHCP utuh, pesan Traffic tanpa FTP, sapu GUI Services Server. Tanpa import .npt.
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
# CMD: chip harus utuh kelihatan (kotak 216dp 2.3.8) dan
# nilai ipconfig sebaris dengan labelnya.
tap_text "Command Prompt" 3
shot 06-pc-cmd; dump 06-pc-cmd
tap_text "ipconfig" 3
shot 07-pc-cmd-chip-ipconfig; dump 07-pc-cmd-chip-ipconfig
if grep -q 'IPv4 Address . . : 0.0.0.0' shots/07-pc-cmd-chip-ipconfig.xml; then echo "HASIL ipconfig sebaris OK"; else echo "HASIL ipconfig sebaris CEK MANUAL"; fi
back_to_desktop
tap_text "IP Configuration" 3
shot 08-pc-ipconfig; dump 08-pc-ipconfig
if grep -q 'text="Aktifkan DHCP"' shots/08-pc-ipconfig.xml; then echo "HASIL tombol Aktifkan DHCP ada OK"; else echo "HASIL tombol Aktifkan DHCP GAGAL"; fi
back_to_desktop
tap_text "Traffic Generator" 3
shot 09-pc-traffic; dump 09-pc-traffic
tap_text "Kirim Trafik" 3
shot 10-pc-traffic-kirim; dump 10-pc-traffic-kirim
if grep -q 'Trafik gagal terkirim' shots/10-pc-traffic-kirim.xml && ! grep -q 'FTP gagal' shots/10-pc-traffic-kirim.xml; then echo "HASIL pesan Traffic tanpa FTP OK"; else echo "HASIL pesan Traffic GAGAL"; fi
back_to_desktop
# Keluar inspector PC -> kanvas, taruh Server-PT manual.
key 4 2
key 4 2
shot 11-kanvas; dump 11-kanvas
place_model "Server-PT" "Server-PT" 270 620 "12"
tap 270 620 3
shot 13-server-inspector; dump 13-server-inspector
tap_text "Config" 3
shot 14-server-config; dump 14-server-config
# Gulir ke Services Server (di bawah hostname/IP interface)
for i in 1 2 3 4; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Services Server"' /tmp/ui.xml; then echo "Services Server kelihatan (gulir ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 15-server-services; dump 15-server-services
if grep -q 'text="DHCP Server"' shots/15-server-services.xml; then echo "HASIL Services DHCP OK"; else echo "HASIL Services DHCP CEK MANUAL"; fi
adb shell input swipe 270 750 270 300 400; sleep 2
shot 16-server-services-bawah; dump 16-server-services-bawah
adb shell input swipe 270 750 270 300 400; sleep 2
shot 17-server-services-bawah2; dump 17-server-services-bawah2
tap_text "Simpan Services" 3
shot 18-server-simpan-services; dump 18-server-simpan-services
if grep -qi 'services tersimpan\|tersimpan' shots/18-server-simpan-services.xml; then echo "HASIL Simpan Services OK"; else echo "HASIL Simpan Services CEK MANUAL"; fi
adb shell input swipe 270 750 270 300 400; sleep 2
shot 19-server-http-editor; dump 19-server-http-editor
shot 20-akhir; dump 20-akhir
echo "SELESAI"
