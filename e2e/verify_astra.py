from playwright.sync_api import sync_playwright

def run_cuj(page):
    page.goto("http://localhost:8080")
    page.wait_for_timeout(2000)

    # Fill registration node fields
    page.fill("#reg-node-name", "ASTRA-SANDBOX-09")
    page.wait_for_timeout(500)
    page.fill("#reg-node-wallet", "0x3A29D4791EBA984CE0014BFE00194E938A99E2AA")
    page.wait_for_timeout(500)

    # Click Register Node button to trigger Web3 simulated lifecycle
    page.click("#register-node-btn")
    page.wait_for_timeout(6000) # wait for mock transaction phases to finish

    # Chat Co-Pilot trigger
    page.fill("#copilot-input", "How does SLAM and bathymetric sonar work?")
    page.wait_for_timeout(500)
    page.click("#copilot-send-btn")
    page.wait_for_timeout(3000) # wait for dynamic co-pilot to reply

    # Take a final screen verification screenshot
    page.screenshot(path="/home/jules/verification/screenshots/verification.png")
    page.wait_for_timeout(1000)

if __name__ == "__main__":
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(
            record_video_dir="/home/jules/verification/videos"
        )
        page = context.new_page()
        try:
            run_cuj(page)
        finally:
            context.close()
            browser.close()
