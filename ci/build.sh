#!/usr/bin/env bash
set -eo pipefail

# AOSP envsetup.sh is not nounset-safe (ZSH_VERSION etc.), keep set -u off.
# Runs inside ubuntu:20.04 container; $GITHUB_WORKSPACE mounted at /workspace.
# Device tree is at /workspace/device/coolpad/CPDAY5 (checked out from repo root).

SRC=/workspace/src
DEVICE_SRC=/workspace/device/coolpad/CPDAY5
DEVICE_DST="$SRC/device/coolpad/CPDAY5"

export DEBIAN_FRONTEND=noninteractive
export LC_ALL=C
export ALLOW_MISSING_DEPENDENCIES=true

echo "== disk before =="
df -h /workspace | tail -1

echo "== installing build dependencies =="
# GitHub runners sit in Azure; the default archive.ubuntu.com is often
# throttled to a crawl there, so use the in-cloud mirror.
sed -i 's|//archive.ubuntu.com|//azure.archive.ubuntu.com|g; s|//security.ubuntu.com|//azure.archive.ubuntu.com|g' /etc/apt/sources.list
apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=60 update
PKGS="bc bison build-essential curl flex g++-multilib gcc-multilib git gnupg gperf \
    imagemagick lib32ncurses5-dev lib32readline-dev lib32z1-dev libelf-dev liblz4-tool \
    libncurses5 libncurses5-dev libsdl1.2-dev libssl-dev libxml2 libxml2-utils lzop \
    openjdk-11-jdk-headless pngcrush rsync schedtool squashfs-tools unzip xsltproc zip \
    zlib1g-dev python3 python-is-python3"
for attempt in 1 2 3; do
    apt-get install -y --no-install-recommends --fix-missing \
        -o Acquire::Retries=5 -o Acquire::http::Timeout=60 $PKGS && break
    echo "apt install attempt $attempt failed"
    if [ "$attempt" = 3 ]; then
        exit 1
    fi
    apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=60 update
done

git config --global user.name "cpday5-ci"
git config --global user.email "cpday5-ci@localhost"
git config --global --add safe.directory '*'

echo "== checking device tree =="
ls -l "$DEVICE_SRC" "$DEVICE_SRC/prebuilt"

echo "== installing repo =="
curl -fsSL --retry 3 https://storage.googleapis.com/git-repo-downloads/repo -o /usr/local/bin/repo \
    || curl -fsSL --retry 3 https://mirrors.tuna.tsinghua.edu.cn/git/git-repo -o /usr/local/bin/repo
chmod +x /usr/local/bin/repo

echo "== repo init (minimal-manifest-twrp platform_manifest_twrp_aosp / twrp-11) =="
mkdir -p "$SRC"
cd "$SRC"
repo init -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git \
    -b twrp-11 --depth=1
mkdir -p "$SRC/.repo/local_manifests"
cp /workspace/ci/local_manifest.xml "$SRC/.repo/local_manifests/"

echo "== repo sync =="
for i in 1 2 3; do
    if repo sync -c -j"$(nproc)" --force-sync --no-clone-bundle --no-tags; then
        break
    fi
    echo "repo sync attempt $i failed"
    if [ "$i" = 3 ]; then
        exit 1
    fi
done

echo "== copying device tree =="
mkdir -p "$SRC/device/coolpad"
rm -rf "$DEVICE_DST"
cp -a "$DEVICE_SRC" "$DEVICE_DST"

echo "== patching vendor/twrp/config/BoardConfigTWRP.mk: gate twrpfastboot=1 behind TW_NO_FASTBOOT_BOOT =="
# TWRP 11 appends twrpfastboot=1 unconditionally when BOARD_USES_RECOVERY_AS_BOOT=true,
# which breaks normal boot on this device (CPDAY3 踩坑). Wrap those lines in
# ifneq ($(TW_NO_FASTBOOT_BOOT),true) ... endif, keeping the same indentation.
python3 - <<'PYEOF'
import re, sys
p = "vendor/twrp/config/BoardConfigTWRP.mk"
s = open(p, encoding="utf-8").read()
before = s
out = []
for line in s.splitlines(keepends=True):
    m = re.match(r'^(\s*)(GENERIC_KERNEL_CMDLINE|INTERNAL_KERNEL_CMDLINE)(\s*\+=\s*twrpfastboot=1\s*)$', line)
    if m:
        ind = m.group(1)
        out.append(f"{ind}ifneq ($(TW_NO_FASTBOOT_BOOT),true)\n")
        out.append(line)
        out.append(f"{ind}endif\n")
    else:
        out.append(line)
s = "".join(out)
if s == before:
    sys.exit("ERROR: twrpfastboot block not found in BoardConfigTWRP.mk (upstream changed?)")
open(p, "w", encoding="utf-8").write(s)
print("patched", p)
PYEOF
grep -n -B1 -A1 twrpfastboot vendor/twrp/config/BoardConfigTWRP.mk

echo "== patching portrait_hdpi ui.xml: black band over punch hole, status row sunk, title block lowered =="
# 720x1560 panel has a punch hole at the top centre (screen y ~20..70 px, theme units ~25..86).
# TWRP theme scaling here: x*0.667, y*0.8125. Plan:
#   - status strip: 72 -> 96 (theme units, = 78 px) and opaque black -> hole blends into the band
#   - status text row sunk below the band via status_centeralign_header_y (TW_STATUS_ICONS_ALIGN := center)
#   - title/subtitle/logo block lowered and the blue header grown to open the gap below the status row
python3 - <<'PYEOF'
p = "bootable/recovery/gui/theme/portrait_hdpi/ui.xml"
s = open(p, encoding="utf-8").read()

def sub1(old, new):
    global s
    n = s.count(old)
    if n != 1:
        raise SystemExit(f"ui.xml patch: pattern count {n} != 1 for {old!r}")
    s = s.replace(old, new, 1)

sub1('<variable name="status_height" value="72"/>', '<variable name="status_height" value="96"/>')
sub1('<fill color="#00000030">', '<fill color="#000000">')
sub1('<variable name="status_centeralign_header_y" value="15"/>', '<variable name="status_centeralign_header_y" value="118"/>')

# Second pass (user mock-up, 2026-12-27): the block under the status row (logo, title,
# version) sat too close to it; measured off the mock-up (scaled 1071 -> 720, status row
# unchanged): the block moves down 38 px (47 theme units) and the blue header grows from
# 256 to 310 units (208 -> 251.9 px) to hold it with the same margin under the block.
# After this pass: status ink 83..103, block 147..221, header bottom 252.
# Third pass (2026-12-27, user-approved equal-gap mock-up): inside the 173 px blue header
# the status ink (25 px) and the title block (75 px) leave 73 px for three gaps ->
# 24 + 24 + 25 px. status_centeralign_header_y 92 -> 118 (+21 px ink top = 102),
# row3/row4_header_y 175/231 -> 180/236 and logo y 93 -> 97 (+4 px block top = 151).
sub1('<variable name="row3_header_y" value="90"/>', '<variable name="row3_header_y" value="180"/>')
sub1('<variable name="row4_header_y" value="168"/>', '<variable name="row4_header_y" value="236"/>')
sub1('<variable name="header_height" value="256"/>', '<variable name="header_height" value="310"/>')

# Sink the TWRP logo so it visually centres on the title + version text block, clear of
# the status text row. logo.png is 184x256 with transparent padding: the visible circle
# is (36..148, 108..220), drawn at uniform 0.6667x (retainaspect) -> 74.7 px diameter.
# At y=0 the circle sits on screen rows 72..147 and collides with the status text (83..103).
# y 0 -> 93 shifts it +75.6 px: circle rows 147..221, centre 184 == text block centre
# (title 153..180, version 196..216 -> 184.5), 44 px below the status row.
# Third pass: y 93 -> 98 (+4.1 px) so the block top lands at 151, 24 px under the status ink.
# (97 measured block top 150 -> gap2 23; 98 gives 151 -> 24/24/25 exactly.)
# Two copies in the page template: busy <image> and home <button>.
sub1('<image resource="logo"/>\n\t\t\t\t<placement x="0" y="0"/>',
     '<image resource="logo"/>\n\t\t\t\t<placement x="0" y="98"/>')
sub1('<placement x="0" y="0"/>\n\t\t\t\t<image resource="logo"/>',
     '<placement x="0" y="98"/>\n\t\t\t\t<image resource="logo"/>')

# Pass 5 (2026-12-27): content grid must start below the taller header.
# header_height grew 256 -> 310, but the content grid still started at row1_y = 256:
# tabs_backup / tabs_settings (row1_y) and the mount partitionlist (row1a_y) ran into the
# blue header -- backup/settings subtitle clipped at 208 px, mount list at 234 px, header
# bottom 250. Shift every grid variable (row*_y, row*_input_y, row_tab_y, tab_y) by +54 so
# row1_y = 310 = header_height again; header text vars (row*_header_y) stay untouched.
import re as _re

_shifted = [0]


def _bump(_m):
    _shifted[0] += 1
    return '<variable name="%s" value="%d"/>' % (_m.group(1), int(_m.group(2)) + 54)


s = _re.sub(r'<variable name="((?:row\d+a?_y|row\d+_input_y|row_tab_y|tab_y))" value="(\d+)"/>', _bump, s)
if _shifted[0] != 54:
    raise SystemExit(f"row grid shift: matched {_shifted[0]} variables, expected 54")
print("row grid shifted", _shifted[0], "variables +54")

# mount page: partitionlist was 832 units (676 px) = 9 full rows + a half-cut 10th, leaving
# 389 px of blank above the row21a buttons. 1298 units = 1054 px = 79 px heading + 15 x 65 px
# items exactly -> list 278..1332, buttons top 1343 (gap 11 px), no half-cut row.
sub1('<variable name="partitionlist_mount_height" value="832"/>',
     '<variable name="partitionlist_mount_height" value="1298"/>')

open(p, "w", encoding="utf-8").write(s)
print("patched", p)
PYEOF
grep -n -E 'name="status_height"|name="status_centeralign_header_y"|name="row3_header_y"|name="row4_header_y"|name="header_height"' bootable/recovery/gui/theme/portrait_hdpi/ui.xml
grep -n -A1 'image resource="logo"' bootable/recovery/gui/theme/portrait_hdpi/ui.xml

echo "== patching common portrait.xml: main menu tile rows to equal gaps =="
# The main menu page is main2 in gui/theme/common/portrait.xml; its four button rows use
# the shared variables row2a_y / row8_y / row13a_y / row19_y (other pages use them too,
# so their values in ui.xml stay untouched). Replace the 8 placements only inside the
# main2 <page> block with literals. Scale: px = unit * 0.8125 + 26 (measured on device).
# Target tile tops 347 / 624 / 901 / 1178 px -> units 396 / 736 / 1077 / 1418, giving
# 96 / 95 / 95 / 95 / 96 px gaps between header bottom (251), the 182 px tiles and nav (1456).
# (row1 unit 395 rendered tile top at 346 -> gaps 95/96/...; 396 gives 347 -> 96/95/95/95/96.)
python3 - <<'PYEOF'
p = "bootable/recovery/gui/theme/common/portrait.xml"
s = open(p, encoding="utf-8").read()

page_start = s.index('<page name="main2">')
page_end = s.index('</page>', page_start)
block = s[page_start:page_end]

for old, new in (("%row2a_y%", "396"), ("%row8_y%", "736"),
                 ("%row13a_y%", "1077"), ("%row19_y%", "1418")):
    pat = 'y="%s"' % old
    n = block.count(pat)
    if n != 2:
        raise SystemExit(f"portrait.xml main2 patch: {pat} count {n} != 2")
    block = block.replace(pat, 'y="%s"' % new)

s = s[:page_start] + block + s[page_end:]
open(p, "w", encoding="utf-8").write(s)
print("patched", p)
PYEOF
grep -n -E 'y="(396|736|1077|1418)"' bootable/recovery/gui/theme/common/portrait.xml

echo "== patching common portrait.xml: reboot page slot-switch warning (red, 2 lines) =="
# User request (2026-12-27): under "当前槽位: A" on the reboot page add a red warning.
# Text is too wide for one line at font_m (20 chars x ~34 px = 680 px), so use the allowed
# 2-line form (comma dropped), centred, same font as the slot line: style text_m_fail =
# font_m + %text_fail_color% (#FF0101). Raise the slot line from row17_y (ink 1090..1115)
# to row16a_y (ink 1064..1089) so the three lines sit evenly between the reboot list
# (ends 898 px) and the Slot A/B buttons (top 1213 px):
#   slot ink 1064..1089 | gap 27 | line1 ink 1116..1141 | gap 22 | line2 ink 1163..1188 | gap 25
# y units: row16a_y = 1302 -> 1058 px, row17a_y = 1366 -> 1110 px, literal 1424 -> 1157 px.
# (Only the reboot page's block uses row17_y; backup_run's copy uses row18_y.)
python3 - <<'PYEOF'
p = "bootable/recovery/gui/theme/common/portrait.xml"
s = open(p, encoding="utf-8").read()

slot_old = ('\t\t\t<text style="text_m">\n'
            '\t\t\t\t<condition var1="tw_has_boot_slots" var2="1"/>\n'
            '\t\t\t\t<placement x="%center_x%" y="%row17_y%" placement="5"/>\n'
            '\t\t\t\t<text>{@current_boot_slot=Current Slot: %tw_active_slot%}</text>\n'
            '\t\t\t</text>\n')
if s.count(slot_old) != 1:
    raise SystemExit("reboot slot block count %d != 1" % s.count(slot_old))

slot_new = ('\t\t\t<text style="text_m">\n'
            '\t\t\t\t<condition var1="tw_has_boot_slots" var2="1"/>\n'
            '\t\t\t\t<placement x="%center_x%" y="%row16a_y%" placement="5"/>\n'
            '\t\t\t\t<text>{@current_boot_slot=Current Slot: %tw_active_slot%}</text>\n'
            '\t\t\t</text>\n'
            '\n'
            '\t\t\t<text style="text_m_fail">\n'
            '\t\t\t\t<condition var1="tw_has_boot_slots" var2="1"/>\n'
            '\t\t\t\t<placement x="%center_x%" y="%row17a_y%" placement="5"/>\n'
            '\t\t\t\t<text>这个设备应该不需要这个操作</text>\n'
            '\t\t\t</text>\n'
            '\n'
            '\t\t\t<text style="text_m_fail">\n'
            '\t\t\t\t<condition var1="tw_has_boot_slots" var2="1"/>\n'
            '\t\t\t\t<placement x="%center_x%" y="1424" placement="5"/>\n'
            '\t\t\t\t<text>请注意刷机风险</text>\n'
            '\t\t\t</text>\n')
s = s.replace(slot_old, slot_new, 1)
open(p, "w", encoding="utf-8").write(s)
print("reboot slot warning added")
PYEOF
grep -n -E 'text_m_fail|这个设备应该不需要这个操作|请注意刷机风险|row16a_y|y="1424"' bootable/recovery/gui/theme/common/portrait.xml

echo "== patching TWRP folder: /TWRP -> /Download/TWRP =="
# User request (2026-12-27): TWRP creates /sdcard/TWRP on the shared storage root; move it to
# /sdcard/Download/TWRP. TW_DEFAULT_RECOVERY_FOLDER is "/" TW_RECOVERY_NAME (variables.h), so
# renaming TW_RECOVERY_NAME moves the default folder everywhere it is derived. The two
# hard-coded "/TWRP" literals and the single-level mkdir() calls are patched too, because a
# nested folder needs its parent (Download) to exist first.
python3 - <<'PYEOF'
def sub1(path, old, new):
    s = open(path, encoding="utf-8").read()
    n = s.count(old)
    if n != 1:
        raise SystemExit(f"{path}: pattern count {n} != 1 for {old!r}")
    open(path, "w", encoding="utf-8").write(s.replace(old, new, 1))
    print("patched", path)

sub1("bootable/recovery/variables.h",
     '#define TW_RECOVERY_NAME            "TWRP"',
     '#define TW_RECOVERY_NAME            "Download/TWRP"')

sub1("bootable/recovery/partitionmanager.cpp",
     '\t\tstring TWRP_Folder = SDCard->Mount_Point + "/TWRP";\n'
     '\t\tmkdir(TWRP_Folder.c_str(), 0777);',
     '\t\tstring TWRP_Folder = SDCard->Mount_Point + "/Download/TWRP";\n'
     '\t\tTWFunc::Recursive_Mkdir(TWRP_Folder);')

sub1("bootable/recovery/gui/action.cpp",
     '\t\t\t\tStorage_Path += "/TWRP";\n'
     '\t\t\t\tmkdir(Storage_Path.c_str(), 0777);',
     '\t\t\t\tStorage_Path += "/Download/TWRP";\n'
     '\t\t\t\tTWFunc::Recursive_Mkdir(Storage_Path);')

sub1("bootable/recovery/data.cpp",
     '\tmkdir(mkdir_path, 0777);',
     '\tTWFunc::Recursive_Mkdir(mkdir_path);')
PYEOF
grep -n "TW_RECOVERY_NAME" bootable/recovery/variables.h
grep -n "Download/TWRP" bootable/recovery/partitionmanager.cpp bootable/recovery/gui/action.cpp || true

# NOTE (build.sh guard): the old /sdcard/TWRP folder must be removed on device before first boot of
# the new TWRP, otherwise Check_For_TwrpFolder() sees it as a *custom* folder and keeps using /TWRP.

echo "== building boot.img (recovery-as-boot) =="
source build/envsetup.sh
lunch twrp_CPDAY5-eng
mka bootimage -j"$(nproc)"

OUT="$SRC/out/target/product/CPDAY5"
ls -l "$OUT/boot.img"
cp -f "$OUT/boot.img" /workspace/boot.img
chmod 644 /workspace/boot.img
# Pad to the full 32 MiB partition so a stale AVB footer from the previous
# image cannot be read by the bootloader.
BOOT_PART_SIZE=33554432
BOOT_SIZE=$(stat -c%s /workspace/boot.img)
if [ "$BOOT_SIZE" -lt "$BOOT_PART_SIZE" ]; then
    truncate -s "$BOOT_PART_SIZE" /workspace/boot.img
fi
sha256sum /workspace/boot.img | tee /workspace/boot.img.sha256

echo "== verifying produced boot.img header =="
python3 - <<'PYEOF'
import struct
d = open("/workspace/boot.img", "rb").read()
assert d[:8] == b"ANDROID!", "bad boot magic"
k = struct.unpack_from("<I", d, 8)[0]
page = struct.unpack_from("<I", d, 36)[0]
hv = struct.unpack_from("<I", d, 40)[0]
cmd = d[64:576].split(b"\0")[0].decode("utf-8", "replace")
print("kernel_size", k, "header_version", hv, "page_size", page)
print("cmdline:", cmd)
assert hv == 2, "header version mismatch"
assert "droi.magic=26F0E19A8E08DB6B060003967FC0B0E9" in cmd, "missing droi.magic"
assert "twrpfastboot=1" not in cmd, "twrpfastboot=1 leaked into cmdline (TW_NO_FASTBOOT_BOOT gate failed)"
PYEOF

echo "== done =="
