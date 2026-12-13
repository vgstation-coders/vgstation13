#!/usr/bin/env python3
"""Sends a BYOND-style world topic to the local OpenDream server and prints the reply.

Exit codes: 0 the server answered (an empty line means a null reply), 1 the connection was refused,
2 the server didn't answer in time, 3 the reply wasn't a valid topic response.
"""
import argparse
import socket
import struct
import sys

TOPIC_HEADER = b"\x00\x83"
TYPE_FLOAT = 0x2A
TYPE_STRING = 0x06


class TopicError(Exception):
    pass


def send_topic(port: int, query: str, timeout: float):
    """Returns the reply: a number, a string, or None when the world's Topic() returned null."""
    # OpenDream reads 5 padding bytes and a leading "?" before the query, then a trailing null.
    payload = b"\x00" * 5 + ("?" + query).encode("ascii") + b"\x00"
    packet = TOPIC_HEADER + struct.pack(">H", len(payload)) + payload
    with socket.create_connection(("127.0.0.1", port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        sock.sendall(packet)
        data = b""
        while True:
            chunk = sock.recv(65536)
            if not chunk:
                break
            data += chunk

    if not data:
        return None
    if len(data) < 5 or data[:2] != TOPIC_HEADER:
        raise TopicError(f"unexpected reply {data[:16]!r}")
    kind, body = data[4], data[5:]
    if kind == TYPE_FLOAT:
        value = struct.unpack("<f", body[:4])[0]
        return int(value) if value.is_integer() else value
    if kind == TYPE_STRING:
        return body.rstrip(b"\x00").decode("ascii", "replace")
    raise TopicError(f"unknown reply type 0x{kind:02x}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=25567)
    parser.add_argument("--timeout", type=float, default=10)
    parser.add_argument("query")
    args = parser.parse_args()
    try:
        reply = send_topic(args.port, args.query, args.timeout)
    except ConnectionRefusedError:
        print("connection refused", file=sys.stderr)
        return 1
    except (socket.timeout, TimeoutError):
        print("timed out", file=sys.stderr)
        return 2
    except (OSError, TopicError) as e:
        print(e, file=sys.stderr)
        return 3
    print("" if reply is None else reply)
    return 0


if __name__ == "__main__":
    sys.exit(main())
