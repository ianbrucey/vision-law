#!/usr/bin/env python3
"""Regression test: a disconnected client closes the runner's async generator.

Covers the abort leak found in the ADK spike brief review
(TASK-2026-11-14-03, S-02 / concern 5): app.py returned from the
handler on client disconnect without closing the async generator
(aclose() was never called) and never cancelled the runner, so the
Claude SDK subprocess (or an ADK run task) could keep running after
the user stopped the turn.

Stdlib only. Boots the service on an ephemeral loopback port with a
slow stub runner, then:
  1. opens POST /turn, reads one token event, closes the socket, and
  2. asserts the stub generator was closed properly, while its event
     loop was still open.

The stub's cleanup awaits (as a real runner's does: the Claude SDK
client terminates its subprocess in __aexit__). A purely synchronous
finally block would also run under garbage-collection finalization
after the loop is closed, which proves nothing about the run being
stopped, so the await is what makes this test discriminate.

This test FAILS on the old code and PASSES on the fixed code.

Usage: python3 test_abort.py
Exit code 0 = pass.
"""

from __future__ import annotations

import asyncio
import json
import os
import socket
import sys
import threading
import unittest
from http.server import ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

os.environ["AGENT_INTERNAL_TOKEN"] = "test-token-014"
os.environ["AGENT_RUNNER"] = "claude"

import app as app_module  # noqa: E402


class StubRunner:
    """Slow token emitter that records whether it was closed."""

    name = "stub"

    def __init__(self) -> None:
        self.closed = threading.Event()
        self.started = threading.Event()

    @property
    def configured(self) -> bool:
        return True

    async def run_turn(self, session_id, message, context):  # noqa: ANN001, ANN201
        try:
            self.started.set()
            for i in range(1000):
                yield {"type": "token", "text": f"tok{i} "}
                await asyncio.sleep(0.05)
            yield {"type": "done", "text": "done"}
        finally:
            # The await is the point: real runners clean up by awaiting
            # (the Claude SDK client terminates its subprocess in
            # __aexit__). A finally block that only sets a flag would
            # also run under garbage-collection finalization after the
            # loop is closed, which proves nothing about the run being
            # stopped. This await only completes if the generator is
            # closed properly, while its event loop is still open.
            await asyncio.sleep(0.01)
            self.closed.set()


class AbortClosesRunnerTest(unittest.TestCase):
    def test_disconnect_closes_runner_generator(self) -> None:
        stub = StubRunner()
        app_module.RUNNER = stub

        server = ThreadingHTTPServer(("127.0.0.1", 0), app_module.Handler)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            body = json.dumps({"message": "hello", "session_id": "test"}).encode()
            sock = socket.create_connection(("127.0.0.1", port), timeout=5)
            try:
                sock.sendall(
                    b"POST /turn HTTP/1.1\r\n"
                    b"Host: 127.0.0.1\r\n"
                    b"Content-Type: application/json\r\n"
                    b"Authorization: Bearer test-token-014\r\n"
                    b"Content-Length: " + str(len(body)).encode() + b"\r\n"
                    b"Connection: close\r\n\r\n" + body
                )
                # Read until the first token event arrives. The response
                # is chunked NDJSON, so the first newline in the stream
                # is the end of the HTTP status line, not an event: keep
                # reading until the token text itself appears.
                buf = b""
                while b"tok0" not in buf and len(buf) < 65536:
                    chunk = sock.recv(4096)
                    if not chunk:
                        break
                    buf += chunk
                self.assertIn(b"tok0", buf, f"no token event received: {buf!r}")
            finally:
                sock.close()
            # The server must close the runner's generator promptly.
            self.assertTrue(
                stub.closed.wait(timeout=5),
                "runner generator was NOT closed after client disconnect "
                "(abort leak: the run keeps going after the user stopped it)",
            )
        finally:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
