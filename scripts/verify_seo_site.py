#!/usr/bin/env python3
"""Automated SEO, JSON-LD, asset dimension, and private-portal leak verifier."""

from __future__ import annotations

from html.parser import HTMLParser
import json
from pathlib import Path
import re
import struct
import sys

ROOT = Path(__file__).resolve().parent.parent
SITE_DIR = ROOT / "site"
DOCS_DIR = ROOT / "docs"

FORBIDDEN_PATTERNS = [
    re.compile(r"agy\.getundang", re.IGNORECASE),
    re.compile(r"/dl/", re.IGNORECASE),
    re.compile(r"agy_mob_", re.IGNORECASE),
    re.compile(r"GITHUB_TOKEN\s*=", re.IGNORECASE),
]

EXPECTED_PNG_DIMS = {
    SITE_DIR / "assets" / "icon-512.png": (512, 512),
    SITE_DIR / "assets" / "feature-graphic-1024x500.png": (1024, 500),
    SITE_DIR / "assets" / "og-cover-1200x630.png": (1200, 630),
    SITE_DIR / "assets" / "favicon-32.png": (32, 32),
}


def read_png_size(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a valid PNG")
    w, h = struct.unpack(">II", data[16:24])
    return w, h


class SEOParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.in_title = False
        self.in_style = False
        self.in_ld = False
        self.title_parts: list[str] = []
        self.style_parts: list[str] = []
        self.ld_parts: list[str] = []
        self.ld_blocks: list[str] = []
        self.metas: list[dict[str, str]] = []
        self.links: list[dict[str, str]] = []
        self.local_refs: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attr_map = {k.lower(): (v or "") for k, v in attrs}
        t = tag.lower()
        if t == "title":
            self.in_title = True
        elif t == "style":
            self.in_style = True
        elif t == "script" and attr_map.get("type") == "application/ld+json":
            self.in_ld = True
            self.ld_parts = []
        elif t == "meta":
            self.metas.append(attr_map)
        elif t == "link":
            self.links.append(attr_map)
            href = attr_map.get("href", "")
            if href and not href.startswith(("http://", "https://", "#")):
                self.local_refs.append(href)
        elif t in ("img", "a", "source"):
            attr_name = "src" if t == "img" else ("srcset" if t == "source" else "href")
            ref = attr_map.get(attr_name, "").split()[0] if attr_map.get(attr_name, "") else ""
            if ref and not ref.startswith(("http://", "https://", "#", "mailto:")):
                self.local_refs.append(ref)

    def handle_endtag(self, tag: str) -> None:
        t = tag.lower()
        if t == "title":
            self.in_title = False
        elif t == "style":
            self.in_style = False
        elif t == "script" and self.in_ld:
            self.in_ld = False
            self.ld_blocks.append("".join(self.ld_parts).strip())

    def handle_data(self, data: str) -> None:
        if self.in_title:
            self.title_parts.append(data)
        elif self.in_style:
            self.style_parts.append(data)
        elif self.in_ld:
            self.ld_parts.append(data)


def check_html(path: Path, require_bilingual_seo: bool) -> list[str]:
    errors: list[str] = []
    text = path.read_text(encoding="utf-8")
    parser = SEOParser()
    parser.feed(text)

    title = "".join(parser.title_parts).strip()
    if not title or len(title) > 60:
        errors.append(f"{path}: title missing or > 60 chars ({len(title)})")

    desc = ""
    og_props: dict[str, str] = {}
    twitter_card = ""
    for m in parser.metas:
        name = m.get("name", "").lower()
        prop = m.get("property", "").lower()
        if name == "description":
            desc = m.get("content", "")
        elif name == "twitter:card":
            twitter_card = m.get("content", "")
        if prop.startswith("og:"):
            og_props[prop] = m.get("content", "")

    if not desc or len(desc) > 155:
        errors.append(f"{path}: meta description missing or > 155 chars ({len(desc)})")

    canon = [l.get("href", "") for l in parser.links if "canonical" in l.get("rel", "").split()]
    if not canon or not canon[0].startswith("https://"):
        errors.append(f"{path}: missing valid https canonical link")

    for req_og in ("og:title", "og:description", "og:type", "og:image"):
        if not og_props.get(req_og):
            errors.append(f"{path}: missing {req_og}")
    if og_props.get("og:type") != "website":
        errors.append(f"{path}: og:type must be 'website'")
    if twitter_card != "summary_large_image":
        errors.append(f"{path}: twitter:card must be 'summary_large_image'")

    css_bytes = len("".join(parser.style_parts).encode("utf-8"))
    if css_bytes >= 14336:
        errors.append(f"{path}: inline CSS >= 14 KB ({css_bytes} bytes)")

    for ref in parser.local_refs:
        clean_ref = ref.split("#", 1)[0].split("?", 1)[0]
        target = (path.parent / clean_ref).resolve()
        if not target.exists():
            errors.append(f"{path}: broken relative asset/link '{ref}' -> {target}")

    if require_bilingual_seo:
        hreflangs = {
            l.get("hreflang"): l.get("href")
            for l in parser.links
            if "alternate" in l.get("rel", "").split() and l.get("hreflang")
        }
        for lang in ("en", "id", "x-default"):
            if lang not in hreflangs:
                errors.append(f"{path}: missing hreflang='{lang}'")

        types_found: set[str] = set()
        for raw in parser.ld_blocks:
            try:
                obj = json.loads(raw)
            except json.JSONDecodeError as exc:
                errors.append(f"{path}: invalid JSON-LD ({exc})")
                continue
            t = obj.get("@type")
            if t:
                types_found.add(t)
        for req_type in ("VideoGame", "SoftwareApplication"):
            if req_type not in types_found:
                errors.append(f"{path}: missing JSON-LD @type='{req_type}'")

    print(f"OK HTML {path.relative_to(ROOT)}: title={len(title)}c desc={len(desc)}c css={css_bytes}B jsonld={len(parser.ld_blocks)}")
    return errors


def main() -> int:
    errors: list[str] = []

    for png_path, expected_dims in EXPECTED_PNG_DIMS.items():
        if not png_path.exists():
            errors.append(f"Missing asset: {png_path}")
            continue
        dims = read_png_size(png_path)
        if dims != expected_dims:
            errors.append(f"{png_path}: expected {expected_dims}, got {dims}")
        else:
            print(f"OK PNG {png_path.relative_to(ROOT)}: {dims[0]}x{dims[1]} ({png_path.stat().st_size}B)")

    errors.extend(check_html(SITE_DIR / "index.html", require_bilingual_seo=True))
    errors.extend(check_html(SITE_DIR / "id" / "index.html", require_bilingual_seo=True))
    errors.extend(check_html(SITE_DIR / "privacy.html", require_bilingual_seo=False))

    for req_file in (
        SITE_DIR / "sitemap.xml",
        SITE_DIR / "robots.txt",
        SITE_DIR / "manifest.webmanifest",
        SITE_DIR / "404.html",
        DOCS_DIR / "ASO_LAUNCH_CHECKLIST.md",
    ):
        if not req_file.exists():
            errors.append(f"Missing required file: {req_file}")

    # Zero private-portal / secret leak scan across site/ and docs/
    for base_dir in (SITE_DIR, DOCS_DIR):
        if not base_dir.exists():
            continue
        for f in sorted(base_dir.rglob("*")):
            if f.is_file() and f.suffix.lower() in {".html", ".xml", ".txt", ".md", ".css", ".js", ".webmanifest", ".json"}:
                content = f.read_text(encoding="utf-8", errors="replace")
                for pat in FORBIDDEN_PATTERNS:
                    if pat.search(content):
                        errors.append(f"LEAK MATCH ({pat.pattern}) in {f.relative_to(ROOT)}")

    if errors:
        print("FAILED:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print("ALL SEO, ASSET, AND ZERO-LEAK CHECKS PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
