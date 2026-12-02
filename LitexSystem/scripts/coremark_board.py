#!/usr/bin/env python3
#---------------------------------------------------------------------------
# coremark_board.py : CoreMark under Linux on the board, from this VM over
#                     J13's UART (step 3.4's measurement, BRINGUP.md 42)
#
#   python3 LitexSystem/scripts/coremark_board.py [log [binary ...]]
#       (default coremark_board.log; coremark_o2_zbsc coremark_sflto_zbsc
#        coremark_mm2_o2)
#
# Run with the LiteX workspace's Python (pyserial), minicom closed, the SD
# card holding build_linux.sh's sdcard_initrd/ (or sdcard_ext4/). The
# binaries are fetched on the board by BusyBox's tftp from this VM's TFTP
# server into /tmp (RAM): build_coremark.sh's in mm3/ (copied there with
# sudo, BRINGUP.md 42), mmRISC-2's coremark in its root. (An HTTP server on
# this VM does not do: its firewall lets TFTP through, not other ports.)
# From litex>: sdcardboot, Linux to the
# shell and its DHCP lease, then each binary run in turn on a quiet system
# (CoreMark picks a count for 10 s or more), its Iterations/Sec and
# "Correct operation validated" read, CoreMark/MHz at 50 MHz; then reboot
# back to litex>. Prints COREMARK BOARD RESULT : PASS when every run
# validates.
#   BOOT=net   boot BusyBox by eth_dhcp + netboot mm3linux.json (the
#              initramfs by TFTP) instead of sdcardboot: the card untouched,
#              whatever it holds (Debian's card since BRINGUP.md 59)
#   LATE=<s>   after the runs, wait until the uptime passes <s> seconds and
#              run them all again (BRINGUP.md 65: early and late in one boot)
# Each run is preceded by the uptime.
#   coremark_o2_zbsc     build_coremark.sh: the build of the simulation's
#                        8.249 (gcc 14, -O2, rv64imafdc_zba_zbb_zbs_zicond)
#   coremark_sflto_zbsc  the same compiler, -O3 ... -flto
#   coremark_mm2_o2      mmRISC-2's coremark (gcc 13.2, rv64gc -O2: the TFTP
#                        server's coremark), the build of mmRISC-2's 2.794
#---------------------------------------------------------------------------
import glob, hashlib, os, re, sys, time, serial

HERE   = os.path.dirname(os.path.abspath(__file__))
BENCH  = os.path.join(os.path.dirname(HERE), "build3", "bench")
LOG    = sys.argv[1] if len(sys.argv) > 1 else "coremark_board.log"
BINS   = sys.argv[2:] or ["coremark_o2_zbsc", "coremark_sflto_zbsc", "coremark_mm2_o2"]
SERVER = "192.168.0.42"
MHZ    = 50
ANSI   = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]")
PROMPT = re.compile(rb"\n[^\n]*[#$] $")

# where each binary is on the TFTP server, and the file it must equal
REMOTE = {"coremark_mm2_o2": ("coremark", "/srv/tftp/coremark")}
def remote(n):
    return REMOTE.get(n, ("mm3/" + n, os.path.join(BENCH, n)))
for n in BINS:
    r, local = remote(n)
    srv = "/srv/tftp/" + r
    if not os.path.exists(srv): sys.exit("not on the TFTP server: " + srv)
    if hashlib.md5(open(srv, "rb").read()).digest() != hashlib.md5(open(local, "rb").read()).digest():
        sys.exit(srv + " is not " + local)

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

BOOT = os.environ.get("BOOT", "sd")
LATE = float(os.environ.get("LATE", "0"))
note("start"); check("BIOS at litex>", to_bios())
if BOOT == "net":
    port.write(b"eth_dhcp\r"); wait_for(b"litex>", 20)
    port.write(b"netboot mm3linux.json\r")
else:
    port.write(b"sdcardboot\r")
p, b = wait_for([PROMPT, b"Kernel panic", b"litex>"], 300)
check("Linux from the card to the shell", p is PROMPT)
summary = []
if p is PROMPT:
    time.sleep(3); port.reset_input_buffer()
    b = sh("ifconfig eth0 | grep 'inet addr' || udhcpc -i eth0 -n -q -s /usr/share/udhcpc/default.script", 60)
    sh("uname -a; cat /proc/loadavg; free")
    for n in BINS:
        note(n)
        b = sh("cd /tmp && rm -f %s && tftp -g -r %s -l %s %s && chmod 755 %s && ls -l %s" % (n, remote(n)[0], n, SERVER, n, n), 300)
        if re.search(rb"\n-rwxr-xr-x[^\n]* " + n.encode(), b) is None:   # ls -l's line, not the echo
            check(n + " fetched", False)
    def uptime():
        m = re.search(rb"\n([0-9]+)\.[0-9]+ [0-9.]+", sh("cat /proc/uptime"))
        return float(m.group(1)) if m else -1.0
    rounds = [""] + (["late"] if LATE > 0 else [])
    for rnd in rounds:
      if rnd:
        while 0 <= uptime() < LATE:
            time.sleep(20)
        note("again after uptime %.0f s" % LATE)
      for n in BINS:
        note(n + (" (" + rnd + ")" if rnd else ""))
        up = uptime()
        t0 = time.time()
        b = sh("./" + n, 600)
        m = re.search(rb"Iterations/Sec\s*:\s*([0-9.]+)", b)
        ok = m is not None and b"Correct operation validated" in b
        cm = float(m.group(1)) if m else 0.0
        summary.append("%-20s  %10.3f iterations/s  %6.3f CoreMark/MHz  %s  (%.0f s, uptime %.0f s)" %
                       (n, cm, cm / MHZ, "validated" if ok else "NOT validated", time.time() - t0, up))
        check(n + ": validated, %.3f CoreMark/MHz" % (cm / MHZ), ok)
    sh("cat /proc/loadavg; cat /proc/interrupts")
    port.write(b"reboot\r")
    p, b = wait_for(b"litex>", 90, react={b"Press Q or ESC": b"Q"})
    check("reboot back to the BIOS", p is not None)
else:
    to_bios()

note("summary")
for s in summary: out((s + "\n").encode())
for n, ok in results: out(("  %s  %s\n" % ("PASS" if ok else "FAIL", n)).encode())
out(("COREMARK BOARD RESULT : %s\n" % ("PASS" if results and all(ok for _, ok in results) else "FAIL")).encode())
