#!/usr/bin/env python3
"""Tiny SMTP server for tests: accepts one message and saves it.

Usage: python3 tools/fake_smtp.py <port> <output-file>
"""
import socket
import sys

port = int(sys.argv[1]) if len(sys.argv) > 1 else 2525
out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/opencode/smtp_message.txt"

srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", port))
srv.listen(1)
conn, _ = srv.accept()
f = conn.makefile("rwb", buffering=0)


def reply(line):
    f.write((line + "\r\n").encode())


reply("220 fake SMTP ready")
data_mode = False
lines = []
authed = False
while True:
    raw = f.readline()
    if not raw:
        break
    text = raw.decode(errors="replace").rstrip("\r\n")
    if data_mode:
        if text == ".":
            data_mode = False
            reply("250 OK queued")
            continue
        lines.append(text)
        continue
    cmd = text.upper()
    if cmd.startswith("EHLO"):
        reply("250-fake")
        reply("250 AUTH LOGIN")
    elif cmd.startswith("AUTH LOGIN"):
        reply("334 VXNlcm5hbWU6")
        f.readline()
        reply("334 UGFzc3dvcmQ6")
        f.readline()
        authed = True
        reply("235 OK")
    elif cmd.startswith("MAIL FROM") or cmd.startswith("RCPT TO"):
        reply("250 OK" if authed else "530 Auth first")
    elif cmd == "DATA":
        reply("354 End with .")
        data_mode = True
    elif cmd == "QUIT":
        reply("221 Bye")
        break
    else:
        reply("250 OK")

with open(out, "w") as o:
    o.write("\n".join(lines))
print("message saved to", out)
