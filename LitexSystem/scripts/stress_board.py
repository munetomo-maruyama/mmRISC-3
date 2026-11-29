#!/usr/bin/env python3
#---------------------------------------------------------------------------
# stress_board.py : the long stress test under Linux on the board, from this
#                   VM over J13's UART (gate S3, LitexSystem/docs/BRINGUP.md 43)
#
#   python3 LitexSystem/scripts/stress_board.py [minutes [log]]
#       (default 120 minutes, stress_board.log)
#
# Run with the LiteX workspace's Python (pyserial), minicom closed, the SD
# card holding build_linux.sh's sdcard_initrd/. From litex>: sdcardboot,
# Linux to the shell and its DHCP lease; then on the board:
#   telnetd -l /bin/sh   a shell over the network (port 23), so that the
#                        board can still be looked into if its console goes
#                        silent (section 39)
#   mount /dev/mmcblk0p2 the card's second partition (ext4) at /mnt/sd, for
#                        the SD worker (the root is the initramfs, in RAM)
#   STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh 192.168.0.42 <minutes>
#                        mmRISC-2's stress test as it is (in the initramfs,
#                        from mmRISC-2's software/rootfs): three workers at
#                        once, each checking its data: net (Image, 15 MB, by
#                        TFTP with 1024-byte blocks, md5), sd (2 MB of random
#                        data written to the card, synced, the page cache
#                        dropped, read back, md5), mem (64 MB of zeros in
#                        /tmp, md5); a console line every 10 minutes; at the
#                        end the counts, the new kernel messages that look
#                        like trouble, and === PASS === or === FAILED ===.
# While it runs, the console's silence is watched: after 15 minutes without
# a character (stress.sh prints every 10), this script logs into the board
# over telnet and logs what it sees (the stress log's tail, the interrupts,
# the kernel's last messages), and keeps waiting. At the end: the log's
# counts, /proc/interrupts, the partition unmounted, reboot back to litex>.
# Prints STRESS BOARD RESULT : PASS / FAIL.
#---------------------------------------------------------------------------
import glob, os, re, socket, sys, time, serial

MINUTES = int(sys.argv[1]) if len(sys.argv) > 1 else 120
LOG     = sys.argv[2] if len(sys.argv) > 2 else "stress_board.log"
SERVER  = "192.168.0.42"
ANSI    = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]")
PROMPT  = re.compile(rb"\n[^\n]*[#$] $")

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
    out(("\n#### %s %s\n" % (time.strftime("%H:%M:%S"), s)).encode())
def wait_for(pats, seconds, react=None, silent=None, on_silent=None):
    if isinstance(pats, (bytes, re.Pattern)): pats = [pats]
    buf = b""; end = time.time() + seconds; last = time.time()
    while time.time() < end:
        d = port.read(256)
        if d:
            out(d); buf += d; last = time.time()
            if react:
                for k, v in list(react.items()):
                    if k in buf:
                        port.write(v); react.pop(k)
            plain = ANSI.sub(b"", buf)
            for p in pats:
                if (p.search(plain) if isinstance(p, re.Pattern) else p in plain):
                    return p, plain
        elif silent and time.time() - last > silent:
            on_silent(); last = time.time()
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

board_ip = None
silences = 0
def telnet_look():
    # the console has been silent: look in over the network
    global silences
    silences += 1
    note("console silent for 15 minutes: looking in by telnet (%d)" % silences)
    try:
        s = socket.create_connection((board_ip, 23), timeout=10)
        s.settimeout(1.0)
        time.sleep(1)
        s.sendall(b"echo TELNET-OK; tail -5 /root/stress.log; uptime; cat /proc/interrupts; dmesg | tail -15\r\n")
        got = b""; t = time.time()
        while time.time() - t < 8:
            try:
                d = s.recv(4096)
                if not d: break
                got += d
            except socket.timeout:
                pass
        s.close()
        got = bytes(c for c in got if c < 0xf0)          # telnet's option bytes out
        out(b"---- telnet ----\n" + got.replace(b"\r", b"") + b"\n---- end of telnet ----\n")
    except OSError as e:
        out(("---- telnet failed: %s ----\n" % e).encode())

note("start, %d minutes" % MINUTES); check("BIOS at litex>", to_bios())
port.write(b"sdcardboot\r")
p, b = wait_for([PROMPT, b"Kernel panic", b"litex>"], 300)
check("Linux from the card to the shell", p is PROMPT)
if p is PROMPT:
    time.sleep(3); port.reset_input_buffer()
    b = sh("ifconfig eth0 | grep 'inet addr' || udhcpc -i eth0 -n -q -s /usr/share/udhcpc/default.script", 60)
    m = re.search(rb"inet addr:([0-9.]+)", b)
    board_ip = m.group(1).decode() if m else "192.168.0.10"
    sh("telnetd -l /bin/sh && echo telnetd started")
    b = sh("mkdir -p /mnt/sd && mount -t ext4 /dev/mmcblk0p2 /mnt/sd && df /mnt/sd && rm -rf /mnt/sd/stress.d", 600)
    check("the card's second partition mounted for the SD worker", re.search(rb"\n/dev/mmcblk0p2\s+\d+", b) is not None)   # df's line, not the echo
    t0 = time.time()
    port.write(("STRESS_SD=/mnt/sd/stress.d sh /root/stress.sh %s %d\r" % (SERVER, MINUTES)).encode())
    # stress.sh may first wait up to 10 minutes for the random generator
    p, b = wait_for([b"=== PASS ===", b"=== FAILED", b"Kernel panic"], MINUTES * 60 + 1800,
                    silent=900, on_silent=telnet_look)
    wait_for(PROMPT, 120)
    note("stress.sh ended after %.1f minutes" % ((time.time() - t0) / 60))
    res = re.findall(rb"^(net|sd |mem) (\d+) (\d+) (\d+)\s*$", b, re.M)
    for w, i, ok, ng in res:
        note("%s: %s rounds, %s OK, %s NG" % (w.decode().strip(), i.decode(), ok.decode(), ng.decode()))
    check("stress.sh: === PASS === with the three workers' counts", p == b"=== PASS ===" and len(res) == 3 and all(ng == b"0" for _, _, _, ng in res))
    check("the console stayed alive (no silence of 15 minutes)", silences == 0)
    sh("grep -c ' OK' /root/stress.log; grep -c ' NG' /root/stress.log; tail -3 /root/stress.log; uptime; cat /proc/interrupts", 60)
    sh("sync; umount /mnt/sd; sync", 300)
    port.write(b"reboot\r")
    p, b = wait_for(b"litex>", 120, react={b"Press Q or ESC": b"Q"})
    check("reboot back to the BIOS", p is not None)
else:
    to_bios()

note("summary")
for n, ok in results: out(("  %s  %s\n" % ("PASS" if ok else "FAIL", n)).encode())
out(("STRESS BOARD RESULT : %s\n" % ("PASS" if results and all(ok for _, ok in results) else "FAIL")).encode())
