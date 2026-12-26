# Tes Netly 2.6.5: ganti nama cluster + banner tidak tertutup bar cluster + verifikasi Gabung/Disconnect Multiuser manual TANPA .npt.
# Satu emulator membuktikan loop penuh: Listen (password) -> Connect
# 127.0.0.1 ke diri sendiri (password kosong ditolak, benar lolos)
# -> chat -> Kirim Topologi -> Gabung ke Canvas -> Disconnect/Stop.
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > "shots/$1.xml" 2>/dev/null; echo "DUMP $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
key() { adb shell input keyevent "$1"; sleep "${2:-1}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep 2; }

# Ketuk teks/content-desc pertama yang cocok (persis didahulukan).
tap_text() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1), m.group(2), m))
nodes.sort(key=lambda n: 0 if label.lower() in (n[0].strip().lower(), n[1].strip().lower()) else 1)
for text, desc, m in nodes:
    if label.lower() in text.lower() or label.lower() in desc.lower():
        print((int(m.group(3)) + int(m.group(5))) // 2, (int(m.group(4)) + int(m.group(6))) // 2)
        break
PY
)
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; sleep "$wait_s"; return 0; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; sleep "$wait_s"; return 1; fi
}

# Tutup pill langkah "Berikutnya/Terkabel" lewat tombol x di ujungnya.
close_nextstep() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).startswith(('Terkabel', 'Berikutnya')):
        print(int(m.group(4)) - 24, (int(m.group(3)) + int(m.group(5))) // 2)
        break
PY
)
  if [ -n "$coords" ]; then echo "TUTUP banner langkah -> $coords"; adb shell input tap $coords; else echo "banner langkah tidak ketemu"; fi
  sleep 2
}

# Ketuk "+ Tambah" sebaris model di hasil Cari katalog.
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

# Taruh model manual: Cari -> + Tambah -> ketuk kanvas di (x,y).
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

check_bounds() {
  python3 - "$1" "$2" "$3" <<'PYEOF'
import re, sys
label, path, maxx = sys.argv[1], sys.argv[2], int(sys.argv[3])
xml = open(path, encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == label:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print(f"HASIL bounds '{label}' x{x1}..{x2}/{maxx} y{y1}..{y2} lebar{x2-x1}px",
              "OK" if x2 <= maxx else "GAGAL keluar layar")
        break
else:
    print(f"HASIL bounds '{label}' TIDAK KETEMU di dump CEK MANUAL screenshot")
PYEOF
}

# Baca label persen zoom mentah dari dump; nilai apa adanya.
zoom_value() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
vals = [int(v) for v in re.findall(r'text="(\d+)%"', xml)]
print(vals[0] if vals else -1)
PYEOF
}

# $1=xml $2=tahap $3=min $4=maks -> HASIL OK/GAGAL/CEK MANUAL jujur.
check_zoom_range() {
  python3 - "$1" "$2" "$3" "$4" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
tahap, lo, hi = sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
vals = [int(v) for v in re.findall(r'text="(\d+)%"', xml)]
print(f"CEK zoom {tahap}: label persen mentah={vals} target {lo}-{hi}%")
if not vals:
    print(f"HASIL zoom {tahap} CEK MANUAL label persen tidak ketemu, nilai dari screenshot")
elif lo <= vals[0] <= hi:
    print(f"HASIL zoom {tahap} OK {vals[0]}%")
else:
    print(f"HASIL zoom {tahap} GAGAL {vals[0]}% di luar {lo}-{hi}% CEK MANUAL screenshot")
PYEOF
}

# Perkecil (tombol zoom-, x0,85/ketuk, lantai app 45%) sampai <=45%.
zoom_out_to_floor() {
  local i z
  for i in 1 2 3 4 5 6 7 8; do
    dump "zoom-step-$i"
    z=$(zoom_value "shots/zoom-step-$i.xml")
    echo "zoom sebelum Perkecil ke-$i: ${z}%"
    if [ "$z" -ge 0 ] && [ "$z" -le 45 ]; then break; fi
    tap_text "Perkecil" 2
  done
  shot 05-zoom-mungil; dump 05-zoom-mungil
  check_zoom_range shots/05-zoom-mungil.xml "sebelum restore (mungil)" 0 45
}


# Ketuk kolom input CLI (EditText pertama di dump) supaya keyboard naik.
tap_cli_input() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'class="android\.widget\.EditText"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    print((int(m.group(1)) + int(m.group(3))) // 2, (int(m.group(2)) + int(m.group(4))) // 2)
    break
PY
)
  if [ -n "$coords" ]; then echo "TAP_CLI_INPUT -> $coords"; adb shell input tap $coords; else echo "TAP_CLI_INPUT GAGAL EditText tidak ketemu"; fi
  sleep 2
}

# Grid zoom: nilai PUSAT tombol (bounds dump = ikon, bukan tombol
# 44dp) + ukuran ikon 24dp=36px sesudah 2.4.92 (dulu 18dp=27px).
check_zoom_grid() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
found = {}
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    label = m.group(2).strip() or m.group(1).strip()
    if label in ('Perkecil', 'Perbesar', 'Pas ke Layar') or re.fullmatch(r'\d+%', label):
        found[label] = tuple(map(int, m.groups()[2:]))
print("CEK grid zoom bounds ikon mentah:", found)
def c(b): return ((b[0]+b[2])//2, (b[1]+b[3])//2)
minus, plus, fit = found.get('Perkecil'), found.get('Perbesar'), found.get('Pas ke Layar')
pct = next((v for k, v in found.items() if k.endswith('%')), None)
if minus and plus and pct and fit:
    cm, cp, cpc, cf = c(minus), c(plus), c(pct), c(fit)
    susunan = abs(cm[1]-cp[1]) <= 4 and cp[0]-cm[0] >= 55 and cpc[1]-cm[1] >= 55 and abs(cpc[1]-cf[1]) <= 6
    ikon = minus[2]-minus[0]
    print("HASIL grid zoom 2x2 pusat", cm, cp, cpc, cf, "OK" if susunan else "GAGAL susunan CEK MANUAL")
    print(f"HASIL ikon zoom {ikon}px", "OK 24dp" if ikon >= 33 else "GAGAL masih kecil CEK MANUAL screenshot")
else:
    print("HASIL grid zoom 2x2 CEK MANUAL tombol tidak lengkap di dump")
PYEOF
}

# Tutup dialog donasi bila tampil (memblokir inspector run#199).
close_donation() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q 'Dukung Pengembang' /tmp/ui.xml; then
    echo "dialog donasi TAMPIL, tutup via Nanti saja"
    tap_text "Nanti saja" 3
  else
    echo "dialog donasi tidak tampil"
  fi
}


# Ketik perintah CLI lalu Enter keyboard (keyevent 66).
cli_enter() {
  tap_cli_input
  type_text "$1"
  key 66 3
}
# Ketik perintah CLI lalu tombol Kirim.
cli_kirim() {
  tap_cli_input
  type_text "$1"
  tap_text "Kirim" 3
}


# Ketuk ikon perangkat (35px di atas label nama).
tap_device() {
  local name="$1" wait_s="${2:-3}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$name" <<'PYEOF'
import re, sys
name = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x = (int(m.group(2)) + int(m.group(4))) // 2
        y = int(m.group(3)) - 35
        print(x, max(y, 160)); break
PYEOF
)
  if [ -n "$coords" ]; then echo "TAP_DEVICE '$name' -> $coords"; adb shell input tap $coords; else echo "TAP_DEVICE GAGAL '$name' tidak ketemu"; fi
  sleep "$wait_s"
}


# Ekstrak semua MAC dari dump XML, cetak unik terurut.
macs_in() {
  python3 - "$1" <<'PYEOF'
import re, sys
xml=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
print(' '.join(sorted(set(re.findall(r'(?:[0-9A-F]{2}:){5}[0-9A-F]{2}', xml)))))
PYEOF
}





# Ketuk ISI field berlabel (bukan labelnya): tap_text pada label
# "Password Peer (bila ada)" yang membungkus 2 baris mendarat di
# label, fokus tetap di field IP sebelumnya sehingga password
# terketik menempel di IP (temuan run#239: 127.0.0.1rahasia).
# tap_field mengetuk titik di dalam field dekat dasar label
# (run#240: y2+36 mendarat 12px di bawah field, fokus tak pindah).
tap_field() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PYEOF'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if label.lower() in m.group(1).lower():
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        print((x1 + x2) // 2, y2 - 10)
        break
PYEOF
)
  if [ -n "$coords" ]; then echo "TAP_FIELD '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_FIELD GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}

# Gulir isi dialog Multiuser (kontennya panjang, portrait 540x960).

# Tutup keyboard HANYA bila sedang tampil (back saat keyboard tutup
# menutup dialog -> temuan run#231: sesudah itu skrip nyasar ke home).
hide_keyboard() {
  if adb shell dumpsys input_method 2>/dev/null | grep -q "mInputShown=true"; then
    echo "keyboard tampil, tutup via back"; key 4 2
  else
    echo "keyboard tidak tampil, back dilewati"
  fi
}
# Pastikan dialog Multiuser terbuka; buka lagi lewat menu bila tertutup
# (sesi Listen/Connect dipegang controller, tidak ikut putus).
ensure_dialog() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q "Multiuser (Peer)" /tmp/ui.xml && grep -q "Tutup" /tmp/ui.xml; then
    echo "dialog Multiuser masih terbuka"
  else
    echo "dialog tertutup, buka lagi lewat menu"
    tap 497 82 2
    adb shell input swipe 360 300 360 750 400; sleep 2
    adb shell input swipe 360 300 360 750 400; sleep 2
    tap_text "Multiuser (Peer)" 3
  fi
}

scroll_dialog() { adb shell input swipe 270 680 270 320 400; sleep 2; }
scroll_dialog_up() { adb shell input swipe 270 320 270 680 400; sleep 2; }

# Cek teks ada di dump terakhir: HASIL OK/GAGAL jujur.
check_text() {
  local xml="$1" needle="$2" label="$3"
  if grep -qF "$needle" "shots/$xml.xml"; then echo "HASIL $label OK"; else echo "HASIL $label GAGAL teks '$needle' tidak ketemu CEK MANUAL screenshot $xml"; fi
}


echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
tap_text "Jangan tampilkan lagi" 2
tap_text "Masuk Workspace" 3
shot 02-workspace; dump 02-workspace
if grep -q 'Lanjut' shots/02-workspace.xml; then tap_text "Lewati" 3; fi
close_donation
place_model "PC-PT" "PC-PT" 140 280 "03"
close_donation; close_nextstep
place_model "PC-PT" "PC-PT" 300 280 "04"
close_donation; close_nextstep
place_model "2960-24TT" "2960-24TT" 220 640 "05"
close_donation; close_nextstep
shot 06-topologi; dump 06-topologi

echo "== kabel Otomatis PC0-PC1 (internal) dan PC0-Switch0 (eksternal) =="
tap_text "ketuk buka" 3
tap_text "Kabel" 3
tap_text "Otomatis" 3
tap_device "PC0" 3
tap_device "PC1" 3
close_donation; close_nextstep
tap_text "ketuk buka" 3
tap_text "Kabel" 3
tap_text "Otomatis" 3
tap_device "PC0" 3
tap 270 625 3
close_donation; close_nextstep
# back dikeluarkan: keluar app
shot 07-terkabel; dump 07-terkabel
check_text 07-terkabel "2 kabel" "dua kabel terbentuk"

adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
if grep -q "ketuk tujuan" /tmp/ui.xml; then echo "mode kabel masih aktif, batalkan via X"; tap 293 215 2; fi
echo "== multi-select PC0+PC1 lalu Buat Cluster =="
tap 497 82 2
shot 08-menu; dump 08-menu
adb shell input swipe 360 750 360 300 400; sleep 2
adb shell input swipe 360 750 360 300 400; sleep 2
shot 08b-menu-gulir; dump 08b-menu-gulir
check_text 08b-menu-gulir "Mode Multi-Select" "item Mode Multi-Select tampil sesudah menu digulir"
tap_text "Mode Multi-Select" 3
tap_text "Semua" 3
shot 09-terpilih; dump 09-terpilih
check_text 09-terpilih "Buat Cluster" "tombol Buat Cluster tampil di bar seleksi"
tap_text "Buat Cluster" 3
close_donation
shot 10-cluster-tertutup; dump 10-cluster-tertutup
check_text 10-cluster-tertutup "Cluster1" "ikon Cluster1 tampil"
check_text 10-cluster-tertutup "2 perangkat" "label 2 perangkat tampil"
if grep -q 'text="PC0"' shots/10-cluster-tertutup.xml; then echo "HASIL anggota PC0 tersembunyi saat cluster tertutup GAGAL label masih tampil CEK MANUAL screenshot 10"; else echo "HASIL anggota PC0 tersembunyi saat cluster tertutup OK"; fi
check_text 10-cluster-tertutup "Switch0" "Switch0 di luar cluster tetap tampil"
check_text 10-cluster-tertutup "dibuat dari" "banner hasil Buat Cluster tampil (tidak tertutup bar, cek screenshot)"
check_text 10-cluster-tertutup "Ganti Nama" "chip Ganti Nama tampil di bar cluster"
echo "== Ganti Nama cluster Cluster1 -> Cluster1-Lab =="
tap_text "Ganti Nama" 3
shot 10b-dialog-ganti-nama; dump 10b-dialog-ganti-nama
tap_field "Nama cluster" 2
key 123 1
type_text "-Lab"
hide_keyboard
tap_text "Simpan Nama" 3
shot 10c-sudah-ganti-nama; dump 10c-sudah-ganti-nama
check_text 10c-sudah-ganti-nama "Cluster1-Lab" "nama cluster baru tampil"

echo "== Buka Isi Cluster lalu Tutup Cluster =="
tap_text "Buka Isi Cluster" 3
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
if grep -q "Cluster1" /tmp/ui.xml; then echo "cluster masih tertutup, ketuk ikon cluster lalu Buka Isi"; tap 220 280 2; tap_text "Buka Isi Cluster" 3; fi
shot 11-cluster-terbuka; dump 11-cluster-terbuka
check_text 11-cluster-terbuka "PC0" "PC0 tampil lagi sesudah Buka Isi"
check_text 11-cluster-terbuka "PC1" "PC1 tampil lagi sesudah Buka Isi"
tap_text "Tutup Cluster" 3
shot 12-cluster-tertutup-lagi; dump 12-cluster-tertutup-lagi
check_text 12-cluster-tertutup-lagi "Cluster1" "Cluster1 tertutup lagi"

echo "== seret cluster lalu buka isi (anggota ikut geser) =="
adb shell input swipe 220 245 300 245 600; sleep 3
shot 13-cluster-digeser; dump 13-cluster-digeser
tap_text "Buka Isi Cluster" 3
shot 14-anggota-ikut-geser; dump 14-anggota-ikut-geser
check_text 14-anggota-ikut-geser "PC0" "anggota tampil sesudah cluster digeser"
tap_text "Tutup Cluster" 3
shot 15-tertutup-lagi; dump 15-tertutup-lagi

echo "== Bubarkan Cluster =="
tap_text "Bubarkan Cluster" 3
close_donation; close_nextstep
shot 16-cluster-bubar; dump 16-cluster-bubar
check_text 16-cluster-bubar "PC0" "PC0 kembali tampil sesudah bubarkan"
check_text 16-cluster-bubar "PC1" "PC1 kembali tampil sesudah bubarkan"
if grep -q 'text="Cluster1"' shots/16-cluster-bubar.xml; then echo "HASIL cluster hilang sesudah bubarkan GAGAL CEK MANUAL screenshot 16"; else echo "HASIL cluster hilang sesudah bubarkan OK"; fi

echo "== Multiuser: verdict penolakan password terlihat di atas Connect =="
tap 497 82 2
adb shell input swipe 360 300 360 750 400; sleep 2
adb shell input swipe 360 300 360 750 400; sleep 2
tap_text "Multiuser (Peer)" 3
shot 17-dialog-multiuser; dump 17-dialog-multiuser
tap_text "Password Listen" 2
type_text "rahasia"
hide_keyboard
ensure_dialog
tap_text "Mulai Listen" 3
shot 18-listening; dump 18-listening
check_text 18-listening "Listening di" "status listening tampil"
scroll_dialog
shot 19-connect-form; dump 19-connect-form
tap_text "Alamat IP Peer" 2
type_text "127.0.0.1"
type_text "xyz"
shot 19b-ip-filter; dump 19b-ip-filter
if grep -q "127.0.0.1xyz" shots/19b-ip-filter.xml; then echo "HASIL filter IP GAGAL huruf masuk field IP"; else echo "HASIL filter IP OK huruf tidak menempel di IP"; fi
hide_keyboard
ensure_dialog
scroll_dialog
tap_text "Connect" 4
shot 20-password-ditolak; dump 20-password-ditolak
check_text 20-password-ditolak "password salah" "penolakan password terlihat tanpa gulir ke atas"
echo "== Connect password benar =="
scroll_dialog_up
shot 20a-sebelum-password; dump 20a-sebelum-password
tap_field "Password Peer" 2
type_text "rahasia"
hide_keyboard
ensure_dialog
shot 20b-password-terisi; dump 20b-password-terisi
tap_text "Connect" 5
shot 21-terhubung; dump 21-terhubung
check_text 21-terhubung "Terhubung ke" "self-connect terhubung, verdict terlihat"
echo "== chat + kirim topologi ke diri sendiri lalu Gabung =="
scroll_dialog; scroll_dialog
shot 21b-pesan; dump 21b-pesan
tap_field "Pesan ke peer" 2
type_text "halo peer"
hide_keyboard
ensure_dialog
scroll_dialog; scroll_dialog
tap_text "Kirim Pesan" 4
shot 21c-chat-terkirim; dump 21c-chat-terkirim
check_text 21c-chat-terkirim "Saya: halo peer" "chat tampil di daftar pesan"
shot 21d-sebelum-topologi; dump 21d-sebelum-topologi
tap_text "Kirim Topologi ke Peer" 5 || { scroll_dialog_up; tap_text "Kirim Topologi ke Peer" 5; }
shot 21e-topologi-diterima; dump 21e-topologi-diterima
check_text 21e-topologi-diterima "Gabung ke Canvas" "topologi diterima, pilihan Gabung tampil"
tap_text "Gabung ke Canvas" 4 || { scroll_dialog_up; tap_text "Gabung ke Canvas" 4; } || { scroll_dialog; scroll_dialog; tap_text "Gabung ke Canvas" 4; }
scroll_dialog_up; scroll_dialog_up
shot 21f-sudah-gabung; dump 21f-sudah-gabung
check_text 21f-sudah-gabung "digabung" "verdict gabung topologi tampil"
echo "== Disconnect + Stop Listen =="
shot 21g-sebelum-disconnect; dump 21g-sebelum-disconnect
tap_text "Disconnect" 4 || { scroll_dialog; tap_text "Disconnect" 4; } || { scroll_dialog_up; scroll_dialog_up; tap_text "Disconnect" 4; }
shot 21h-disconnect; dump 21h-disconnect
check_text 21h-disconnect "Disconnect selesai" "verdict disconnect tampil"
scroll_dialog_up; scroll_dialog_up
tap_text "Stop Listen" 4
shot 21i-stop-listen; dump 21i-stop-listen
check_text 21i-stop-listen "Listen dihentikan" "verdict stop listen tampil"
tap_text "Tutup" 2
shot 22-akhir; dump 22-akhir
adb logcat -d 2>/dev/null | grep -iE "FATAL EXCEPTION|AndroidRuntime.*netsim" | head -5 || true
echo "SELESAI"
