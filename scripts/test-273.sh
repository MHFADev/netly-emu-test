#!/bin/bash
# Test 2.7.3: panel depan MikroTik (Physical) + dialog aksesori/Kerapian.
# Berbasis scripts/test-272.sh (launch, welcome, helper, penempatan, kabel
# Otomatis disalin persis). Layar portrait 540x960, semua x<540. Non-fatal.
mkdir -p shots

# ---------- helper (dari test-272.sh) ----------
shot() { adb exec-out screencap -p > "shots/$1.png"; adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1; adb pull /sdcard/win.xml "shots/$1.xml" >/dev/null 2>&1; }
tap() { adb shell input tap "$1" "$2"; sleep "${3:-1}"; }
key() { adb shell input keyevent "$1"; sleep "${2:-1}"; }
type_text() { adb shell input text "$1"; sleep 1; }
# tap_text <tag> <substring> : cari di dump terakhir (shots/<tag>.xml), ketuk tengah bounds.
tap_text() {
  python3 - "$1" "$2" <<'PYEOF'
import re,subprocess,sys
tag,needle=sys.argv[1],sys.argv[2]
xml=open(f'shots/{tag}.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if needle.lower() in m.group(1).lower():
        x=(int(m.group(2))+int(m.group(4)))//2; y=(int(m.group(3))+int(m.group(5)))//2
        print(f"tap_text '{needle}' di {x},{y} (\"{m.group(1)}\")")
        subprocess.run(['adb','shell','input','tap',str(x),str(y)])
        sys.exit(0)
print(f"tap_text '{needle}' TIDAK KETEMU di {tag}")
sys.exit(1)
PYEOF
  sleep 2
}
close_nextstep() { shot tmp; tap_text tmp "Nanti saja"; }
# tap_add_for <tag> <model> : ketuk tombol "+ Tambah" di baris model itu.
tap_add_for() {
  python3 - "$1" "$2" <<'PYEOF'
import re,subprocess,sys
tag,model=sys.argv[1],sys.argv[2]
xml=open(f'shots/{tag}.xml',encoding='utf-8',errors='ignore').read()
items=[(m.group(1),*map(int,m.groups()[1:])) for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml)]
my=None
for t,x1,y1,x2,y2 in items:
    if t.strip()==model: my=(y1+y2)//2; break
best=None
for t,x1,y1,x2,y2 in items:
    if 'Tambah' in t:
        cy=(y1+y2)//2
        if my is not None and abs(cy-my)<80: best=((x1+x2)//2,cy); break
        if best is None: best=((x1+x2)//2,cy)
if best:
    print(f"tap +Tambah utk {model} di {best}")
    subprocess.run(['adb','shell','input','tap',str(best[0]),str(best[1])])
else:
    print(f"+Tambah utk {model} TIDAK KETEMU")
PYEOF
  sleep 2
}
# place_model <query> <model> <x> <y> <tag>
place_model() {
  shot "$5a"; tap_text "$5a" "Perangkat"; shot "$5b"; tap_text "$5b" "Cari perangkat"
  type_text "$1"; shot "$5c"; tap_add_for "$5c" "$2"; shot "$5d"; tap "$3" "$4" 2; shot "$5e"
  echo "HASIL: place $2 -> cek $5e"
}
close_donation() { shot tmp; tap_text tmp "Jangan tampilkan lagi"; shot tmp; tap_text tmp "Tutup"; }
# tap_device <tag> <label> : ketuk IKON perangkat (35px di atas labelnya).
tap_device() {
  python3 - "$1" "$2" <<'PYEOF'
import re,subprocess,sys
tag,label=sys.argv[1],sys.argv[2]
xml=open(f'shots/{tag}.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',xml):
    if m.group(1).strip()==label:
        x=(int(m.group(2))+int(m.group(4)))//2; y=int(m.group(3))-35
        print(f"tap_device {label} ikon di {x},{y}")
        subprocess.run(['adb','shell','input','tap',str(x),str(y)])
        sys.exit(0)
print(f"tap_device {label} TIDAK KETEMU di {tag}")
PYEOF
  sleep 2
}
hide_keyboard() { key 111 1; }
scroll_dialog() { adb shell input swipe 270 680 270 320 400; sleep 2; }
check_text() { if grep -qi "$2" "shots/$1.xml" 2>/dev/null; then echo "HASIL OK: $3"; else echo "HASIL GAGAL: $3"; fi; }
# ---------- helper tambahan 2.7.3 ----------
# open_physical <tag> <label> <shot> <cek...>: ketuk ikon -> inspector -> tab Physical,
# screenshot + cek teks (scroll dialog sekali, gabungan dump ikut dicek).
open_physical() {
  local TAG="$1" LABEL="$2" SHOT="$3"; shift 3
  shot "$TAG-pre"; tap_device "$TAG-pre" "$LABEL"; shot "$TAG-inspector"
  tap_text "$TAG-inspector" "Physical"; shot "$SHOT"
  cp "shots/$SHOT.xml" "shots/$SHOT-all.xml" 2>/dev/null
  scroll_dialog; shot "$SHOT-scroll"; cat "shots/$SHOT-scroll.xml" >> "shots/$SHOT-all.xml" 2>/dev/null
  local N; for N in "$@"; do check_text "$SHOT-all" "$N" "$SHOT memuat '$N'"; done
}
close_inspector() { shot tmp; tap_text tmp "Tutup" || key 4 2; sleep 1; shot tmp; tap_text tmp "Tutup"; }

# ---------- launch (persis test-272.sh) ----------
adb shell wm size; adb shell wm density
adb shell monkey -p com.netly.app -c android.intent.category.LAUNCHER 1
sleep 12; shot 01-launch
tap_text 01-launch "Mulai"; shot 02-mulai; tap_text 02-mulai "Lewati"; shot 03-lewati
tap_text 03-lewati "Mulai dari kosong"; shot 04-kosong; tap_text 04-kosong "Buat"
sleep 3; shot 05-editor; close_nextstep; shot 06-editor

# ---------- RB750Gr3 + PC-PT + kabel Otomatis (persis test-272.sh) ----------
place_model "RB750" "RB750Gr3 (hEX)" 150 320 07-hex
place_model "PC-PT" "PC-PT" 400 320 08-pc
shot 09-kabel0; tap_text 09-kabel0 "Otomatis"; shot 09-kabel1; tap_device 09-kabel1 "PC0"; shot 09-kabel2; tap_device 09-kabel2 "MikroTik0"; shot 09-kabel3
close_nextstep; shot 09-kabel4; check_text 09-kabel4 "ether" "kabel Otomatis terbentuk (port ether tampil)"

# ---------- a. Panel depan RB750Gr3 ----------
open_physical hex "MikroTik0" 10-panel-hex "Panel depan" "microSD" "ether1"
close_inspector; shot 10b-canvas

# ---------- b. Panel depan RB941-2nD (hAP lite) ----------
place_model "RB941" "RB941-2nD (hAP lite)" 150 520 11a-haplite
open_physical haplite "MikroTik1" 11-panel-haplite "Panel depan" "power"
close_inspector; shot 11b-canvas

# ---------- c. Panel depan RB4011iGS+RM ----------
place_model "RB4011" "RB4011iGS+RM" 400 520 12a-rb4011
open_physical rb4011 "MikroTik2" 12-panel-rb4011 "Panel depan" "SFP+"
close_inspector; shot 12b-canvas

# ---------- d. Cable Ties + dialog aksesori + dialog kabel ----------
# Chip sebaris dgn Penggaris: buka dock ("ketuk buka"), ketuk chip Aksesori Kabel.
shot 13-dock0; tap_text 13-dock0 "ketuk buka"; shot 13-dock1; tap_text 13-dock1 "Aksesori Kabel"
shot 13-dock2; tap_text 13-dock2 "Cable Ties"; shot 13-dock3
# Ketuk titik tengah rute kabel PC(400,320)-RB750(150,320), keluar lewat pill Selesai.
tap 275 320 2; shot 13a-ties-terpasang
tap_text 13a-ties-terpasang "Selesai"; shot 13a2-setelah-selesai
# Ketuk aksesori di tengah rute -> dialog info aksesori.
tap 275 320 2; shot 13-dialog-aksesori; check_text 13-dialog-aksesori "Cable Ties" "dialog aksesori memuat 'Cable Ties'"
close_inspector
# Ketuk kabel (geser dari ikon aksesori) -> dialog kabel, cek Kerapian.
tap 235 320 2; shot 14-dialog-kabel-kerapian
if ! grep -qi "Kerapian" shots/14-dialog-kabel-kerapian.xml 2>/dev/null; then
  key 4 2; tap 315 320 2; shot 14-dialog-kabel-kerapian
fi
check_text 14-dialog-kabel-kerapian "Kerapian" "dialog kabel memuat 'Kerapian'"
close_inspector

shot 15-akhir; echo "=== selesai test 2.7.3 ==="; ls -la shots/
