#!/usr/bin/env python3
"""Resolve USB tools and a serial port, then program/monitor the FPGA board."""
import argparse
import glob
import os
from pathlib import Path
import platform
import shlex
import shutil
import subprocess
import sys


class BoardError(Exception):
    pass


def unique_ports(paths):
    # Linux by-id paths and ttyUSB names may refer to the same adapter.
    ports = {}
    for path in sorted(paths):
        ports.setdefault(os.path.realpath(path), path)
    return list(ports.values())


def serial_candidates():
    if platform.system() == "Darwin":
        preferred = glob.glob("/dev/cu.wchusbserial*")
        other = glob.glob("/dev/cu.usbserial*") + glob.glob("/dev/cu.usbmodem*")
    else:
        named = glob.glob("/dev/serial/by-id/*")
        preferred = [p for p in named if any(s in p.lower() for s in ("1a86", "ch340", "ch341", "wch"))]
        other = named + glob.glob("/dev/ttyUSB*") + glob.glob("/dev/ttyACM*")
    return unique_ports(preferred or other)


def serial_port(requested):
    if requested and requested != "auto":
        path = str(Path(requested).expanduser())
        if not os.path.exists(path):
            raise BoardError("Serial port does not exist: " + path)
        return path
    ports = serial_candidates()
    if len(ports) == 1:
        return ports[0]
    if not ports:
        raise BoardError("No USB serial port found. Connect the CH340 to this computer; release it from any VM. "
                         "Use PICO_DEVICE=/dev/cu.YOUR_PORT if needed.")
    raise BoardError("Several USB serial ports found: " + ", ".join(ports) +
                     ". Select the CH340 with PICO_DEVICE=/dev/cu.YOUR_PORT.")


def command(text):
    argv = shlex.split(text)
    if not argv:
        raise BoardError("Empty tool command")
    exe = shutil.which(argv[0])
    if not exe:
        raise BoardError("Missing tool: " + argv[0] + ". Install the dependencies listed in README.md.")
    return [exe, *argv[1:]]


def with_sudo(argv, sudo):
    if not sudo.strip() or (hasattr(os, "geteuid") and os.geteuid() == 0) or Path(argv[0]).name == "sudo":
        return argv
    # Resolve Homebrew tools before sudo, whose PATH may omit /opt/homebrew/bin.
    return command(sudo) + argv


def programmer(args):
    image = Path(args.bitstream)
    if not image.is_file():
        raise BoardError("Bitstream missing: " + str(image) + ". Run make flash APP=... to create it.")
    argv = with_sudo(command(args.iceprog), args.sudo) + [str(image)]
    print("Programming:", shlex.join(argv), flush=True)
    subprocess.run(argv, check=True)


def monitor(args, port):
    argv = with_sudo(command(args.picocom), args.sudo) + ["-b", str(args.baud), "--flow", "n", port]
    print("UART:", port, "at", args.baud, "baud. Exit: Ctrl+A, release, Ctrl+X.", flush=True)
    os.execvp(argv[0], argv)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("action", choices=("check", "run", "flash", "terminal", "port"))
    p.add_argument("--port", default="auto")
    p.add_argument("--baud", type=int, default=115200)
    p.add_argument("--bitstream", default="build/vsd_shakti_top.bin")
    p.add_argument("--iceprog", default="iceprog")
    p.add_argument("--picocom", default="picocom")
    p.add_argument("--sudo", default="")
    args = p.parse_args(argv)
    try:
        if args.action == "flash":
            programmer(args)
            return 0
        port = serial_port(args.port)
        if args.action == "port":
            print(port)
            return 0
        command(args.picocom)
        if args.action in ("check", "run"):
            command(args.iceprog)
            if args.sudo.strip():
                command(args.sudo)
        if args.action == "check":
            print("USB serial port:", port, flush=True)
            return 0
        if args.action == "run":
            programmer(args)
            # Re-enumerate after programming if the USB hub reassigned a port.
            port = serial_port(args.port)
        monitor(args, port)
        return 0
    except BoardError as e:
        print("Board setup:", e, file=sys.stderr)
        return 2
    except subprocess.CalledProcessError as e:
        print("Programming failed; UART was not started. Check that the FPGA FTDI programmer is connected.", file=sys.stderr)
        return e.returncode if e.returncode > 0 else 1
    except OSError as e:
        print("Board I/O:", e, file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
