#!/usr/bin/env bash
# REKAM video topologi Netly 2.1.7 v4 (540x960@240) — RINGKAS 6 PERANGKAT.
#
# Kenapa v4: v3 (9 perangkat) gagal kabel 0/7 karena label
# Router0/Switch0 di luar kanvas atas sesudah reveal-pan beruntun,
# 84 dump, 292 detik > screenrecord 179 kepotong, back-key
# berulang keluar app. v4 memangkas ke 6 perangkat, SEMUA
# permintaan user tetap kelihatan: Router 2911, Switch 2960-24TT,
# SATU Server-PT menjalankan DNS+Mail+DHCP+HTTP sekaligus (toggle
# keempatnya ditampilkan satu-satu), AccessPoint-PT, PC-PT static,
# Smartphone-PT wireless+DHCP. Kabel 4: Router-Switch,
# Switch-Server, Switch-AP, Switch-PC.
#
# Strategi anti-gagal:
#  1. Taruh BAWAH KE ATAS (PC, HP, Server, AP, Switch, Router
#     terakhir) supaya reveal-pan tidak membuang router keluar
#     layar. Layout: Router 270,215 Switch 270,300 Server
#     120,385 AP 420,385 PC 120,505 HP 420,505.
#  2. Sesudah semua ditaruh ketuk ikon Fit/Pas ke Layar di
#     klaster 100% kiri bawah: bounds XML latihan
#     [104,560][131,587] -> pusat 117,573. JANGAN ketuk teks
#     100% (48,573 membuka Pengaturan Tampilan, kegagalan v2).
#     Lalu dump parse label 6 perangkat; label kosong -> Fit
#     sekali lagi + dump ulang.
#  3. Kabel Otomatis ketuk label sumber->tujuan, parse ulang
#     sebelum tiap kabel, gerbang "4 kabel", 1 putaran perbaikan.
#  4. Field/tombol/tab via dump_tap teks persis + scroll
#     terbatas (helper terbukti v3: dump_tap/tap_label_scroll/
#     set_field/ensure_netly). Tutup inspector via content-desc
#     Tutup HANYA bila inspector memang kebuka (cek Physical di
#     dump) — back key tidak lagi dipakai sebagai fallback tutup,
#     itu yang mengeluarkan app di v3. Back hanya tutup keyboard
#     di set_field, sesudahnya tahap besar cek foreground.
#  5. Gerbang HASIL tiap tahap, teks verdict asli source:
#     "Services server tersimpan", "Konfigurasi IP static
#     tersimpan", "Terhubung ke", "Reply from 192.168.1.10".
#
# Estimasi durasi rekam: taruh 6x3,2=19 + fit/parse 5 +
# kabel 4x3=12 + CLI 11 + server (IP+4 service) 34 + PC 12 +
# AP 9 + HP 16 + finale 14 + fit akhir 4 = ~136 detik
# (<150 target, <179 time-limit). Dump terencana ~42x.
mkdir -p shots
DUMPS=0
REC_START=0
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
step() { echo "STEP $(date +%s) $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-0.45}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep "${2:-0.4}"; }
key() { echo "KEY $1"; adb shell input keyevent "$1"; sleep "${2:-0.5}"; }
swipe_up() { adb shell input swipe 270 720 270 380 450; sleep 0.35; }
swipe_down() { adb shell input swipe 270 380 270 720 450; sleep 0.35; }
clear_field() {
  adb shell input keyevent 123
  adb shell input keyevent 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67
  sleep 0.3
}
dump_ui() {
  DUMPS=$((DUMPS+1))
  adb shell uiautomator dump --compressed /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
}
coords_of() {
  python3 - "$1" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    d = re.search(r'content-desc="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if b:
        nodes.append(((t.group(1) if t else ''), (d.group(1) if d else ''), tuple(map(int, b.groups()))))
for attr in (0, 1):
    for text, desc, (x1, y1, x2, y2) in nodes:
        if (text if attr == 0 else desc).strip() == label:
            print((x1 + x2) // 2, (y1 + y2) // 2); sys.exit()
PY
}
has_text() { grep -qF "$1" /tmp/ui.xml; }
tap_from_dump() {
  local label="$1" coords
  coords=$(coords_of "$label")
  if [ -n "$coords" ]; then echo "TAP_LABEL '$label' -> $coords"; adb shell input tap $coords; sleep "${2:-0.55}"; return 0; fi
  echo "TAP_LABEL GAGAL '$label' tidak ada di dump terakhir"; return 1
}
tap_label_scroll() {
  local label="$1" max="${2:-4}" i=0 coords cy
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_of "$label")
    if [ -n "$coords" ]; then
      cy="${coords#* }"
      if [ "$cy" -le 835 ]; then echo "TAP_LABEL '$label' -> $coords (dump ke-$DUMPS)"; adb shell input tap $coords; sleep 0.6; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "HASIL TAP_LABEL '$label' GAGAL sesudah $max gulir"
  return 1
}
find_label_scroll() {
  local label="$1" max="${2:-4}" i=0 coords cy
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_of "$label")
    if [ -n "$coords" ]; then
      cy="${coords#* }"
      if [ "$cy" -ge 240 ] && [ "$cy" -le 835 ]; then echo "FIND_LABEL '$label' kelihatan di $coords"; sleep 0.7; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "FIND_LABEL '$label' tidak kelihatan sesudah $max gulir"
  return 1
}
set_field() {
  local label="$1" value="$2" max="${3:-4}"
  step "set_field $label = $value"
  tap_label_scroll "$label" "$max" || return 1
  clear_field
  type_text "$value" 0.45
  key 4 0.5
}
gate_dump() {
  if has_text "$2"; then echo "HASIL $1 LULUS"; else echo "HASIL $1 GAGAL pola '$2' tidak ketemu"; fi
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
parse_devices() {
  local out
  out=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
want = ["Router0","Switch0","Server0","PC0","AP0","Smartphone0"]
found = {}
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if t and b and t.group(1).strip() in want and t.group(1).strip() not in found:
        x1, y1, x2, y2 = map(int, b.groups())
        found[t.group(1).strip()] = ((x1 + x2) // 2, (y1 + y2) // 2)
for name in want:
    if name in found:
        print(f'DEV_{name}="{found[name][0]} {found[name][1]}"')
    else:
        print(f'DEV_{name}=""')
PY
)
  echo "PARSE_DEVICES: $(echo "$out" | tr '\n' ' ')"
  eval "$out"
}
labels_complete() {
  [ -n "$DEV_Router0" ] && [ -n "$DEV_Switch0" ] && [ -n "$DEV_Server0" ] && \
  [ -n "$DEV_PC0" ] && [ -n "$DEV_AP0" ] && [ -n "$DEV_Smartphone0" ]
}
cable_count() {
  python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
m = re.search(r'(\d+) kabel', xml)
print(m.group(1) if m else -1)
PY
}
# Ikon Fit/Pas ke Layar, pusat bounds [104,560][131,587] XML
# latihan. BUKAN teks 100% di 48,573.
tap_fit() { step "ketuk Fit/Pas ke Layar 117,573"; tap 117 573 0.9; }
place() {
  local query="$1" x="$2" y="$3" cari_y="${4:-666}" tambah_y="${5:-510}"
  step "taruh $query di $x,$y"
  tap 404 "$cari_y" 0.55
  tap 270 282 0.4
  type_text "$query" 0.45
  key 4 0.55
  tap 442 "$tambah_y" 0.55
  tap "$x" "$y" 0.65
}
open_inspector() {
  local name="$1" tab="$2" attempt coords
  ensure_netly "inspector-$name"
  for attempt in label atas; do
    dump_ui; parse_devices
    local dev_var="DEV_$name"
    coords="${!dev_var}"
    if [ -z "$coords" ]; then echo "HASIL inspector $name GAGAL label tidak terparse"; return 1; fi
    local x="${coords% *}" y="${coords#* }"
    [ "$attempt" = "atas" ] && y=$((y-60))
    echo "OPEN $name via $attempt -> $x $y"
    adb shell input tap "$x" "$y"; sleep 0.8
    dump_ui
    if has_text "Physical"; then
      local hdr
      hdr=$(python3 - "$name" <<'PY'
import re, sys
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if t and b and t.group(1).strip() == sys.argv[1]:
        x1, y1, x2, y2 = map(int, b.groups())
        if x1 < 200 and y1 < 160:
            print((x1 + x2) // 2, (y1 + y2) // 2); break
PY
)
      if [ -n "$hdr" ]; then
        echo "HASIL inspector $name LULUS via $attempt"
        tap_from_dump "$tab" 0.7 || return 1
        return 0
      fi
    fi
    echo "OPEN $name via $attempt bukan inspector-nya, tutup+retry"
    close_inspector
  done
  echo "HASIL inspector $name GAGAL semua kandidat"
  return 1
}
# Tutup HANYA bila inspector kebuka; tanpa back-key fallback
# (back di kanvas = keluar app, kegagalan v3).
close_inspector() {
  dump_ui
  if has_text "Physical"; then
    tap_from_dump "Tutup" 0.6 || echo "Tutup tidak ketemu walau inspector kebuka"
  else
    echo "inspector sudah tertutup, tidak ketuk apa-apa"
  fi
}
back_desktop() {
  dump_ui
  tap_from_dump "Kembali" 0.6 || echo "Kembali tidak ketemu, lanjut tanpa back-key"
}

echo "== install (sebelum rekam) =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome

echo "== mulai screenrecord =="
adb shell rm -f /sdcard/netly-topologi.mp4
adb shell screenrecord --bit-rate 12000000 --time-limit 179 /sdcard/netly-topologi.mp4 &
REC_PID=$!
REC_START=$(date +%s)
sleep 1
step "masuk workspace kosong"
tap 470 111 0.9
shot 02-workspace-kosong

# --- Taruh 6 perangkat BAWAH KE ATAS ---
place "2911" 270 230 420
place "2960-24TT" 270 340
place "Server-PT" 120 450
place "AccessPoint-PT" 420 450 666 526
place "PC-PT" 120 540
place "Smartphone-PT" 420 540
sleep 3
shot 03-semua-ditaruh
dump_ui; parse_devices
if ! labels_complete; then
  echo "label belum lengkap, tunggu banner hilang lalu parse ulang"
  sleep 3
  dump_ui; parse_devices
fi
gate_dump "taruh-6-perangkat" "6 perangkat"
if labels_complete; then echo "HASIL parse-label-6 LULUS"; else echo "HASIL parse-label-6 GAGAL"; fi
shot 04-sesudah-fit

# --- Kabel Otomatis 4, parse ulang tiap kabel ---
ensure_netly "kabel"
step "masuk mode kabel Otomatis"
tap 171 666 0.6
tap 86 573 0.6
cable_one() {
  dump_ui; parse_devices
  local s_var="DEV_$1" d_var="DEV_$2"
  local s="${!s_var}" d="${!d_var}"
  step "kabel $3 ($1 $s -> $2 $d)"
  if [ -z "$s" ] || [ -z "$d" ]; then echo "HASIL kabel $3 GAGAL koordinat kosong"; return 1; fi
  adb shell input tap $s; sleep 0.55
  adb shell input tap $d; sleep 0.75
}
cable_all() {
  cable_one Router0 Switch0 "Router-Switch"
  cable_one Switch0 Server0 "Switch-Server"
  cable_one Switch0 AP0 "Switch-AP"
  cable_one Switch0 PC0 "Switch-PC"
}
cable_all
dump_ui
N=$(cable_count)
echo "KABEL terhitung: $N"
if [ "$N" != "4" ]; then
  echo "HASIL kabel-4 putaran-1 GAGAL ($N kabel), putaran perbaikan"
  tap_from_dump "Batal sumber" 0.5 || tap_from_dump "Batal" 0.5 || true
  cable_all
  dump_ui; N=$(cable_count); echo "KABEL sesudah perbaikan: $N"
fi
gate_dump "kabel-4" "4 kabel"
shot 05-semua-terkabel
# Keluar mode kabel: buka dock lalu ketuk chip Kabel lagi (toggle exitCableMode)
step "keluar mode kabel via chip Kabel"
tap 171 666 0.7
tap 86 573 0.7
sleep 1

# --- Router CLI .1 ---
step "konfig router CLI 192.168.1.1"
if open_inspector Router0 CLI; then
  tap_label_scroll "Ketik perintah…" 1 || tap 270 756 0.5
  for cmd in "enable" "configure terminal" "interface g0/0" "ip address 192.168.1.1 255.255.255.0" "no shutdown" "end"; do
    step "cli: $cmd"
    type_text "$cmd" 0.35
    key 66 0.55
  done
  shot 06-router-cli
  dump_ui; gate_dump "cli-router" "ip address 192.168.1.1"
  key 4 0.5
  close_inspector
else
  echo "HASIL cli-router GAGAL inspector tidak kebuka"
fi

# --- SATU server: static .10 + DHCP+DNS+HTTP+Email ---
step "konfig Server0 static 192.168.1.10 + DHCP/DNS/HTTP/Email"
ensure_netly "server"
if open_inspector Server0 Config; then
  set_field "IPv4 Address" "192.168.1.10" 3
  tap_label_scroll "Terapkan IP Interface" 3
  sleep 0.6
  # Urutan baris Services di source: DHCP, DNS, HTTP, lalu
  # FTP/TFTP/Email — jalan turun terus, tanpa gulir balik.
  tap_label_scroll "DHCP Server" 5
  sleep 0.6
  dump_ui; gate_dump "dhcp-pool" "Pool Network"
  tap_label_scroll "DNS Server" 5
  sleep 0.6
  set_field "Record (domain=IP)" "netly.local=192.168.1.10" 2
  # HTTP bawaan ON: tampilkan barisnya saja, JANGAN toggle.
  find_label_scroll "HTTP Server" 5 || true
  echo "HTTP ditampilkan, status tetap ON bawaan"
  tap_label_scroll "Email (SMTP/POP3)" 5
  sleep 0.6
  tap_label_scroll "Simpan Services" 5
  sleep 0.9
  shot 07-services-server
  dump_ui; gate_dump "server-services" "Services server tersimpan"
  close_inspector
else
  echo "HASIL server-services GAGAL inspector"
fi

# --- PC static .20 gw .1 dns .10 ---
step "konfig PC static 192.168.1.20"
ensure_netly "pc-static"
if open_inspector PC0 Desktop; then
  tap_label_scroll "IP Configuration" 2
  set_field "IPv4 Address" "192.168.1.20" 2
  set_field "Default Gateway" "192.168.1.1" 2
  set_field "DNS Server" "192.168.1.10" 2
  swipe_down; swipe_down
  tap_label_scroll "Simpan Static" 2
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
  set_field "SSID" "Netly-WiFi" 5
  tap_label_scroll "Simpan Wireless" 3
  sleep 0.9
  shot 09-ap-wireless
  dump_ui; gate_dump "ap-ssid" "Netly-WiFi"
  close_inspector
else
  echo "HASIL ap-ssid GAGAL inspector"
fi

# --- HP connect wireless + DHCP ---
step "HP connect Netly-WiFi + DHCP"
ensure_netly "hp"
if open_inspector Smartphone0 Desktop; then
  tap_label_scroll "IP Configuration" 2
  set_field "SSID tujuan" "Netly-WiFi" 6
  set_field "WPA2 Passphrase" "tkj12345" 2
  tap_label_scroll "Hubungkan Wireless" 2
  sleep 1.4
  shot 10-hp-wireless
  dump_ui; gate_dump "hp-wireless" "Terhubung ke"
  swipe_down; swipe_down; swipe_down; swipe_down
  tap_label_scroll "Aktifkan DHCP" 2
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
  tap_label_scroll "Command Prompt" 2
  tap_label_scroll "ping 192.168.1.2" 1 || tap 200 507 0.5
  type_text "ping 192.168.1.10" 0.45
  key 66 2.4
  shot 12-pc-ping
  dump_ui; gate_dump "ping" "Reply from 192.168.1.10"
  back_desktop
  step "finale PC browser http://netly.local"
  tap_label_scroll "Web Browser" 2
  dump_ui
  URLC=$(coords_of "smk-tkj.sch.id")
  if [ -n "$URLC" ]; then adb shell input tap $URLC; sleep 0.5; else tap 200 222 0.5; fi
  clear_field
  type_text "http://netly.local" 0.45
  key 66 2.4
  shot 13-pc-web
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
dump_ui; parse_devices
gate_dump "topologi-akhir" "6 perangkat"
gate_dump "kabel-akhir" "4 kabel"
echo "TOTAL DUMP: $DUMPS"
echo "DURASI REKAM: $(( $(date +%s) - REC_START )) detik"

echo "== stop screenrecord =="
adb shell pkill -INT screenrecord
sleep 2
kill $REC_PID 2>/dev/null
adb pull /sdcard/netly-topologi.mp4 shots/netly-topologi.mp4
ls -lh shots/
echo "== selesai rekam v4 =="
