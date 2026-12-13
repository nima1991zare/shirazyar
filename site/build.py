"""Render the bundled Persian legal markdown into the GitHub Pages site.

Deliberately tiny: `app/assets/legal/*.md` is the single source of truth, so the
hosted pages the Myket listing links to can never drift from what the app shows
on its own «حریم خصوصی» and «شرایط استفاده» screens.

Run from anywhere:  python site/build.py
"""

from __future__ import annotations

import html
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
LEGAL = ROOT / "app" / "assets" / "legal"
SITE = ROOT / "site"

STYLE = """
  :root {
    color-scheme: light dark;
    --bg: #fbf8f3; --fg: #1c1a17; --muted: #5f5850;
    --card: #ffffff; --line: #e6ded2; --accent: #7a4b1e;
  }
  @media (prefers-color-scheme: dark) {
    :root { --bg:#16140f; --fg:#f2ece3; --muted:#a89e91; --card:#211d17; --line:#332d24; --accent:#e0a86a; }
  }
  * { box-sizing: border-box; }
  body {
    margin: 0; background: var(--bg); color: var(--fg);
    font-family: Vazirmatn, "Segoe UI", Tahoma, sans-serif;
    line-height: 2; font-size: 17px;
  }
  .wrap { max-width: 720px; margin: 0 auto; padding: 40px 20px 72px; }
  a.back { color: var(--accent); text-decoration: none; font-size: 0.95rem; }
  h1 { font-size: 1.8rem; font-weight: 900; margin: 24px 0 8px; }
  h2 { font-size: 1.15rem; font-weight: 800; margin: 36px 0 4px; color: var(--accent); }
  p { margin: 12px 0; }
  ul { padding-inline-start: 22px; }
  li { margin: 6px 0; }
  code { background: var(--card); border: 1px solid var(--line); border-radius: 6px; padding: 2px 6px; direction: ltr; display: inline-block; }
  strong { font-weight: 800; }
  footer { margin-top: 48px; padding-top: 16px; border-top: 1px solid var(--line); color: var(--muted); font-size: 0.92rem; }
"""

PAGE = """<!doctype html>
<html lang="fa" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} — شیراز‌یار</title>
<meta name="description" content="{title} برنامه شیراز‌یار">
<style>{style}</style>
</head>
<body>
<div class="wrap">
<a class="back" href="index.html">&#8594; بازگشت</a>
{body}
<footer>پشتیبانی: <code>Nima1991zare@gmail.com</code></footer>
</div>
</body>
</html>
"""


def inline(text: str) -> str:
    text = html.escape(text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"`(.+?)`", r"<code>\1</code>", text)
    return text


def render(md: str) -> tuple[str, str]:
    title = ""
    out: list[str] = []
    in_list = False
    for raw in md.splitlines():
        line = raw.rstrip()
        if not line:
            if in_list:
                out.append("</ul>")
                in_list = False
            continue
        if line.startswith("# "):
            title = line[2:].strip()
            out.append(f"<h1>{inline(title)}</h1>")
        elif line.startswith("## "):
            if in_list:
                out.append("</ul>")
                in_list = False
            out.append(f"<h2>{inline(line[3:].strip())}</h2>")
        elif line.startswith("- "):
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{inline(line[2:].strip())}</li>")
        else:
            if in_list:
                out.append("</ul>")
                in_list = False
            out.append(f"<p>{inline(line)}</p>")
    if in_list:
        out.append("</ul>")
    return title, "\n".join(out)


def main() -> None:
    SITE.mkdir(exist_ok=True)
    for src, dest in (("privacy-fa.md", "privacy.html"), ("terms-fa.md", "terms.html")):
        title, body = render((LEGAL / src).read_text(encoding="utf-8"))
        (SITE / dest).write_text(
            PAGE.format(title=title, style=STYLE, body=body), encoding="utf-8"
        )
        print(f"{src} -> site/{dest}")


if __name__ == "__main__":
    main()
