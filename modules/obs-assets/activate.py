#!/usr/bin/env python3

import json
import os
import shutil
import sys
from pathlib import Path


assets = Path(sys.argv[1])
config = Path(sys.argv[2])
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
