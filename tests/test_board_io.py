"""USB workflow tests with no USB device access or programming."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("board_io", Path(__file__).resolve().parents[1]/"scripts/board_io.py")
b = importlib.util.module_from_spec(spec)
spec.loader.exec_module(b)


class BoardWorkflowTest(unittest.TestCase):
    def test_single_port_is_detected(self):
        with patch.object(b, "serial_candidates", return_value=["/dev/cu.usbserial-130"]):
            self.assertEqual(b.serial_port("auto"), "/dev/cu.usbserial-130")

    def test_ambiguous_ports_are_not_guessed(self):
        with patch.object(b, "serial_candidates", return_value=["/dev/cu.usbserial-a", "/dev/cu.usbserial-b"]):
            with self.assertRaisesRegex(b.BoardError, "Several USB serial ports"):
                b.serial_port("auto")

    def test_no_port_gives_connection_instructions(self):
        with patch.object(b, "serial_candidates", return_value=[]):
            with self.assertRaisesRegex(b.BoardError, "Connect the CH340"):
                b.serial_port("auto")

    def test_explicit_port_is_honored(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)/"serial"; p.touch()
            self.assertEqual(b.serial_port(str(p)), str(p))

    def test_mac_prefers_named_wch_adapter(self):
        def ports(pattern):
            return {"/dev/cu.wchusbserial*": ["/dev/cu.wchusbserial110"],
                    "/dev/cu.usbserial*": ["/dev/cu.usbserial-FTDI"],
                    "/dev/cu.usbmodem*": []}.get(pattern, [])
        with patch.object(b.platform, "system", return_value="Darwin"), patch.object(b.glob, "glob", side_effect=ports):
            self.assertEqual(b.serial_candidates(), ["/dev/cu.wchusbserial110"])

    def test_linux_aliases_are_deduplicated(self):
        with tempfile.TemporaryDirectory() as d:
            real=Path(d)/"ttyUSB0"; real.touch()
            alias=Path(d)/"usb-CH340"; alias.symlink_to(real)
            self.assertEqual(len(b.unique_ports([str(alias), str(real)])), 1)

    def test_homebrew_binary_is_resolved_before_sudo(self):
        with patch.object(b.os, "geteuid", return_value=501), patch.object(b.shutil, "which", return_value="/usr/bin/sudo"):
            self.assertEqual(b.with_sudo(["/opt/homebrew/bin/iceprog"], "sudo"),
                             ["/usr/bin/sudo", "/opt/homebrew/bin/iceprog"])

    def test_run_programs_before_opening_terminal(self):
        events=[]
        with patch.object(b, "serial_port", return_value="/dev/cu.usbserial-130"), \
             patch.object(b, "command", side_effect=lambda s: ["/tools/"+s]), \
             patch.object(b, "programmer", side_effect=lambda args: events.append("flash")), \
             patch.object(b, "monitor", side_effect=lambda args,port: events.append("terminal")):
            self.assertEqual(b.main(["run"]),0)
        self.assertEqual(events,["flash","terminal"])

    def test_programming_failure_never_opens_terminal(self):
        with patch.object(b, "serial_port", return_value="/dev/cu.usbserial-130"), \
             patch.object(b, "command", side_effect=lambda s: ["/tools/"+s]), \
             patch.object(b, "programmer", side_effect=b.subprocess.CalledProcessError(1,["iceprog"])), \
             patch.object(b, "monitor") as monitor:
            self.assertEqual(b.main(["run"]),1)
            monitor.assert_not_called()

    def test_missing_bitstream_does_not_call_programmer(self):
        with patch.object(b.subprocess,"run") as run:
            self.assertEqual(b.main(["flash","--bitstream","/does/not/exist.bin"]),2)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
