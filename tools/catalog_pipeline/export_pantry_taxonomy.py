#!/usr/bin/env python3
"""
Exports Stew Pot's canonical Pantry ingredient taxonomy (keys, display names,
categories, aliases, and per-100g calories/macros) directly from the Dart
IngredientCatalog source files into tools/catalog_pipeline/pantry_ingredients.json.

This keeps the Flutter app's Pantry list as the single source of truth so the
shared recipe catalog pipeline strictly enforces 100% canonical pantry keys.
"""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
CATALOG_FILES = [
    REPO_ROOT / "lib" / "data" / "ingredient_catalog.dart",
    REPO_ROOT / "lib" / "data" / "ingredient_catalog_extended.dart",
    REPO_ROOT / "lib" / "data" / "ingredient_catalog_expanded_500.dart",
]
DEFAULT_OUT = Path(__file__).resolve().parent / "pantry_ingredients.json"


def _unescape_dart_str(s: str) -> str:
    return s.replace("\\'", "'").replace('\\"', '"').replace("\\\\", "\\")


def _parse_standard_profiles(text: str) -> list[dict[str, Any]]:
    """Parses full IngredientProfile(...) blocks in ingredient_catalog.dart."""
    results: list[dict[str, Any]] = []
    # Split on IngredientProfile(
    blocks = text.split("IngredientProfile(")[1:]
    for blk in blocks:
        # Stop at matching closing paren before next entry
        key_m = re.search(r"key:\s*'((?:\\'|[^'])*)'", blk)
        name_m = re.search(r"name:\s*'((?:\\'|[^'])*)'", blk)
        cat_m = re.search(r"category:\s*IngredientCategory\.([a-zA-Z0-9_]+)", blk)
        if not (key_m and name_m and cat_m):
            continue
        aliases: list[str] = []
        alias_m = re.search(r"aliases:\s*(?:const\s*)?\[([^\]]*)\]", blk, flags=re.S)
        if alias_m:
            aliases = [
                _unescape_dart_str(m)
                for m in re.findall(r"'((?:\\'|[^'])*)'", alias_m.group(1))
            ]
        results.append(
            {
                "key": _unescape_dart_str(key_m.group(1)),
                "name": _unescape_dart_str(name_m.group(1)),
                "category": cat_m.group(1),
                "aliases": aliases,
            }
        )
    return results


def _parse_helper_profiles(text: str) -> list[dict[str, Any]]:
    """Parses compact _p(...) / _e(...) helper calls in extended/expanded files."""
    results: list[dict[str, Any]] = []
    # Match _p('key', 'Name', IngredientCategory.cat, ..., aliases: [...])
    # or _e('key', 'Name', IngredientCategory.cat, ..., ['alias1', 'alias2'])
    # Let's locate each helper invocation cleanly by balancing parentheses.
    pattern = re.compile(r"\b_[pe]\(")
    pos = 0
    while True:
        m = pattern.search(text, pos)
        if not m:
            break
        start = m.end()
        depth = 1
        i = start
        in_str: str | None = None
        while i < len(text) and depth > 0:
            ch = text[i]
            if in_str:
                if ch == "\\" and i + 1 < len(text):
                    i += 2
                    continue
                if ch == in_str:
                    in_str = None
            else:
                if ch in ("'", '"'):
                    in_str = ch
                elif ch == "(":
                    depth += 1
                elif ch == ")":
                    depth -= 1
            i += 1
        body = text[start : i - 1]
        pos = i

        # Check key/name/category either positional or named
        key_m = re.search(r"key:\s*'((?:\\'|[^'])*)'", body)
        name_m = re.search(r"name:\s*'((?:\\'|[^'])*)'", body)
        cat_m = re.search(r"IngredientCategory\.([a-zA-Z0-9_]+)", body)

        if key_m and name_m and cat_m:
            key = _unescape_dart_str(key_m.group(1))
            name = _unescape_dart_str(name_m.group(1))
            category = cat_m.group(1)
        else:
            # Positional: first two string literals before IngredientCategory.
            if not cat_m:
                continue
            prefix = body[: cat_m.start()]
            strs = re.findall(r"'((?:\\'|[^'])*)'", prefix)
            if len(strs) < 2:
                continue
            key = _unescape_dart_str(strs[0])
            name = _unescape_dart_str(strs[1])
            category = cat_m.group(1)

        aliases: list[str] = []
        alias_m = re.search(r"\[([^\]]*)\]", body, flags=re.S)
        if alias_m:
            aliases = [
                _unescape_dart_str(s)
                for s in re.findall(r"'((?:\\'|[^'])*)'", alias_m.group(1))
            ]

        results.append(
            {
                "key": key,
                "name": name,
                "category": category,
                "aliases": aliases,
            }
        )
    return results


def export_taxonomy(out_path: Path = DEFAULT_OUT) -> list[dict[str, Any]]:
    seen: dict[str, dict[str, Any]] = {}
    for path in CATALOG_FILES:
        text = path.read_text(encoding="utf-8")
        entries = _parse_standard_profiles(text) + _parse_helper_profiles(text)
        for item in entries:
            k = item["key"].strip()
            if not k:
                continue
            if k not in seen:
                seen[k] = item
            else:
                # Merge aliases
                existing = seen[k]["aliases"]
                for a in item["aliases"]:
                    if a not in existing:
                        existing.append(a)

    ordered = list(seen.values())
    payload = {
        "count": len(ordered),
        "ingredients": ordered,
    }
    out_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    return ordered


if __name__ == "__main__":
    items = export_taxonomy()
    print(f"Exported {len(items)} canonical pantry ingredients to {DEFAULT_OUT}")
