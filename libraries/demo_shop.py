"""A loopback storefront with an isolated SQLite database per Robot test."""

import json
import sqlite3
from contextlib import ExitStack, closing
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread

__all__ = ["start_demo_shop", "stop_demo_shop"]

_price_cents = 450
_stock = 5
_resources = ExitStack()


def _available(db):
    sold, = db.execute("SELECT COALESCE(SUM(quantity), 0) FROM orders").fetchone()
    return _stock - sold


def _handler(store_name, database):
    page = (Path(__file__).resolve().parents[1] / "fixtures" / "shop.html").read_bytes()

    class ShopHandler(BaseHTTPRequestHandler):
        def _reply(self, status, body):
            is_html = isinstance(body, bytes)
            content = body if is_html else json.dumps(body).encode()
            self.send_response(status)
            self.send_header("Content-Type", "text/html; charset=utf-8" if is_html else "application/json")
            self.send_header("Content-Length", str(len(content)))
            self.end_headers()
            self.wfile.write(content)

        def do_GET(self):
            if self.path == "/":
                return self._reply(200, page)
            if self.path != "/product":
                return self._reply(404, {"error": "Not found"})
            with closing(sqlite3.connect(database)) as db:
                self._reply(200, {
                    "store": store_name, "product": "notebook",
                    "price_cents": _price_cents, "stock": _available(db),
                })

        def do_POST(self):
            if self.path != "/orders":
                return self._reply(404, {"error": "Not found"})
            try:
                size = int(self.headers.get("Content-Length", "0"))
                if not 0 < size <= 4096:
                    raise ValueError
                quantity = json.loads(self.rfile.read(size))["quantity"]
                if type(quantity) is not int or quantity < 1:
                    raise ValueError
            except (ValueError, KeyError, TypeError):
                return self._reply(400, {"error": "Quantity must be a positive integer"})

            total = quantity * _price_cents
            with closing(sqlite3.connect(database)) as db:
                # Reserve the write lock before reading stock so two orders cannot oversell.
                db.execute("BEGIN IMMEDIATE")
                if quantity > _available(db):
                    return self._reply(409, {"error": "Insufficient stock"})
                order = db.execute(
                    "INSERT INTO orders (quantity, total_cents) VALUES (?, ?)", (quantity, total)
                )
                db.commit()
                self._reply(201, {"id": order.lastrowid, "quantity": quantity, "total_cents": total})

        def log_message(self, *args):
            pass  # Robot records the requests and responses in its own log.

    return ShopHandler


def start_demo_shop(store_name: str) -> tuple[str, str]:
    """Return the base URL and SQLite path of a fresh shop on a free local port."""
    global _resources
    stop_demo_shop()
    with ExitStack() as resources:
        directory = resources.enter_context(TemporaryDirectory(prefix="demo_shop_"))
        database = str(Path(directory) / "shop.db")
        with closing(sqlite3.connect(database)) as db:
            db.execute("CREATE TABLE orders (id INTEGER PRIMARY KEY, quantity INTEGER, total_cents INTEGER)")

        server = resources.enter_context(ThreadingHTTPServer(("127.0.0.1", 0), _handler(store_name, database)))
        Thread(target=server.serve_forever, args=(0.05,), daemon=True).start()
        resources.callback(server.shutdown)
        _resources = resources.pop_all()
        return f"http://127.0.0.1:{server.server_port}", database


def stop_demo_shop():
    """Stop the server, close its socket and remove the temporary database."""
    _resources.close()
