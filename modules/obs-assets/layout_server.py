#!/usr/bin/env python3

import argparse
import json
import math
import os
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


DEFAULT_SLOTS = {
    "qr": {"x": 1631.136, "y": 22.618, "width": 240.262, "height": 319.418},
    "socials": {"x": 1419.414, "y": 93.699, "width": 207.329, "height": 181.372},
}

SLOT_LABELS = {
    "display": "Desktop",
    "webcam": "Webcam",
    "chat": "Chat",
    "qr": "Livepix QR",
    "socials": "Social links",
}


def format_number(value):
    rounded = round(value)
    if abs(value - rounded) < 0.05:
        return str(rounded)
    return f"{value:.1f}"


def geometry_detail(rect):
    return (
        f"x {format_number(rect['x'])} · y {format_number(rect['y'])} · "
        f"{format_number(rect['width'])}×{format_number(rect['height'])}"
    )


def describe_change(before, after):
    labels = []
    details = []
    if before.get("title") != after.get("title"):
        labels.append("Stream title changed")
    before_slots = before.get("slots", {})
    after_slots = after.get("slots", {})
    for name in SLOT_LABELS:
        previous = before_slots.get(name)
        current = after_slots.get(name)
        if previous == current:
            continue
        if current is None:
            labels.append(f"{SLOT_LABELS[name]} removed")
            continue
        if previous is None:
            verb = "added"
        else:
            moved = (
                previous.get("x") != current.get("x")
                or previous.get("y") != current.get("y")
            )
            resized = (
                previous.get("width") != current.get("width")
                or previous.get("height") != current.get("height")
            )
            verb = (
                "moved and resized"
                if moved and resized
                else "moved"
                if moved
                else "resized"
                if resized
                else "changed"
            )
        labels.append(f"{SLOT_LABELS[name]} {verb}")
        details.append(f"{SLOT_LABELS[name]} at {geometry_detail(current)}")
    if not labels:
        return "Layout saved", ""
    return " · ".join(labels), " · ".join(details)


def validate_layout(value):
    if not isinstance(value, dict) or value.get("version") != 1:
        raise ValueError("Unsupported layout format.")
    if value.get("canvas") != {"width": 1920, "height": 1080}:
        raise ValueError("Canvas must stay 1920 × 1080.")

    title = value.get("title", "ADVENT OF CODE - DIA 06")
    if not isinstance(title, str) or len(title) > 64:
        raise ValueError("Title must be text no longer than 64 characters.")
    if any(ord(character) < 32 for character in title):
        raise ValueError("Title cannot contain control characters.")

    slots = value.get("slots")
    required_slots = {"display", "webcam", "chat"}
    allowed_slots = required_slots | set(DEFAULT_SLOTS)
    if (
        not isinstance(slots, dict)
        or not required_slots.issubset(slots)
        or not set(slots).issubset(allowed_slots)
    ):
        raise ValueError("Layout must define Display, Webcam, and Chat slots.")
    slots = dict(slots)
    for name, rect in DEFAULT_SLOTS.items():
        slots.setdefault(name, rect)

    normalized = {
        "version": 1,
        "title": title,
        "canvas": {"width": 1920, "height": 1080},
        "slots": {},
    }
    for name, rect in slots.items():
        if not isinstance(rect, dict) or set(rect) != {
            "x",
            "y",
            "width",
            "height",
        }:
            raise ValueError(f"{name} must have x, y, width, and height.")
        values = {}
        for key, raw in rect.items():
            if isinstance(raw, bool) or not isinstance(raw, (int, float)):
                raise ValueError(f"{name}.{key} must be a number.")
            if not math.isfinite(raw):
                raise ValueError(f"{name}.{key} must be finite.")
            values[key] = round(float(raw), 3)

        if values["x"] < 0 or values["y"] < 0:
            raise ValueError(f"{name} cannot start outside the canvas.")
        if values["width"] < 80 or values["height"] < 80:
            raise ValueError(f"{name} must be at least 80 × 80.")
        if values["x"] + values["width"] > 1920:
            raise ValueError(f"{name} must fit inside the canvas width.")
        if values["y"] + values["height"] > 1080:
            raise ValueError(f"{name} must fit inside the canvas height.")
        normalized["slots"][name] = values
    return normalized


def make_handler(layout_path, history_path, page_path, css_path, font_dir, port):
    history_lock = threading.Lock()
    font_files = {
        "cormorant-garamond-latin.woff2",
        "lora-latin.woff2",
        "eczar-latin.woff2",
        "courier-prime-latin.woff2",
        "noto-egyptian-hieroglyphs.woff2",
    }
    icon_files = {"GZS-BG.svg", "dispositum.svg"}

    class Handler(BaseHTTPRequestHandler):
        server_version = "Dispositum/1"

        def load_layout(self):
            return validate_layout(json.loads(layout_path.read_text()))

        def load_history(self):
            if not history_path.exists():
                return {"version": 1, "undo": [], "redo": []}
            history = json.loads(history_path.read_text())
            if (
                not isinstance(history, dict)
                or history.get("version") != 1
                or not isinstance(history.get("undo"), list)
                or not isinstance(history.get("redo", []), list)
            ):
                raise ValueError("Invalid layout history file.")
            return {
                "version": 1,
                "undo": [validate_layout(entry) for entry in history["undo"][-50:]],
                "redo": [
                    validate_layout(entry)
                    for entry in history.get("redo", [])[-50:]
                ],
            }

        def history_state(self, history, current):
            undo = history["undo"]
            redo = history["redo"]
            timeline = undo + [current] + list(reversed(redo))
            current_index = len(undo)
            entries = []
            for index in range(len(timeline) - 1, -1, -1):
                if index == current_index:
                    label, detail, kind = "Current state", "", "current"
                elif index > current_index:
                    label, detail = describe_change(
                        timeline[index - 1], timeline[index]
                    )
                    kind = "redo"
                else:
                    label, detail = describe_change(
                        timeline[index], timeline[index + 1]
                    )
                    kind = "undo"
                entries.append(
                    {
                        "index": index,
                        "label": label,
                        "detail": detail,
                        "kind": kind,
                    }
                )
            return {
                "can_undo": bool(undo),
                "count": len(undo),
                "can_redo": bool(redo),
                "redo_count": len(redo),
                "limit": 50,
                "position": current_index + 1,
                "total": len(timeline),
                "entries": entries,
            }

        def write_json_atomic(self, path, value):
            temporary = path.with_suffix(path.suffix + ".tmp")
            temporary.write_text(json.dumps(value, indent=2) + "\n")
            os.chmod(temporary, 0o600)
            temporary.replace(path)

        def send_json(self, status, value):
            payload = json.dumps(value, separators=(",", ":")).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(payload)

        def do_GET(self):
            if self.path == "/api/layout":
                try:
                    value = self.load_layout()
                except (OSError, ValueError, json.JSONDecodeError) as error:
                    self.send_json(500, {"error": str(error)})
                    return
                self.send_json(200, value)
                return

            if self.path == "/api/history":
                try:
                    history = self.load_history()
                    current = self.load_layout()
                except (OSError, ValueError, json.JSONDecodeError) as error:
                    self.send_json(500, {"error": str(error)})
                    return
                self.send_json(200, self.history_state(history, current))
                return

            if self.path == "/layout.css":
                asset_path = css_path
                content_type = "text/css; charset=utf-8"
            elif self.path.startswith("/fonts/"):
                name = self.path.removeprefix("/fonts/")
                if name not in font_files:
                    self.send_error(404)
                    return
                asset_path = font_dir / name
                content_type = "font/woff2"
            elif self.path.startswith("/icons/"):
                name = self.path.removeprefix("/icons/")
                if name not in icon_files:
                    self.send_error(404)
                    return
                asset_path = page_path.parent / name
                content_type = "image/svg+xml"
            elif self.path in {"/", "/scene"}:
                asset_path = page_path
                content_type = "text/html; charset=utf-8"
            else:
                self.send_error(404)
                return

            try:
                payload = asset_path.read_bytes()
            except OSError:
                self.send_error(500, "Editor asset is missing.")
                return
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(payload)

        def do_POST(self):
            if self.path not in {
                "/api/layout",
                "/api/undo",
                "/api/redo",
                "/api/history/jump",
            }:
                self.send_error(404)
                return
            if self.headers.get("Origin") != f"http://127.0.0.1:{port}":
                self.send_json(
                    403, {"error": "Only local editor requests are allowed."}
                )
                return
            if self.path in {"/api/undo", "/api/redo"}:
                with history_lock:
                    try:
                        history = self.load_history()
                        current = self.load_layout()
                        if self.path == "/api/undo":
                            if not history["undo"]:
                                self.send_json(
                                    409,
                                    {
                                        "error": "Nothing to undo.",
                                        "history": self.history_state(
                                            history, current
                                        ),
                                    },
                                )
                                return
                            target = history["undo"].pop()
                            history["redo"].append(current)
                            history["redo"] = history["redo"][-50:]
                        else:
                            if not history["redo"]:
                                self.send_json(
                                    409,
                                    {
                                        "error": "Nothing to redo.",
                                        "history": self.history_state(
                                            history, current
                                        ),
                                    },
                                )
                                return
                            target = history["redo"].pop()
                            history["undo"].append(current)
                            history["undo"] = history["undo"][-50:]
                        self.write_json_atomic(layout_path, target)
                        self.write_json_atomic(history_path, history)
                    except (OSError, ValueError, json.JSONDecodeError) as error:
                        self.send_json(500, {"error": str(error)})
                        return
                self.send_json(
                    200,
                    {
                        "saved": True,
                        "layout": target,
                        "history": self.history_state(history, target),
                    },
                )
                return

            if self.headers.get_content_type() != "application/json":
                self.send_json(415, {"error": "Send application/json."})
                return
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if length < 1 or length > 16384:
                    raise ValueError("Invalid request size.")
                body = self.rfile.read(length)
                payload = json.loads(body)
                if self.path == "/api/history/jump":
                    index = (
                        payload.get("index")
                        if isinstance(payload, dict)
                        else None
                    )
                    if isinstance(index, bool) or not isinstance(index, int):
                        raise ValueError("History index must be an integer.")
                    with history_lock:
                        history = self.load_history()
                        current = self.load_layout()
                        timeline = (
                            history["undo"]
                            + [current]
                            + list(reversed(history["redo"]))
                        )
                        if index < 0 or index >= len(timeline):
                            raise ValueError("History position is out of range.")
                        target = timeline[index]
                        history["undo"] = timeline[:index][-50:]
                        history["redo"] = list(
                            reversed(timeline[index + 1 :])
                        )[-50:]
                        self.write_json_atomic(layout_path, target)
                        self.write_json_atomic(history_path, history)
                    self.send_json(
                        200,
                        {
                            "saved": True,
                            "layout": target,
                            "history": self.history_state(history, target),
                        },
                    )
                    return

                value = validate_layout(payload)
                with history_lock:
                    history = self.load_history()
                    current = self.load_layout()
                    if value != current:
                        history["undo"].append(current)
                        history["undo"] = history["undo"][-50:]
                        history["redo"] = []
                        self.write_json_atomic(layout_path, value)
                        self.write_json_atomic(history_path, history)
            except (OSError, ValueError, json.JSONDecodeError) as error:
                self.send_json(400, {"error": str(error)})
                return
            self.send_json(
                200,
                {
                    "saved": True,
                    "layout": value,
                    "history": self.history_state(history, value),
                },
            )

        def log_message(self, fmt, *args):
            print(f"layout-editor: {self.address_string()} {fmt % args}")

    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--assets", type=Path, required=True)
    parser.add_argument("--defaults", type=Path, required=True)
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()

    config = args.config.expanduser()
    layout_path = config / "layout.json"
    history_path = config / "layout-history.json"
    page_path = args.assets / "layout.html"
    css_path = args.assets / "layout.css"
    font_dir = args.assets / "fonts"
    if not layout_path.exists():
        layout_path.parent.mkdir(parents=True, exist_ok=True)
        layout_path.write_bytes(args.defaults.read_bytes())
        os.chmod(layout_path, 0o600)

    server = ThreadingHTTPServer(
        ("127.0.0.1", args.port),
        make_handler(
            layout_path,
            history_path,
            page_path,
            css_path,
            font_dir,
            args.port,
        ),
    )
    print(f"Dispositum: http://127.0.0.1:{args.port}")
    server.serve_forever()


if __name__ == "__main__":
    main()
