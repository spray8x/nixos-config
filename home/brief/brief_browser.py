"""brief-browser: read-only access to social sites for the daily brief.

Uses a dedicated Firefox profile (Playwright), separate from the normal browser
profile, so logins made here stay here.

  brief-browser login            open a window to sign in to each site; close it when done
  brief-browser read [--headed]  print JSON {site: page text} for the Proton inbox list and
                                 notification/message pages (never opens individual emails)
"""
import json
import os
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright, TimeoutError as PWTimeout

PROFILE = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "brief-firefox"

LOGIN = [
    "https://account.proton.me/mail",
    "https://www.linkedin.com/login",
]

READ = {
    "proton_inbox": "https://mail.proton.me/u/1/inbox#category=primary",
    "proton_newsletters": "https://mail.proton.me/u/1/inbox#category=newsletters",
    "linkedin_notifications": "https://www.linkedin.com/notifications/",
    "linkedin_messages": "https://www.linkedin.com/messaging/",
    "linkedin_invitations": "https://www.linkedin.com/mynetwork/invitation-manager/",
}

MAX_CHARS = 12000


def context(p, headless):
    PROFILE.mkdir(parents=True, exist_ok=True)
    return p.firefox.launch_persistent_context(
        str(PROFILE), headless=headless, viewport={"width": 1280, "height": 900}
    )


def login():
    with sync_playwright() as p:
        ctx = context(p, headless=False)
        pages = list(ctx.pages)
        for i, url in enumerate(LOGIN):
            page = pages[0] if i == 0 and pages else ctx.new_page()
            try:
                page.goto(url, timeout=30000)
            except Exception as e:
                print(f"could not open {url}: {str(e).splitlines()[0]}")
        print(f"Sign in on each tab, then close the window. Profile: {PROFILE}")
        try:
            ctx.wait_for_event("close", timeout=0)
        except Exception:
            pass


def looks_logged_out(url, text):
    u = url.lower()
    return any(k in u for k in ("/login", "/signin", "authwall", "/i/flow/login", "/onboarding", "redirect_after_login", "account.proton.me")) or (
        len(text) < 400 and "sign in" in text.lower()
    )


def read(headless):
    out = {}
    with sync_playwright() as p:
        ctx = context(p, headless=headless)
        page = ctx.pages[0] if ctx.pages else ctx.new_page()
        for name, url in READ.items():
            try:
                page.goto(url, wait_until="domcontentloaded", timeout=30000)
                try:
                    page.wait_for_load_state("networkidle", timeout=8000)
                except PWTimeout:
                    pass
                page.wait_for_timeout(6000 if name.startswith("proton") else 1500)
                text = page.inner_text("body")
                if looks_logged_out(page.url, text):
                    out[name] = {"error": "not logged in", "url": page.url}
                else:
                    out[name] = {"url": page.url, "text": text[:MAX_CHARS]}
            except Exception as e:
                out[name] = {"error": f"{type(e).__name__}: {e}"[:300], "url": url}
        ctx.close()
    json.dump(out, sys.stdout, ensure_ascii=False, indent=1)
    print()


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
    elif args[0] == "login":
        login()
    elif args[0] == "read":
        read(headless="--headed" not in args)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
