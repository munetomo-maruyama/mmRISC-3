#!/usr/bin/env python3
#---------------------------------------------------------------------------
# board_shell.py : commands on Linux on the board, from this VM over J13's
#                  UART (LitexSystem/docs/BRINGUP.md 44)
#
#   python3 LitexSystem/scripts/board_shell.py <log> [--boot] "<command>[@@seconds]" ...
#
# Run with the LiteX workspace's Python (pyserial), minicom closed. With
# --boot (or when the board is not at a shell) it reaches litex> (the
# demo's or Linux's reboot, Q at the serial boot) and boots the SD card's
# Linux (sdcardboot) to its shell; otherwise it uses the shell it finds.
# Then each command in turn, waiting for the shell's prompt again (30 s, or
# the seconds after @@). Everything goes to <log> and to stdout; at the end
# the commands that came back and the ones that did not.
#---------------------------------------------------------------------------
import glob, os, re, sys, time, serial

ANSI   = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]")
PROMPT = re.compile(rb"\n[^\n]*[#$] $")
args = sys.argv[1:]
if not args: sys.exit(__doc__)
LOG, args = args[0], args[1:]
BOOT = "--boot" in args
CMDS = [a for a in args if a != "--boot"]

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
def out(b):
    s = b.decode("latin-1"); sys.stdout.write(s); sys.stdout.flush(); log.write(s); log.flush()
def note(s):
    out(("\n#### %s %s\n" % (time.strftime("%H:%M:%S"), s)).encode())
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

port.reset_input_buffer(); port.write(b"\x15\r")
p, _ = wait_for([PROMPT, b"litex>"], 3)
if BOOT or p is not PROMPT:
    if p is not None and p != b"litex>":
        port.write(b"reboot\r")
    if p != b"litex>":
        p, _ = wait_for(b"litex>", 60, react={b"Press Q or ESC": b"Q"})
    if p is None: note("no litex>"); sys.exit(1)
    port.write(b"sdcardboot\r")
    p, _ = wait_for([PROMPT, b"Kernel panic"], 300)
    if p is not PROMPT: note("Linux did not reach its shell"); sys.exit(1)
    time.sleep(3); port.reset_input_buffer()
done, lost = [], []
for c in CMDS:
    line, _, sec = c.partition("@@")
    note("$ " + line)
    port.write(line.encode() + b"\r")
    p, _ = wait_for(PROMPT, float(sec) if sec else 30)
    (done if p else lost).append(line)
note("came back: %d, no prompt: %d %s" % (len(done), len(lost), lost))
