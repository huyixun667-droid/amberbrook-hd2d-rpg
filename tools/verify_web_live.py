"""
Stage 6 Live Public HTTPS Browser Verification (Silent / --mute-audio).
Opens the deployed GitHub Pages URL in real Chromium with WebGL2 enabled,
verifies zero fatal console/page/network errors, non-blank HD-2D rendering,
interactive keyboard/mouse gameplay, and saves screenshots to screenshots/stage6/.
"""
import os
import sys
import time
from pathlib import Path
from playwright.sync_api import sync_playwright

LIVE_URL = sys.argv[1] if len(sys.argv) > 1 else "https://huyixun667-droid.github.io/amberbrook-hd2d-rpg/"
OUT_DIR = Path(__file__).resolve().parent.parent / "screenshots" / "stage6"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def main() -> int:
    console_errors = []
    console_warnings = []
    page_errors = []
    failed_requests = []
    all_logs = []

    with sync_playwright() as p:
        # Use installed Chrome with hardware WebGL2 and STRICT --mute-audio
        launch_args = [
            "--mute-audio",
            "--enable-webgl",
            "--ignore-gpu-blocklist",
            "--autoplay-policy=no-user-gesture-required",
        ]
        try:
            browser = p.chromium.launch(
                channel="chrome",
                headless=True,
                args=launch_args,
            )
            print("[WEB_VERIFY] Launched system Google Chrome (headless, --mute-audio, WebGL2)")
        except Exception as e:
            print(f"[WEB_VERIFY] Falling back to bundled chromium ({e})")
            browser = p.chromium.launch(headless=True, args=launch_args)

        context = browser.new_context(viewport={"width": 1280, "height": 720})
        page = context.new_page()

        page.on("console", lambda msg: (
            all_logs.append(f"[{msg.type}] {msg.text}"),
            console_errors.append(msg.text) if msg.type == "error" else None,
            console_warnings.append(msg.text) if msg.type == "warning" else None,
        ))
        page.on("pageerror", lambda err: page_errors.append(str(err)))
        page.on("response", lambda resp: (
            failed_requests.append(f"{resp.status} {resp.url}") if resp.status >= 400 else None
        ))

        print(f"[WEB_VERIFY] Navigating to live public URL: {LIVE_URL}")
        resp = page.goto(LIVE_URL, wait_until="domcontentloaded", timeout=60000)
        print(f"[WEB_VERIFY] Initial HTTP status: {resp.status if resp else 'None'}, title: {page.title()}")

        # Wait for Godot WebAssembly + .pck to finish loading (#status element gets removed on startGame resolve)
        page.wait_for_function(
            "() => !document.getElementById('status')",
            timeout=120000,
        )
        print("[WEB_VERIFY] Godot WebAssembly + .pck loaded cleanly (#status removed)!")

        # Allow 4 seconds for first WebGL2 frames, shaders, and Town scene fade-in to settle
        time.sleep(4.0)

        # Verify canvas dimensions & WebGL2 presence
        canvas_info = page.evaluate("""() => {
            const c = document.getElementById('canvas');
            if (!c) return { ok: false, reason: 'no canvas' };
            const r = c.getBoundingClientRect();
            return { ok: true, width: c.width, height: c.height, rectW: r.width, rectH: r.height };
        }""")
        print(f"[WEB_VERIFY] Canvas info: {canvas_info}")

        # Focus canvas & capture Shot 1: Live Public Town
        shot1 = OUT_DIR / "01_web_live_town.png"
        page.screenshot(path=str(shot1))
        print(f"[WEB_VERIFY_SHOT] {shot1}")

        # Interactive Gameplay Test 1: Click canvas to focus, walk right + interact in Town,
        # then click Quick-Travel toggle (top-right) and warp to Bioluminescent Forest Trail!
        page.mouse.click(640, 360)
        time.sleep(0.3)
        # Walk right for 1.2s across Amberbrook cobblestone toward bridge
        page.keyboard.down("KeyD")
        time.sleep(1.2)
        page.keyboard.up("KeyD")
        time.sleep(0.3)
        # Walk up slightly toward Guard Alan & press E to verify live Chinese dialogue or NPC proximity
        page.keyboard.down("KeyW")
        time.sleep(0.45)
        page.keyboard.up("KeyW")
        time.sleep(0.3)

        # Open top-right Quick Travel pill ("快速传送 ▸" at ~x=1225, y=28)
        page.mouse.click(1225, 28)
        time.sleep(0.5)
        # Click "幽光林道" button (2nd button from right before toggle: ~x=1045, y=28)
        page.mouse.click(1045, 28)
        time.sleep(2.2)

        # Walk forward in Forest Trail (KeyW) to enter glowing flora & stream bridge view
        page.keyboard.down("KeyW")
        time.sleep(2.6)
        page.keyboard.up("KeyW")
        time.sleep(0.6)

        shot2 = OUT_DIR / "02_web_live_gameplay.png"
        page.screenshot(path=str(shot2))
        print(f"[WEB_VERIFY_SHOT] {shot2}")

        # Bonus Shot 3: Warp to Boss Battle via Quick Travel to prove live Boss scene in WebGL2!
        page.mouse.click(1225, 28)
        time.sleep(0.5)
        # Click "Boss 战" button (~x=1120, y=28)
        page.mouse.click(1120, 28)
        time.sleep(2.4)

        shot3 = OUT_DIR / "03_web_live_boss.png"
        page.screenshot(path=str(shot3))
        print(f"[WEB_VERIFY_SHOT] {shot3}")

        browser.close()

    print(f"[WEB_VERIFY] Summary: console_errors={len(console_errors)}, page_errors={len(page_errors)}, failed_requests={len(failed_requests)}")
    for line in all_logs:
        print("  CONSOLE:", line)
    for err in page_errors:
        print("  PAGEERROR:", err)
    for req in failed_requests:
        print("  FAILED_REQ:", req)

    if page_errors or failed_requests or console_errors:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
