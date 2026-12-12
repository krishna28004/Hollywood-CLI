#!/usr/bin/env python3
"""Small PTY end-to-end check for native Linux/macOS builds; uses only Python stdlib."""

import errno
import fcntl
import os
import pty
import re
import select
import signal
import subprocess
import struct
import sys
import termios
import time

ANSI_SEQUENCE = re.compile(rb"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07]*(?:\x07|\x1b\\))")


def visible_text(data):
    return ANSI_SEQUENCE.sub(b"", data)


class Session:
    def __init__(self, executable, columns=80, rows=24, args=()):
        self.pid, self.master = pty.fork()
        if self.pid == 0:
            os.environ.setdefault("TERM", "xterm-256color")
            os.execv(executable, [executable, "--no-config", *args])
        self.output = bytearray()
        self.status = None
        self.set_size(columns, rows)

    def set_size(self, columns, rows):
        fcntl.ioctl(self.master, termios.TIOCSWINSZ, struct.pack("HHHH", rows, columns, 0, 0))

    def read_for(self, duration):
        deadline = time.monotonic() + duration
        while time.monotonic() < deadline:
            wait = max(0, min(0.05, deadline - time.monotonic()))
            ready, _, _ = select.select([self.master], [], [], wait)
            if not ready:
                continue
            try:
                chunk = os.read(self.master, 65536)
            except OSError as exc:
                if exc.errno == errno.EIO:
                    break
                raise
            if not chunk:
                break
            self.output.extend(chunk)
            if len(self.output) > 1_000_000:
                del self.output[:-500_000]

    def wait_for(self, token, timeout=5, offset=0):
        encoded = token.encode()
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if encoded in visible_text(self.output)[offset:]:
                return
            if self.exit_code() is not None:
                raise AssertionError(f"process exited before {token!r}: {self.exit_code()}")
            self.read_for(0.05)
        raise AssertionError(f"timed out waiting for visible text {token!r}")

    def send(self, data):
        os.write(self.master, data)

    def exit_code(self):
        if self.status is not None:
            return self.status
        waited, status = os.waitpid(self.pid, os.WNOHANG)
        if waited:
            self.status = os.waitstatus_to_exitcode(status)
        return self.status

    def wait_exit(self, timeout=5):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            self.read_for(0.05)
            code = self.exit_code()
            if code is not None:
                return code
        raise AssertionError("process did not exit before timeout")

    def close(self):
        code = self.exit_code()
        if code is None:
            try:
                os.kill(self.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            os.waitpid(self.pid, 0)
        os.close(self.master)


def main():
    if len(sys.argv) != 2:
        print("Usage: posix-pty.py /absolute/path/to/hollywood", file=sys.stderr)
        return 2
    executable = os.path.abspath(sys.argv[1])
    if not os.path.isfile(executable):
        raise FileNotFoundError(executable)

    redirected = subprocess.run([executable, "--no-config"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5)
    if redirected.returncode != 3 or redirected.stdout or b"\x1b" in redirected.stderr:
        raise AssertionError("redirected interactive launch must fail cleanly without emitting VT output")
    snapshot = subprocess.run([executable, "--no-config", "--snapshot", "--seed", "42"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5)
    if snapshot.returncode != 0 or not snapshot.stdout or b"\x1b" in snapshot.stdout:
        raise AssertionError("redirected snapshot must produce plain text and exit cleanly")

    session = Session(executable, columns=120, rows=30)
    try:
        session.wait_for("UBUNTU 24.04")
        terminal_attributes = termios.tcgetattr(session.master)
        if terminal_attributes[3] & (termios.ICANON | termios.ECHO):
            raise AssertionError("interactive adapter did not enable noncanonical, no-echo input")
        session.read_for(0.3)
        if b"HOLLYWOOD SIM" not in visible_text(session.output):
            raise AssertionError("scene header was not captured")

        before_keys = len(session.output)
        session.send(b"qxyz")
        session.read_for(0.8)
        if session.exit_code() is not None:
            raise AssertionError("ordinary activity keys exited the simulation")
        if len(session.output) <= before_keys:
            raise AssertionError("animation stopped after ordinary keys were pressed")

        session.send(b" ")
        session.read_for(0.3)
        if b"PAUSED" in session.output:
            raise AssertionError("plain Space paused the simulation")
        session.send(b"l")
        session.read_for(0.3)
        if b"NETWORK MAP" in session.output:
            raise AssertionError("plain l switched to the dense layout")
        session.send(b"L")
        session.wait_for("NETWORK MAP")
        session.send(b"\x1b[32;2u")
        session.wait_for("PAUSED")
        session.send(b"\x1b[19~")

        session.set_size(12, 5)
        session.wait_for("RESIZE")
        session.set_size(120, 30)
        session.read_for(0.3)
        session.send(b"\x03")
        if session.wait_exit() != 130:
            raise AssertionError("Ctrl+C did not exit with status 130")
        if b"\x1b[?25h" not in session.output:
            raise AssertionError("cursor-show restoration was not emitted")
    finally:
        session.close()

    for exit_key in (b"Q", b"\x1b"):
        exit_session = Session(executable)
        try:
            exit_session.wait_for("UBUNTU 24.04")
            exit_session.send(exit_key)
            if exit_session.wait_exit() != 0:
                raise AssertionError("Q/Escape did not exit cleanly")
            if b"\x1b[?25h" not in exit_session.output:
                raise AssertionError("Q/Escape did not restore cursor visibility")
        finally:
            exit_session.close()

    interrupt = Session(executable)
    try:
        interrupt.wait_for("UBUNTU 24.04")
        interrupt.send(b"\x03")
        if interrupt.wait_exit() != 130:
            raise AssertionError("Ctrl+C did not exit with status 130")
        if b"\x1b[?25h" not in interrupt.output:
            raise AssertionError("Ctrl+C did not restore cursor visibility")
    finally:
        interrupt.close()

    terminate = Session(executable)
    try:
        terminate.wait_for("UBUNTU 24.04")
        os.kill(terminate.pid, signal.SIGTERM)
        if terminate.wait_exit() != 143:
            raise AssertionError("SIGTERM did not exit with status 143")
        if b"\x1b[?25h" not in terminate.output:
            raise AssertionError("SIGTERM did not restore cursor visibility")
    finally:
        terminate.close()

    rain = Session(executable, args=("--cmatrix",))
    try:
        rain.read_for(1)
        first = len(rain.output)
        rain.read_for(0.5)
        if first < 100 or len(rain.output) <= first or b"HOLLYWOOD SIM" in rain.output:
            raise AssertionError("Matrix rain did not animate across a standalone scene")
        rain.send(b"\x1b[27;2;32~")
        rain.wait_for("PAUSED")
        rain.send(b"q")
        rain.read_for(0.3)
        if rain.exit_code() is not None:
            raise AssertionError("plain q exited Matrix rain")
        rain.send(b"Q")
        if rain.wait_exit() != 0 or b"\x1b[?25h" not in rain.output:
            raise AssertionError("Matrix rain did not exit and restore the terminal")
    finally:
        rain.close()

    print("PASS: POSIX PTY scene, activity keys, Q/Escape, resize, Ctrl+C/SIGTERM, cursor restoration")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exception:
        print(f"FAIL: {exception}", file=sys.stderr)
        sys.exit(1)
