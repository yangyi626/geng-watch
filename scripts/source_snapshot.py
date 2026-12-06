"""Strict source identity plus Godot-generated, resource-bound sidecar files."""
from pathlib import Path, PurePosixPath
import hashlib
import json
import re
import subprocess

TEXTURES = {".png", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".tga"}
IMPORTERS = {extension: ("texture", "CompressedTexture2D") for extension in TEXTURES}
IMPORTERS.update({".ttf": ("font_data_dynamic", "FontFile"), ".otf": ("font_data_dynamic", "FontFile"),
                  ".wav": ("wav", "AudioStreamWAV"), ".ogg": ("oggvorbisstr", "AudioStreamOggVorbis"),
                  ".mp3": ("mp3", "AudioStreamMP3")})
UID = re.compile(r"uid://[a-z0-9]{1,20}")
GENERATED_OUTPUTS = {"SOURCE_VERSION.json", "SOURCE_FILES.json", "data/build_info.json"}
BUILD_DIRECTORIES = {".godot", "builds", "artifacts", "deliverables", ".local", "__pycache__"}


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def source_path(root, name):
    relative = PurePosixPath(name)
    if relative.is_absolute() or not relative.parts or any(part in (".", "..") for part in relative.parts) or relative.as_posix() != name:
        raise RuntimeError("Invalid source path: " + name)
    path = root
    for part in relative.parts:
        path = path / part
        if path.is_symlink():
            raise RuntimeError("Source path may not use a symlink: " + name)
    if not path.is_file():
        raise RuntimeError("Missing source file: " + name)
    return path


def _quoted_field(section, name):
    fields = re.findall(r"^" + re.escape(name) + r"=(.+)$", section, re.MULTILINE)
    if len(fields) != 1:
        raise RuntimeError("Invalid Godot metadata field: " + name)
    return json.loads(fields[0])


def generated_sidecar(root, name, versioned):
    """Accept only UID/import metadata paired with an exact versioned resource."""
    if name.endswith((".gd.uid", ".gdshader.uid")):
        resource = name[:-4]
        if resource not in versioned:
            raise RuntimeError("Unversioned script for Godot UID: " + name)
        source_path(root, resource)
        data = source_path(root, name).read_text()
        if len(data) > 128 or not UID.fullmatch(data.rstrip("\r\n")):
            raise RuntimeError("Invalid Godot UID metadata: " + name)
        return
    if name.endswith(".import"):
        resource = name[:-7]
        if resource not in versioned or PurePosixPath(resource).suffix.lower() not in IMPORTERS:
            raise RuntimeError("Unversioned or unsupported import resource: " + name)
        source_path(root, resource)
        path = source_path(root, name)
        if path.stat().st_size > 65536:
            raise RuntimeError("Oversized Godot import metadata: " + name)
        data = path.read_text()
        if len(re.findall(r"^\[remap\]$", data, re.MULTILINE)) != 1 or len(re.findall(r"^\[deps\]$", data, re.MULTILINE)) != 1:
            raise RuntimeError("Invalid Godot import sections: " + name)
        remap = re.split(r"^\[remap\]\s*$", data, flags=re.MULTILINE)[1]
        remap = re.split(r"^\[", remap, maxsplit=1, flags=re.MULTILINE)[0]
        deps = re.split(r"^\[deps\]\s*$", data, flags=re.MULTILINE)[1]
        deps = re.split(r"^\[", deps, maxsplit=1, flags=re.MULTILINE)[0]
        if _quoted_field(deps, "source_file") != "res://" + resource:
            raise RuntimeError("Godot import resource does not match sidecar: " + name)
        if not UID.fullmatch(_quoted_field(remap, "uid")):
            raise RuntimeError("Invalid Godot import UID: " + name)
        identity = (_quoted_field(remap, "importer"), _quoted_field(remap, "type"))
        if identity != IMPORTERS[PurePosixPath(resource).suffix.lower()]:
            raise RuntimeError("Godot importer does not match its resource type: " + name)
        destinations = _quoted_field(deps, "dest_files")
        if not isinstance(destinations, list) or not destinations or not all(isinstance(item, str) for item in destinations):
            raise RuntimeError("Invalid Godot import destinations: " + name)
        expected = re.compile(r"res://\.godot/imported/" + re.escape(PurePosixPath(resource).name) + r"-[0-9a-f]{32}\.[A-Za-z0-9_.-]+")
        if any(not expected.fullmatch(item) for item in destinations):
            raise RuntimeError("Godot import points outside generated cache: " + name)
        remaps = re.findall(r"^path(?:\.[A-Za-z0-9_]+)?=(.+)$", remap, re.MULTILINE)
        if not remaps or any(json.loads(item) not in destinations for item in remaps):
            raise RuntimeError("Godot remap destination mismatch: " + name)
        return
    raise RuntimeError("Source contains an uncommitted file: " + name)


def git_source(root):
    versioned = set(subprocess.check_output(["git", "ls-files", "-z"], cwd=root).decode("utf-8", errors="surrogateescape").split("\0")) - {""}
    status = subprocess.check_output(["git", "status", "--porcelain=v1", "-z", "--untracked-files=all"], cwd=root)
    extras = {}
    for entry in status.decode("utf-8", errors="surrogateescape").split("\0"):
        if not entry:
            continue
        if not entry.startswith("?? "):
            raise RuntimeError("Commit release changes before export/packaging; tracked source changed: " + entry[3:])
        name = entry[3:]
        generated_sidecar(root, name, versioned)
        extras[name] = digest(source_path(root, name))
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    return commit, dict(sorted(extras.items()))


def archived_source(root):
    manifest = json.loads(source_path(root, "SOURCE_FILES.json").read_text())
    if not isinstance(manifest, dict):
        raise RuntimeError("Invalid source ZIP file manifest")
    for name, expected in manifest.items():
        if digest(source_path(root, name)) != expected:
            raise RuntimeError("Source ZIP was modified; commit changes in Git before a new release: " + name)
    extras = {}
    for path in root.rglob("*"):
        name = path.relative_to(root).as_posix()
        if any(part in BUILD_DIRECTORIES for part in path.relative_to(root).parts):
            continue
        if path.is_dir() and not path.is_symlink():
            continue
        if name in manifest or name in GENERATED_OUTPUTS:
            continue
        generated_sidecar(root, name, manifest)
        extras[name] = digest(source_path(root, name))
    version = json.loads(source_path(root, "SOURCE_VERSION.json").read_text())
    return version["commit"], dict(sorted(extras.items()))


def inspect_source(root):
    return git_source(root) if (root / ".git").exists() else archived_source(root)
