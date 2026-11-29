#!/usr/bin/env python3
#---------------------------------------------------------------------------
# board_check.py : the SD card and Ethernet on the board, from this VM over
#                  J13's UART (LitexSystem/docs/BRINGUP.md 34 checks 2 and 3,
#                  run in 36)
#
#   python3 LitexSystem/scripts/board_check.py [log [demo json [dramlat json]]]
#       (default board_check.log, mm3.json, dramlat.json)
#
# Run with the LiteX workspace's Python (pyserial), minicom closed. The card in
# J3 holds build_demo.sh's demo.bin and boot.json; the TFTP server (this VM,
# /srv/tftp) holds the jsons and <name>/demo.bin, <name>/dramlat.bin.
#   2a  litex>: sdcard_init, sdcardboot -> Liftoff!, the demo's prompt, help
#   2b  the demo's reboot, nothing pressed: the serial boot's timeout, the
#       BIOS boots from the card by itself (Memtest OK on the way)
#   3   litex>: eth_dhcp (192.168.0.x), ping 192.168.0.42, netboot <demo json>
#   3b  netboot <dramlat json>: dramlat loaded over Ethernet, to DRAMLAT DONE
# It reaches litex> by the demo's reboot and Q at the serial boot, leaves the
# BIOS at litex>, and prints BOARD CHECK RESULT : PASS / FAIL.
# The BIOS's prompt is "litex" ESC[0m ">": prompts are matched with the
# colour codes taken out.
#---------------------------------------------------------------------------
import glob, os, re, sys, time, serial
ANSI = re.compile(rb"\x1b\[[0-9;]*m")  # the BIOS's prompt is litex ESC[0m >

def find_uart():
    for tty in sorted(glob.glob("/sys/class/tty/ttyUSB*")):
        usb = os.path.realpath(os.path.join(tty, "device", "..", ".."))
        try:
            if open(os.path.join(usb, "product")).read().strip() == "FT232R USB UART":
                return "/dev/" + os.path.basename(tty)
        except OSError:
            pass
    sys.exit("no FT232R")

port = serial.Serial(find_uart(), 115200, timeout=0.05)
log = open(sys.argv[1] if len(sys.argv) > 1 else "board_check.log", "w")
DEMO_JSON = sys.argv[2] if len(sys.argv) > 2 else "mm3.json"
LAT_JSON  = sys.argv[3] if len(sys.argv) > 3 else "dramlat.json"
results = []
def out(b):
    s = b.decode("latin-1"); sys.stdout.write(s); sys.stdout.flush(); log.write(s); log.flush()
def note(s):
    out(("\n#### " + s + "\n").encode())
def wait_for(pats, seconds, react=None):
    if isinstance(pats, bytes): pats = [pats]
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
                if p in plain: return p, plain
    return None, buf
def cmd(line, pats, seconds):
    port.write(line.encode() + b"\r")
    return wait_for(pats, seconds)
def check(name, ok):
    results.append((name, ok)); note(("PASS " if ok else "FAIL ") + name)

DEMO = b"litex-demo-app"
def to_bios():
    # from litex> stay; from the demo or anywhere else: reboot and catch the serial boot with Q
    port.reset_input_buffer(); port.write(b"\x15\r")
    p, _ = wait_for([b"litex>", DEMO], 2)
    if p == b"litex>": return True
    port.write(b"\x15\rreboot\r")
    p, _ = wait_for(b"litex>", 30, react={b"Press Q or ESC": b"Q"})
    return p == b"litex>"

note("start"); check("BIOS at litex>", to_bios())

# check 2a: the SD card from litex>
note("check 2a: sdcard_init, sdcardboot")
p, b = cmd("sdcard_init", [b"litex>"], 10)
check("sdcard_init returns", p is not None and b"rror" not in b)
p, b = cmd("sdcardboot", [DEMO, b"litex>"], 30)
check("sdcardboot: Liftoff and the demo's prompt", p == DEMO and b"Liftoff!" in b and b"demo.bin" in b)
p, b = cmd("help", [DEMO], 5); check("demo help", p == DEMO and b"reboot" in b)

# check 2b: CPU reset by the demo's reboot, nothing pressed: the BIOS boots from the card by itself
note("check 2b: reboot, nothing pressed")
port.write(b"reboot\r")
p, b = wait_for(DEMO, 60)
check("boot by itself: serial boot timeout, SDCard, Liftoff, demo", p == DEMO and b"Booting from SDCard" in b and b"Liftoff!" in b)
check("Memtest OK on the way", b"Memtest OK" in b)

# check 3: Ethernet
note("check 3: eth_dhcp, ping, netboot " + DEMO_JSON)
check("back to litex>", to_bios())
p, b = cmd("eth_dhcp", [b"litex>"], 20); check("eth_dhcp gives 192.168.0.x", b"Local IP: 192.168.0." in b)
p, b = cmd("ping 192.168.0.42", [b"litex>"], 15); check("ping the server", b"bytes from 192.168.0.42" in b)
p, b = cmd("netboot " + DEMO_JSON, [DEMO, b"litex>"], 30)
check("netboot " + DEMO_JSON + ": Liftoff and the demo's prompt", p == DEMO and b"Liftoff!" in b and b"/demo.bin" in b)
p, b = cmd("help", [DEMO], 5); check("demo help", p == DEMO and b"reboot" in b)

# check 3b: dramlat by TFTP (a program loaded over Ethernet, run to its end)
note("check 3b: netboot " + LAT_JSON)
check("back to litex>", to_bios())
p, b = cmd("eth_dhcp", [b"litex>"], 20)
p, b = cmd("netboot " + LAT_JSON, [b"DRAMLAT DONE", b"litex>"], 180)
check("netboot " + LAT_JSON + " runs to DRAMLAT DONE", p == b"DRAMLAT DONE")
check("leave the BIOS at litex>", to_bios())

note("summary")
for n, ok in results: out(("  %s  %s\n" % ("PASS" if ok else "FAIL", n)).encode())
out(("BOARD CHECK RESULT : %s\n" % ("PASS" if all(ok for _, ok in results) else "FAIL")).encode())
