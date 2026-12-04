"""A bare actor host for the suites: answers Dapr's /dapr/config with one actor type and 200 to anything.

Run behind `dapr run --app-id sensor-grid --app-port 5601 ...` so the sidecar accepts actor
reminder calls for that type without a demo app. Usage: python actor_host_stub.py <port> <actor type>.
"""
import http.server
import json
import sys


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/dapr/config"):
            body = json.dumps({"entities": [sys.argv[2]]}).encode()
        else:
            body = b"{}"
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)

    do_POST = do_PUT = do_DELETE = do_GET

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    http.server.HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
