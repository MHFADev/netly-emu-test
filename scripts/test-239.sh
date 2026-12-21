# Tes manual Netly 2.3.9 (540x960@240): petunjuk fungsi toggle Services + pill gulir pojok kanan, sapu GUI ASA-5506-X + WLC-2504. Tanpa import .npt.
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
place_model "Server-PT" "Server-PT" 270 400 "03"
tap 270 400 3
shot 04-server-inspector; dump 04-server-inspector
tap_text "Config" 3
shot 05-server-config; dump 05-server-config
for i in 1 2 3 4 5; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Services Server"' /tmp/ui.xml; then echo "Services Server kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 06-server-services; dump 06-server-services
if grep -q 'text="DHCP Server"' shots/06-server-services.xml; then echo "HASIL Services DHCP OK"; else echo "HASIL Services DHCP CEK MANUAL"; fi
adb shell input swipe 270 750 270 300 400; sleep 2
shot 07-server-services-bawah; dump 07-server-services-bawah
adb shell input swipe 270 750 270 300 400; sleep 2
shot 08-server-services-bawah2; dump 08-server-services-bawah2
for i in 1 2 3; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Simpan Services"' /tmp/ui.xml; then echo "Simpan Services kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 300 400; sleep 2
done
shot 09-server-simpan-tombol; dump 09-server-simpan-tombol
tap_text "Simpan Services" 3
shot 10-server-simpan-services; dump 10-server-simpan-services
if grep -qi 'tersimpan' shots/10-server-simpan-services.xml; then echo "HASIL Simpan Services OK"; else echo "HASIL Simpan Services CEK MANUAL"; fi
adb shell input swipe 270 750 270 300 400; sleep 2
shot 11-server-http-editor; dump 11-server-http-editor
adb shell input swipe 270 750 270 300 400; sleep 2
shot 12-server-http-editor2; dump 12-server-http-editor2
shot 13-akhir; dump 13-akhir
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
place_model "Server-PT" "Server-PT" 270 380 "03"
tap 270 380 3
shot 04-server-inspector; dump 04-server-inspector
tap_text "Config" 3
for i in 1 2 3 4 5 6; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'text="Services Server"' /tmp/ui.xml; then echo "Services Server kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 05-services-atas; dump 05-services-atas
if grep -q 'Bagi alamat IP otomatis' shots/05-services-atas.xml; then echo "HASIL petunjuk DHCP OK"; else echo "HASIL petunjuk DHCP CEK MANUAL"; fi
if grep -q 'Masih ada isi di bawah' shots/05-services-atas.xml; then echo "HASIL pill gulir baru OK"; else echo "HASIL pill gulir CEK MANUAL"; fi
adb shell input swipe 270 750 270 300 400; sleep 2
shot 06-services-tengah; dump 06-services-tengah
adb shell input swipe 270 750 270 300 400; sleep 2
shot 07-services-bawah; dump 07-services-bawah
if grep -qi 'catatan log\|Sumber waktu\|Pantau perangkat\|Login terpusat' shots/06-services-tengah.xml shots/07-services-bawah.xml; then echo "HASIL petunjuk Syslog/NTP/SNMP/AAA OK"; else echo "HASIL petunjuk bawah CEK MANUAL"; fi
key 4 2
shot 08-balik-kanvas; dump 08-balik-kanvas
place_model "ASA-5506" "ASA-5506-X" 150 620 "09"
tap_device "ASA0" 3
shot 10-asa-inspector; dump 10-asa-inspector
tap_text "Config" 3
shot 11-asa-config; dump 11-asa-config
for i in 1 2 3 4; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'ASA Firewall' /tmp/ui.xml; then echo "ASA Firewall kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 12-asa-firewall; dump 12-asa-firewall
if grep -q 'ASA Firewall' shots/12-asa-firewall.xml; then echo "HASIL panel ASA OK"; else echo "HASIL panel ASA CEK MANUAL"; fi
key 4 2
place_model "WLC-2504" "WLC-2504" 390 620 "13"
tap_device "WLC0" 3
shot 14-wlc-inspector; dump 14-wlc-inspector
tap_text "Config" 3
shot 15-wlc-config; dump 15-wlc-config
for i in 1 2 3 4; do
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Wireless Controller' /tmp/ui.xml; then echo "Wireless Controller kelihatan (cek ke-$i)"; break; fi
  adb shell input swipe 270 750 270 350 400; sleep 2
done
shot 16-wlc-panel; dump 16-wlc-panel
if grep -q 'Wireless Controller' shots/16-wlc-panel.xml; then echo "HASIL panel WLC OK"; else echo "HASIL panel WLC CEK MANUAL"; fi
shot 17-akhir; dump 17-akhir
echo "SELESAI"
