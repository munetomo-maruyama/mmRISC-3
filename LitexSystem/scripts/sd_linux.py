#!/usr/bin/env python3
#---------------------------------------------------------------------------
# sd_linux.py : make the SD card in J3 boot Linux, from Linux on the board
#               itself (step 3.1, LitexSystem/docs/BRINGUP.md 39)
#
#   python3 LitexSystem/scripts/sd_linux.py [log]       (default sd_linux.log)
#
# Run with the LiteX workspace's Python (pyserial), minicom closed. The card
# stays in the board, so neither the Mac's FAT write-back (mmRISC-2's
# software/boot/README.md) nor sudo on this VM is involved:
#   1. litex>: eth_dhcp, netboot mm3linux.json (the initramfs: BusyBox and
#      mmRISC-2's rootfs files, build_linux.sh), to the shell
#   2. the card's second partition (ext4, kept as formatted): everything on
#      it removed but lost+found, then the running root copied onto it (the
#      tree mmRISC-2's sd_rootfs.sh writes: its BusyBox initramfs and
#      software/rootfs), with empty /proc /sys /dev /tmp /mnt
#   3. the card's first partition (FAT): what is in its root moved into
#      old/ (nothing deleted), then Image, fw_jump.bin and boot.json fetched
#      from the TFTP server (mm3/Image, mm3/fw_jump.bin, boot.json) and their
#      md5s printed
#   4. sync, unmount, reboot back to litex>
# Prints SD LINUX RESULT : PASS / FAIL (the md5s against build3/linux/).
#---------------------------------------------------------------------------
import glob, hashlib, os, re, sys, time, serial

HERE   = os.path.dirname(os.path.abspath(__file__))
BUILD  = os.path.join(os.path.dirname(HERE), "build3", "linux")
LOG    = sys.argv[1] if len(sys.argv) > 1 else "sd_linux.log"
SERVER = "192.168.0.42"
ANSI   = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]")
PROMPT = re.compile(rb"\n[^\n]*[#$] $")

def find_uart():
    for tty in sorted(glob.glob("/sys/class/tty/ttyUSB*")):
        usb = os.path.realpath(os.path.join(tty, "device", "..", ".."))
        try:
            if open(os.path.join(usb, "product")).read().strip() == "FT232R USB UART":
                return "/dev/" + os.path.basename(tty)
        except OSError:
            pass
    sys.exit("no FT232R (J13) on this VM")

port = serial.Serial(find_uart(), 115200, timeout=0.05)
log = open(LOG, "w")
results = []
def out(b):
    s = b.decode("latin-1"); sys.stdout.write(s); sys.stdout.flush(); log.write(s); log.flush()
def note(s):
    out(("\n#### " + s + "\n").encode())
def wait_for(pats, seconds, react=None):
    if isinstance(pats, (bytes, re.Pattern)): pats = [pats]
    buf = b""; end = time.time() + seconds
    while time.time() < end:
        d = port.read(256)
        if d:
            out(d); buf += d
            if react:
                for k, v in list(react.items()):
                    if k in buf:
                        port.write(v); react.pop(k)
            plain = ANSI.sub(b"", buf)
            for p in pats:
                if (p.search(plain) if isinstance(p, re.Pattern) else p in plain):
                    return p, plain
    return None, ANSI.sub(b"", buf)
def check(name, ok):
    results.append((name, ok)); note(("PASS " if ok else "FAIL ") + name)
def sh(line, seconds=30):
    port.write(line.encode() + b"\r")
    p, b = wait_for(PROMPT, seconds)
    if p is None: note("no prompt after: " + line)
    return b
def to_bios():
    port.reset_input_buffer(); port.write(b"\x15\r")
    p, _ = wait_for([b"litex>"], 2)
    if p: return True
    port.write(b"\x15\rreboot\r")
    p, _ = wait_for(b"litex>", 40, react={b"Press Q or ESC": b"Q"})
    return p is not None
def md5(path):
    return hashlib.md5(open(path, "rb").read()).hexdigest().encode()

note("start"); check("BIOS at litex>", to_bios())
port.write(b"eth_dhcp\r"); wait_for(b"litex>", 20)
port.write(b"netboot mm3linux.json\r")
p, b = wait_for([PROMPT, b"Kernel panic", b"litex>"], 900)
check("Linux from the initramfs to the shell", p is PROMPT and b"Linux version" in b)
if p is PROMPT:
    time.sleep(3); port.reset_input_buffer()
    note("the second partition: BusyBox's root")
    sh("mkdir -p /mnt/p1 /mnt/p2 && mount -t ext4 /dev/mmcblk0p2 /mnt/p2 && df /mnt/p2 && ls -a /mnt/p2", 60)
    b = sh("grep -q ' /mnt/p2 ' /proc/mounts && cd /mnt/p2 && for f in * .[!.]*; do [ \"$f\" = lost+found ] || [ ! -e \"$f\" ] || rm -rf \"$f\"; done; cd /; ls -a /mnt/p2", 3600)
    check("the second partition emptied", b.count(b"\n") < 8 and b"lost+found" in b and b"bin" not in b)
    sh("grep -q ' /mnt/p2 ' /proc/mounts && for d in /*; do case $d in /proc|/sys|/dev|/tmp|/mnt) mkdir -p /mnt/p2$d;; *) cp -a $d /mnt/p2/;; esac; done; sync", 600)
    b = sh("ls -la /mnt/p2; ls -l /mnt/p2/sbin/init /mnt/p2/init; head -12 /mnt/p2/etc/inittab | tail -3; du -s /mnt/p2", 60)
    check("BusyBox's root on the second partition", b"busybox" in b and b"::sysinit" in b)
    sh("umount /mnt/p2", 60)
    note("the first partition: Image, fw_jump.bin, boot.json")
    sh("mount -t vfat /dev/mmcblk0p1 /mnt/p1 && df /mnt/p1 && ls -l /mnt/p1", 60)
    sh("grep -q ' /mnt/p1 ' /proc/mounts && mkdir -p /mnt/p1/old && for f in /mnt/p1/*; do [ \"$f\" = /mnt/p1/old ] || mv \"$f\" /mnt/p1/old/; done; ls -l /mnt/p1 /mnt/p1/old", 120)
    sh("grep -q ' /mnt/p1 ' /proc/mounts && cd /mnt/p1 && tftp -g -r mm3/Image -l Image " + SERVER + " && tftp -g -r mm3/fw_jump.bin -l fw_jump.bin " + SERVER +
       " && tftp -g -r boot.json -l boot.json " + SERVER + "; cd /; sync", 1800)
    b = sh("md5sum /mnt/p1/Image /mnt/p1/fw_jump.bin /mnt/p1/boot.json; ls -l /mnt/p1", 120)
    for n in ("Image", "fw_jump.bin", "boot.json"):
        check(n + " on the first partition, md5 as build3/linux/" + n, md5(os.path.join(BUILD, n)) + b"  /mnt/p1/" + n.encode() in b)
    sh("umount /mnt/p1; sync", 60)
    port.write(b"reboot\r")
    p, b = wait_for(b"litex>", 90, react={b"Press Q or ESC": b"Q"})
    check("reboot back to the BIOS", p is not None)
else:
    to_bios()

note("summary")
for n, ok in results: out(("  %s  %s\n" % ("PASS" if ok else "FAIL", n)).encode())
out(("SD LINUX RESULT : %s\n" % ("PASS" if all(ok for _, ok in results) else "FAIL")).encode())
