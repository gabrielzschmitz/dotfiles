#!/usr/bin/env python3

import json
import os
import shutil
import sys
from pathlib import Path


assets = Path(sys.argv[1])
sync_script = Path(sys.argv[2])
config = Path(sys.argv[3])
basic = config / "basic"
profile = basic / "profiles" / "Untitled"
scenes = basic / "scenes"
secrets = config / "secrets"
collection_name = "Restream Stream.json"
collection_path = scenes / collection_name
service_path = profile / "service.json"
chat_secret_path = secrets / "restream-chat-url"


def load_json(path):
    with path.open(encoding="utf-8") as file:
        return json.load(file)


def write_json(path, value, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, indent=4) + "\n", encoding="utf-8")
    os.chmod(temporary, mode)
    temporary.replace(path)


def restream_chat_url(collection):
    for source in collection.get("sources", []):
        if source.get("name") == "Restream Chat":
            return source.get("settings", {}).get("url", "")
    return ""


def configure_stream_layout(collection, layout_data):
    sources = collection.setdefault("sources", [])
    layout_uuid = "042dafc0-5ef5-4db4-b250-9884d5fb44a1"
    title_uuid = "23daef65-b837-4bdb-92fb-c411fc83500f"
    layout_url = "http://127.0.0.1:8765/scene"
    layout = next(
        (source for source in sources if source.get("name") == "Stream Layout"),
        None,
    )
    if layout is None:
        layout = {
            "prev_ver": 553648131,
            "name": "Stream Layout",
            "uuid": layout_uuid,
            "id": "browser_source",
            "versioned_id": "browser_source",
            "settings": {
                "url": layout_url,
                "width": 1920,
                "height": 1080,
                "fps": 30,
                "shutdown": False,
                "restart_when_active": False,
                "css": "",
            },
            "mixers": 0,
            "sync": 0,
            "flags": 0,
            "volume": 1.0,
            "balance": 0.5,
            "enabled": True,
            "muted": False,
            "push-to-mute": False,
            "push-to-mute-delay": 0,
            "push-to-talk": False,
            "push-to-talk-delay": 0,
            "hotkeys": {},
            "deinterlace_mode": 0,
            "deinterlace_field_order": 0,
            "monitoring_type": 0,
            "monitoring_enabled": False,
            "private_settings": {},
        }
        sources.append(layout)
    else:
        layout["id"] = "browser_source"
        layout["versioned_id"] = "browser_source"
        layout.setdefault("settings", {}).pop("file", None)
        layout.setdefault("settings", {}).update(
            {
                "url": layout_url,
                "width": 1920,
                "height": 1080,
                "fps": 30,
                "shutdown": False,
                "restart_when_active": False,
                "css": "",
            }
        )

    title = next(
        (source for source in sources if source.get("name") == "Stream Title"),
        None,
    )
    if title is None:
        title = {
            "prev_ver": 553648131,
            "name": "Stream Title",
            "uuid": title_uuid,
            "id": "text_ft2_source",
            "versioned_id": "text_ft2_source",
            "settings": {
                "text": "ADVENT OF CODE - DIA 06",
                "font": {
                    "face": "FreeSerif",
                    "size": 55,
                    "flags": 1,
                },
                "color1": 4291616742,
                "color2": 4291616742,
                "outline": False,
                "extents": False,
            },
            "mixers": 0,
            "sync": 0,
            "flags": 0,
            "volume": 1.0,
            "balance": 0.5,
            "enabled": True,
            "muted": False,
            "push-to-mute": False,
            "push-to-mute-delay": 0,
            "push-to-talk": False,
            "push-to-talk-delay": 0,
            "hotkeys": {},
            "deinterlace_mode": 0,
            "deinterlace_field_order": 0,
            "monitoring_type": 0,
            "monitoring_enabled": False,
            "private_settings": {},
        }
        sources.append(title)
    title.setdefault("settings", {}).update(
        {
            "text": "ADVENT OF CODE - DIA 06",
            "font": {"face": "FreeSerif", "size": 55, "flags": 1},
            "color1": 4291616742,
            "color2": 4291616742,
            "outline": False,
            "extents": False,
        }
    )

    scene = next(
        source
        for source in sources
        if source.get("name") == "STREAM" and source.get("id") == "scene"
    )
    items = scene["settings"]["items"]
    canvas = {"x": 1920.0, "y": 1080.0}
    items[:] = [
        item
        for item in items
        if item.get("name") not in {"Background", "Chat Background"}
    ]
    if not any(item.get("name") == "Stream Layout" for item in items):
        template = items[0]
        background = dict(template)
        background.update(
            {
                "name": "Stream Layout",
                "source_uuid": layout_uuid,
                "visible": True,
                "locked": True,
                "id": max(item.get("id", 0) for item in items) + 1,
                "pos": {"x": 0.0, "y": 0.0},
                "pos_rel": {"x": -1.7777778, "y": -1.0},
                "scale_ref": canvas,
                "scale": {"x": 1.0, "y": 1.0},
                "scale_rel": {"x": 1.0, "y": 1.0},
                "bounds_type": 0,
                "bounds_align": 0,
                "bounds": {"x": 0.0, "y": 0.0},
                "bounds_rel": {"x": 0.0, "y": 0.0},
            }
        )
        items.insert(0, background)

    transforms = {
        "Display": layout_data["slots"]["display"],
        "Webcam": layout_data["slots"]["webcam"],
        "Restream Chat": layout_data["slots"]["chat"],
    }
    display = next(
        source for source in sources if source.get("name") == "Display"
    )
    display.setdefault("settings", {})["show_cursor"] = True
    display["filters"] = [
        item
        for item in display.get("filters", [])
        if item.get("name") != "Desktop Cursor Clip"
    ]
    for item in items:
        if item.get("name") not in transforms:
            continue
        rect = transforms[item["name"]]
        x, y, width, height = (
            rect["x"],
            rect["y"],
            rect["width"],
            rect["height"],
        )
        item.update(
            {
                "pos": {"x": x, "y": y},
                "pos_rel": {
                    "x": x / 540.0 - 1920.0 / 1080.0,
                    "y": y / 540.0 - 1.0,
                },
                "scale_ref": canvas,
                "bounds_type": 2 if item["name"] == "Webcam" else 1,
                "bounds_align": 0,
                "bounds": {"x": width, "y": height},
                "bounds_rel": {"x": width / 540.0, "y": height / 540.0},
                "scale": {"x": 1.0, "y": 1.0},
                "scale_rel": {"x": 1.0, "y": 1.0},
                "crop_left": 0,
                "crop_top": 0,
                "crop_right": 0,
                "crop_bottom": 0,
            }
        )
    if not any(item.get("name") == "Stream Title" for item in items):
        title_item = dict(items[0])
        title_item.update(
            {
                "name": "Stream Title",
                "source_uuid": title_uuid,
                "visible": True,
                "locked": False,
                "id": max(item.get("id", 0) for item in items) + 1,
            }
        )
        items.append(title_item)
    title_item = next(item for item in items if item.get("name") == "Stream Title")
    title_item.update(
        {
            "pos": {"x": 41.0, "y": 42.0},
            "pos_rel": {"x": -1.701851845, "y": -0.922222197},
            "scale_ref": canvas,
            "scale": {"x": 0.787921369, "y": 0.779999971},
            "scale_rel": {"x": 0.787921369, "y": 0.779999971},
            "bounds_type": 0,
            "bounds_align": 0,
            "bounds": {"x": 0.0, "y": 0.0},
            "bounds_rel": {"x": 0.0, "y": 0.0},
        }
    )
    chat = next(source for source in sources if source.get("name") == "Restream Chat")
    chat["settings"].update({"width": 480, "height": 800})
    scripts = collection.setdefault("modules", {}).setdefault("scripts-tool", [])
    scripts[:] = [
        script
        for script in scripts
        if script.get("path") != str(sync_script)
    ]
    scripts.append(
        {
            "path": str(sync_script),
            "settings": {"layout_path": str(config / "layout.json")},
        }
    )


def update_basic_section(path, values):
    lines = path.read_text(encoding="utf-8").splitlines()
    section_start = next(
        (index for index, line in enumerate(lines) if line.strip() == "[Basic]"),
        None,
    )
    if section_start is None:
        lines.extend(["", "[Basic]"])
        section_start = len(lines) - 1

    section_end = next(
        (
            index
            for index in range(section_start + 1, len(lines))
            if lines[index].startswith("[")
        ),
        len(lines),
    )
    section = lines[section_start + 1 : section_end]
    for key, value in values.items():
        replacement = f"{key}={value}"
        key_index = next(
            (
                index
                for index, line in enumerate(section)
                if line.partition("=")[0] == key
            ),
            None,
        )
        if key_index is None:
            section.append(replacement)
        else:
            section[key_index] = replacement
    lines[section_start + 1 : section_end] = section
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


scenes.mkdir(parents=True, exist_ok=True)
profile.mkdir(parents=True, exist_ok=True)
secrets.mkdir(mode=0o700, parents=True, exist_ok=True)
os.chmod(secrets, 0o700)

collection = load_json(assets / "scenes" / collection_name)
layout_path = config / "layout.json"
if not layout_path.exists():
    shutil.copyfile(assets / "layout.json", layout_path)
    os.chmod(layout_path, 0o600)
layout_data = load_json(layout_path)
configure_stream_layout(collection, layout_data)
if not chat_secret_path.exists() and collection_path.exists():
    current_url = restream_chat_url(load_json(collection_path))
    if current_url:
        chat_secret_path.write_text(current_url + "\n", encoding="utf-8")
        os.chmod(chat_secret_path, 0o600)

chat_url = ""
if chat_secret_path.exists():
    chat_url = chat_secret_path.read_text(encoding="utf-8").strip()
for source in collection.get("sources", []):
    if source.get("name") == "Restream Chat":
        source.setdefault("settings", {})["url"] = chat_url

previous_service = load_json(service_path) if service_path.exists() else {}
service = load_json(assets / "profiles" / "Untitled" / "service.json")
old_settings = previous_service.get("settings", {})
service_settings = service.setdefault("settings", {})
for key in ("key", "stream_key_link"):
    if old_settings.get(key):
        service_settings[key] = old_settings[key]

shutil.copyfile(
    assets / "profiles" / "Untitled" / "basic.ini",
    profile / "basic.ini",
)
shutil.copyfile(
    assets / "profiles" / "Untitled" / "streamEncoder.json",
    profile / "streamEncoder.json",
)
shutil.copyfile(
    assets / "profiles" / "Untitled" / "recordEncoder.json",
    profile / "recordEncoder.json",
)
write_json(service_path, service)
write_json(collection_path, collection)

user_ini = config / "user.ini"
if user_ini.exists():
    update_basic_section(
        user_ini,
        {
            "Profile": "Untitled",
            "ProfileDir": "Untitled",
            "SceneCollection": "Restream Stream",
            "SceneCollectionFile": collection_name,
        },
    )

print("Installed declarative OBS profile and Restream scene collection.")
