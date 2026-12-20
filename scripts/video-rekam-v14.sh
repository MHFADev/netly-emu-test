#!/usr/bin/env bash
# REKAM video topologi Netly 2.1.7 v13: config Server LANGSUNG dari
# inspector Server1 yang selalu kebuka oleh double-tap zoom sesudah
# kabel (screenshot 05b v11+v12; v12 inspector itu ditutup lalu
# tap_device Server gagal semua arah -> DHCP mati -> HP APIPA, ping
# gagal). Urutan: kabel -> double-tap -> config Server -> router CLI.
# 3 segmen (concat seg1+seg2+seg3): seg1 taruh+kabel+Server,
# seg2 router+PC+AP, seg3 HP+finale+Fit. Alasan: seg1 v12 163 dtk
# dengan config Server gagal cepat; config berhasil +router di seg1
# yang sama = ~193 dtk > batas screenrecord 179, kepotong di CLI.
# v12 dasar: place+Fit+label v5, kabel ketuk LABEL v5, inspector ikon+config v7, clear_field dua arah (SSID v7 rusak Netly-WiFiKJ-WiFi). Estimasi dump ~55x1,5=82 + sleep/aksi ~55 = ~137 dtk <165. v7 lama: (540x960@240) — pola loop TERBUKTI.
#
# Dasar: helper test-219.sh (tap_text substring dump BIASA,
# tap_add_for baris model persis, tap_device ketuk IKON offset
# label: atas cx,y1-35 / kanan x2+55,cy+10 / kiri x1-55,cy+10 /
# bawah cx,y2+55, verifikasi tab Physical). Kegagalan v4-v6:
# ketuk pusat label, dump --compressed, Fit awal kekecilan,
# router keluar layar atas, kabel perbaikan dobel habiskan port.
#
# Layout ketuk lebih rendah dari v6 (+40..50y; bukti screenshot
# 03 v5/v6 label akhir bergeser -60y dari ketuk dan router v6
# hilang di atas Switch): Router 270,275 Switch 270,385
# Server 115,495 AP 425,495 PC 115,590 HP 425,590.
# TANPA Fit sampai finale. Urutan attempt ikon disesuaikan sisi
# label di screenshot v6: Server label di atas ikon -> bawah
# dulu; Smartphone label di kiri ikon -> kanan dulu; sisanya
# label di bawah ikon -> atas dulu. Tetap coba 4 arah loop.
# Kabel: sumber diverifikasi banner "Dari <nama> ... ketuk
# tujuan", tujuan diverifikasi hitungan kabel naik. Perbaikan
# hanya kabel yang belum nyambung (catat per kabel), sumber
# menggantung dibatalkan ketuk kanvas kosong 70,220 dulu.
# Keluar mode kabel: buka dock + ketuk chip Kabel lagi
# (toggle exitCableMode), verifikasi strip bukan Kabel: Otomatis.
#
# Isi: 6 perangkat (2911, 2960-24TT, Server-PT DNS+Mail+DHCP+
# HTTP, AP, PC static, HP wireless), 4 kabel, CLI router .1,
# server .10 + services, PC .20, AP Netly-WiFi, HP DHCP,
# ping + browser netly.local, Fit akhir tahan 3 dtk.
# Estimasi rekam: taruh 6x4=24 + kabel 4x5=20 + keluar kabel 3
# + CLI 12 + server 32 + PC 14 + AP 9 + HP 18 + finale 16 +
# fit 4 = ~152 detik (<165 target, <179 time-limit).
# Dump biasa terencana ~65-75x, sleep 0,35-1,2.
mkdir -p shots
DUMPS=0
REC_START=0
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
step() { echo "STEP $(date +%s) $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-0.5}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep "${2:-0.45}"; }
key() { echo "KEY $1"; adb shell input keyevent "$1"; sleep "${2:-0.55}"; }
swipe_up() { adb shell input swipe 270 720 270 380 450; sleep 0.35; }
swipe_down() { adb shell input swipe 270 380 270 720 450; sleep 0.35; }
clear_field() {
  # v7: SSID AP jadi Netly-WiFiKJ-WiFi (sisa teks lama). Bersihkan
  # dua arah: ke ujung DEL, ke awal forward-DEL.
  adb shell input keyevent 123
  adb shell input keyevent $(printf '67 %.0s' $(seq 1 40))
  adb shell input keyevent 122
  adb shell input keyevent $(printf '112 %.0s' $(seq 1 40))
  sleep 0.3
}
# Dump BIASA (loop), bukan --compressed.
dump_ui() {
  DUMPS=$((DUMPS+1))
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
}
has_text() { grep -qF "$1" /tmp/ui.xml; }
gate_dump() {
  if has_text "$2"; then echo "HASIL $1 LULUS"; else echo "HASIL $1 GAGAL pola '$2' tidak ketemu"; fi
}
# tap_text loop persis: substring text/content-desc, exact dulu.
coords_text() {
  python3 - "$1" <<'PY'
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
}
tap_text() {
  local label="$1" wait_s="${2:-0.7}" coords
  dump_ui
  coords=$(coords_text "$label")
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; sleep "$wait_s"; return 0; fi
  echo "TAP_TEXT GAGAL '$label' tidak ketemu"; sleep "$wait_s"; return 1
}
# tap_text + gulir terbatas; target y>835 belum aman diketuk.
tap_text_scroll() {
  local label="$1" max="${2:-4}" i=0 coords cy
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_text "$label")
    if [ -n "$coords" ]; then
      cy="${coords#* }"
      if [ "$cy" -le 835 ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; sleep 0.65; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "HASIL TAP_TEXT '$label' GAGAL sesudah $max gulir"
  return 1
}
find_text_scroll() {
  local label="$1" max="${2:-4}" i=0 coords cy
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_text "$label")
    if [ -n "$coords" ]; then
      cy="${coords#* }"
      if [ "$cy" -ge 240 ] && [ "$cy" -le 835 ]; then echo "FIND_TEXT '$label' kelihatan di $coords"; sleep 0.7; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "FIND_TEXT '$label' tidak kelihatan sesudah $max gulir"
  return 1
}
set_field() {
  local label="$1" value="$2" max="${3:-4}"
  step "set_field $label = $value"
  tap_text_scroll "$label" "$max" || return 1
  clear_field
  type_text "$value" 0.45
  key 4 0.5
}
close_nextstep() {
  dump_ui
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
  if [ -n "$coords" ]; then echo "TUTUP banner langkah -> $coords"; adb shell input tap $coords; sleep 0.6; else echo "banner langkah tidak ketemu"; fi
}
ensure_netly() {
  local stage="$1" fg
  fg=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|ResumedActivity")
  case "$fg" in
    *com.netsim.tkj.app*) echo "FOREGROUND OK ($stage)" ;;
    *)
      echo "HASIL RECOVERY foreground bukan Netly di tahap $stage: $fg"
      adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
      sleep 2.5
      ;;
  esac
}
# Koordinat IKON dari label, offset loop persis. Dump terakhir.
icon_coords() {
  python3 - "$1" "$2" <<'PY'
import re, sys
name, attempt = sys.argv[1], sys.argv[2]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name or (name == 'Server' and m.group(1).strip().startswith('Server')):
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        if attempt == 'atas': print(cx, max(y1 - 35, 160))
        elif attempt == 'kanan': print(x2 + 55, cy + 10)
        elif attempt == 'kiri': print(max(x1 - 55, 30), cy + 10)
        else: print(cx, y2 + 55)
        break
PY
}
attempt_order() {
  case "$1" in
    Server) echo "bawah atas kanan" ;;
    Smartphone0) echo "kanan atas kiri" ;;
    *) echo "atas kanan kiri" ;;
  esac
}
# tap_device loop: ketuk ikon, verifikasi Physical + header nama.
tap_device() {
  local name="$1" attempt coords
  for attempt in $(attempt_order "$name"); do
    dump_ui
    if has_text 'Physical'; then
      if grep -q "text=\"$name" /tmp/ui.xml; then echo "TAP_DEVICE '$name' inspector sudah kebuka"; return 0; fi
      echo "TAP_DEVICE '$name' inspector lain kebuka, tutup dulu"; tap_text "Tutup" 0.7 || true; dump_ui
    fi
    coords=$(icon_coords "$name" "$attempt")
    if [ -z "$coords" ]; then echo "TAP_DEVICE GAGAL '$name' label tidak ketemu"; return 1; fi
    echo "TAP_DEVICE '$name' $attempt -> $coords"
    adb shell input tap $coords; sleep 0.9
    dump_ui
    if has_text 'Physical'; then
      # Header inspector nama di kiri atas; cegah inspector tetangga.
      local hdr
      hdr=$(python3 - "$name" <<'PY'
import re, sys
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == sys.argv[1] or (sys.argv[1] == 'Server' and m.group(1).strip().startswith('Server')):
        x1, y1 = int(m.group(2)), int(m.group(3))
        if x1 < 220 and y1 < 170: print("ok"); break
PY
)
      if [ -n "$hdr" ]; then echo "TAP_DEVICE '$name' OK via $attempt"; return 0; fi
      echo "TAP_DEVICE '$name' $attempt membuka inspector lain, tutup"
      tap_text "Tutup" 0.7 || true
    fi
  done
  echo "HASIL TAP_DEVICE '$name' GAGAL semua arah"
  return 1
}
open_inspector() {
  local name="$1" tab="$2"
  ensure_netly "inspector-$name"
  if tap_device "$name"; then
    echo "HASIL inspector $name LULUS"
    tap_text "$tab" 0.8
    return 0
  fi
  echo "HASIL inspector $name GAGAL"
  return 1
}
close_inspector() {
  dump_ui
  if has_text 'Physical'; then tap_text "Tutup" 0.7 || echo "Tutup tidak ketemu"; else echo "inspector sudah tertutup"; fi
}
back_desktop() { tap_text "Kembali" 0.7 || echo "Kembali tidak ketemu, lanjut tanpa back-key"; }
cable_count() {
  python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
m = re.search(r'(\d+) kabel', xml)
print(m.group(1) if m else -1)
PY
}
# tap_add_for loop: +Tambah baris model persis.
tap_add_for() {
  local model="$1" coords
  dump_ui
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
  if [ -n "$coords" ]; then echo "TAP_ADD '$model' -> $coords"; adb shell input tap $coords; sleep 0.7; return 0; fi
  echo "TAP_ADD GAGAL '$model'"; return 1
}
# place_model loop dipangkas: Cari strip + field koordinat
# terbukti v6 (6/6 masuk), +Tambah baris persis via dump.
place_model() {
  local query="$1" model="$2" x="$3" y="$4" cari_y="${5:-666}"
  step "taruh $model di $x,$y"
  tap 404 "$cari_y" 0.65
  tap 270 282 0.45
  type_text "$query" 0.55
  key 4 0.6
  tap_add_for "$model"
  tap "$x" "$y" 0.85
}
tap_fit() { step "ketuk Fit/Pas ke Layar 117,573"; tap 117 573 0.9; }

echo "== install (sebelum rekam) =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome

start_rec() {
  adb shell rm -f "/sdcard/$1.mp4"
  adb shell screenrecord --bit-rate 12000000 --time-limit 179 "/sdcard/$1.mp4" &
  REC_PID=$!
  REC_START=$(date +%s)
  echo "== mulai screenrecord $1 =="
}
stop_rec() {
  echo "DURASI $1: $(( $(date +%s) - REC_START )) detik"
  adb shell pkill -INT screenrecord
  sleep 2
  kill $REC_PID 2>/dev/null
  adb pull "/sdcard/$1.mp4" "shots/$1.mp4"
}
start_rec seg1
sleep 1
step "masuk workspace kosong"
tap 470 111 0.9
shot 02-workspace-kosong

# --- Taruh 6 perangkat satu-satu, TANPA Fit ---
place_model "2911" "2911" 270 230 420
place_model "2960-24TT" "2960-24TT" 270 340
place_model "Server-PT" "Server-PT" 120 450
place_model "AccessPoint-PT" "AccessPoint-PT" 420 450
place_model "PC-PT" "PC-PT" 120 540
place_model "Smartphone-PT" "Smartphone-PT" 420 540
sleep 3
shot 03-semua-ditaruh
tap_fit
sleep 2
dump_ui; gate_dump "taruh-6-perangkat" "6 perangkat"

# --- Kabel Otomatis 4 via IKON ---
ensure_netly "kabel"
step "masuk mode kabel Otomatis"
tap 171 666 0.7
tap 86 573 0.7
CABLE_OK=""
# Koordinat PUSAT LABEL dari dump terakhir (pola v5: ketuk label
# di mode kabel memilih sumber; ketuk ikon v7 gagal 0/4).
label_coords() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == sys.argv[1] or (sys.argv[1] == 'Server' and m.group(1).strip().startswith('Server')):
        x1,y1,x2,y2 = map(int, m.groups()[1:])
        print((x1+x2)//2, (y1+y2)//2); break
PYEOF
}
cable_one() {
  local src="$1" dst="$2" label="$3" coords before after try
  dump_ui; before=$(cable_count)
  step "kabel $label label-tap ($src -> $dst, sebelum $before)"
  for try in 1 2 3; do
    dump_ui; coords=$(label_coords "$src")
    [ -z "$coords" ] && { echo "HASIL kabel $label GAGAL label $src kosong"; return 1; }
    echo "KABEL sumber $src label -> $coords"
    adb shell input tap $coords; sleep 0.7
    dump_ui; coords=$(label_coords "$dst")
    [ -z "$coords" ] && { echo "HASIL kabel $label GAGAL label $dst kosong"; return 1; }
    echo "KABEL tujuan $dst label -> $coords"
    if [ "$try" = "3" ]; then set -- $coords; adb shell input tap "$1" $(( $2 + 45 )); else adb shell input tap $coords; fi; sleep 0.9
    dump_ui; after=$(cable_count)
    echo "KABEL $label percobaan $try: $before -> $after"
    if [ "$after" -gt "$before" ] 2>/dev/null; then
      echo "HASIL kabel $label LULUS ($before -> $after)"
      CABLE_OK="$CABLE_OK $label"; return 0
    fi
    tap 70 220 0.6
  done
  echo "HASIL kabel $label GAGAL sesudah 3 percobaan label"
  return 1
}
cable_one Router0 Switch0 "Router-Switch"
cable_one Switch0 Server "Switch-Server"
cable_one Switch0 AP0 "Switch-AP"
cable_one Switch0 PC0 "Switch-PC"
dump_ui; N=$(cable_count); echo "KABEL terhitung: $N (ok:$CABLE_OK)"
if [ "$N" != "4" ]; then
  echo "HASIL kabel-4 putaran-1 GAGAL ($N kabel), perbaikan HANYA yang belum"
  tap 70 220 0.7
  case "$CABLE_OK" in *"Router-Switch"*) ;; *) cable_one Router0 Switch0 "Router-Switch" ;; esac
  case "$CABLE_OK" in *"Switch-Server"*) ;; *) cable_one Switch0 Server "Switch-Server" ;; esac
  case "$CABLE_OK" in *"Switch-AP"*) ;; *) cable_one Switch0 AP0 "Switch-AP" ;; esac
  case "$CABLE_OK" in *"Switch-PC"*) ;; *) cable_one Switch0 PC0 "Switch-PC" ;; esac
  dump_ui; N=$(cable_count); echo "KABEL sesudah perbaikan: $N"
fi
gate_dump "kabel-4" "4 kabel"
shot 05-semua-terkabel
# Keluar mode kabel: buka dock + chip Kabel lagi, verifikasi.
step "keluar mode kabel via chip Kabel"
for i in 1 2; do
  tap 171 666 0.7
  tap 86 573 0.8
  dump_ui
  if has_text "Kabel: Otomatis"; then echo "masih mode kabel, ulangi keluar ($i)"; else echo "HASIL keluar-mode-kabel LULUS"; break; fi
done
# Reset zoom 100% sesudah kabel: ketuk teks persen klaster zoom
# (resetView) supaya ikon besar lagi buat inspector.
step "lipat dock + zoom in ketuk dua kali sesudah kabel"
tap 490 465 0.9
adb shell input tap 150 250; sleep 0.15; adb shell input tap 150 250; sleep 1.0
adb shell input tap 150 250; sleep 0.15; adb shell input tap 150 250; sleep 1.0
shot 05b-zoom-reset

# --- SATU server DULU: inspector Server1 sudah kebuka oleh
# double-tap zoom di atas (05b v11+v12). JANGAN ditutup: langsung
# tab Config + config. Fallback blok lama bila bukan Server. ---
config_server_body() {
  set_field "IPv4 Address" "192.168.1.10" 2
  tap_text_scroll "Terapkan IP Interface" 2
  sleep 0.4
  tap_text_scroll "DHCP Server" 2
  sleep 0.4
  dump_ui; gate_dump "dhcp-pool" "Pool Network"
  tap_text_scroll "DNS Server" 2
  sleep 0.4
  set_field "Record (domain=IP)" "netly.local=192.168.1.10" 2
  find_text_scroll "HTTP Server" 2 || true
  echo "HTTP ditampilkan, status tetap ON bawaan"
  tap_text_scroll "Email (SMTP/POP3)" 2
  sleep 0.4
  tap_text_scroll "Simpan Services" 6
  sleep 0.4
  shot 07-services-server
  dump_ui; gate_dump "server-services" "tersimpan"
  close_inspector
}
step "konfig Server static 192.168.1.10 + DHCP/DNS/HTTP/Email"
ensure_netly "server"
dump_ui
SERVER_HDR=$(python3 - <<'PYEOF'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
if 'text="Physical"' in xml:
    for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
        if m.group(1).strip().startswith('Server') and int(m.group(2)) < 220 and int(m.group(3)) < 170:
            print(m.group(1).strip()); break
PYEOF
)
if [ -n "$SERVER_HDR" ]; then
  echo "HASIL inspector Server LULUS via double-tap zoom ($SERVER_HDR sudah kebuka)"
  tap_text "Config" 0.8
  config_server_body
elif open_inspector Server Config; then
  config_server_body
else
  echo "HASIL server-services GAGAL inspector"
fi

# --- POTONG SEGMEN 1: taruh+kabel+Server selesai. ---
close_inspector
sleep 1
stop_rec seg1
start_rec seg2
sleep 1

# --- Router CLI .1 (awal seg2) ---
step "konfig router CLI 192.168.1.1"
if open_inspector Router0 CLI; then
  tap 145 756 0.6
  for cmd in "enable" "configure terminal" "interface g0/0" "ip address 192.168.1.1 255.255.255.0" "no shutdown" "end"; do
    step "cli: $cmd"
    type_text "$cmd" 0.35
    key 66 0.55
  done
  shot 06-router-cli
  dump_ui
  if has_text "Router0#" || has_text "config"; then echo "HASIL cli-router LULUS"; else echo "HASIL cli-router GAGAL pola Router0#/config tidak ketemu"; fi
  key 4 0.5
  close_inspector
else
  echo "HASIL cli-router GAGAL inspector tidak kebuka"
fi

# --- PC static .20 gw .1 dns .10 ---
step "konfig PC static 192.168.1.20"
ensure_netly "pc-static"
if open_inspector PC0 Desktop; then
  tap_text_scroll "IP Configuration" 2
  set_field "IPv4 Address" "192.168.1.20" 2
  set_field "Default Gateway" "192.168.1.1" 2
  set_field "DNS Server" "192.168.1.10" 2
  swipe_down; swipe_down
  tap_text_scroll "Simpan Static" 2
  sleep 0.9
  shot 08-pc-static
  dump_ui; gate_dump "pc-static" "Konfigurasi IP static tersimpan"
  back_desktop
  close_inspector
else
  echo "HASIL pc-static GAGAL inspector"
fi

# --- AP SSID Netly-WiFi ---
step "konfig AP SSID Netly-WiFi"
ensure_netly "ap"
if open_inspector AP0 Config; then
  set_field "SSID" "Netly-WiFi" 3
  tap_text_scroll "Simpan Wireless" 3
  sleep 0.9
  dump_ui; gate_dump "ap-ssid" "Netly-WiFi"
  close_inspector
else
  echo "HASIL ap-ssid GAGAL inspector"
fi

# --- POTONG SEGMEN 2: router+PC+AP selesai, seg3 HP+finale. ---
close_inspector
sleep 1
stop_rec seg2
start_rec seg3
sleep 1

# --- HP connect wireless + DHCP ---
step "HP connect Netly-WiFi + DHCP"
ensure_netly "hp"
if open_inspector Smartphone0 Desktop; then
  tap_text_scroll "IP Configuration" 2
  set_field "SSID tujuan" "Netly-WiFi" 6
  set_field "WPA2 Passphrase" "tkj12345" 2
  swipe_up
  tap_text_scroll "Hubungkan Wireless" 2
  sleep 2.5
  dump_ui; gate_dump "hp-wireless" "Terhubung ke"
  swipe_down; swipe_down; swipe_down
  tap_text_scroll "Aktifkan DHCP" 5
  sleep 1.8
  shot 11-hp-dhcp
  dump_ui; gate_dump "hp-dhcp" "192.168.1."
  back_desktop
  close_inspector
else
  echo "HASIL hp GAGAL inspector"
fi

# --- Finale PC ping + browser ---
step "finale PC ping 192.168.1.10"
ensure_netly "finale"
if open_inspector PC0 Desktop; then
  tap_text_scroll "Command Prompt" 2
  tap_text_scroll "ping 192.168.1.2" 1 || tap 200 507 0.5
  type_text "ping 192.168.1.10" 0.45
  key 66 2.0
  shot 12-pc-ping
  dump_ui; gate_dump "ping" "Reply from 192.168.1.10"
  back_desktop
  step "finale PC browser http://netly.local"
  swipe_down; tap_text_scroll "Web Browser" 2
  dump_ui
  URLC=$(coords_text "smk-tkj.sch.id")
  if [ -n "$URLC" ]; then adb shell input tap $URLC; sleep 0.5; else tap 200 222 0.5; fi
  clear_field
  type_text "http://netly.local" 0.45
  key 66 2.0
  dump_ui; gate_dump "web" "netly"
  back_desktop
  close_inspector
else
  echo "HASIL finale GAGAL inspector PC"
fi

step "Fit akhir, tahan topologi utuh"
ensure_netly "fit"
close_inspector
tap_fit
sleep 3
shot 14-topologi-akhir
dump_ui
gate_dump "topologi-akhir" "6 perangkat"
gate_dump "kabel-akhir" "4 kabel"
echo "TOTAL DUMP: $DUMPS"
stop_rec seg3
ls -lh shots/
echo "== selesai rekam v13 seg1+seg2+seg3 =="
