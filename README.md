# LockBrowser (iOS 15+)

Build (needs a Mac with Xcode):
1. `brew install xcodegen`
2. `xcodegen && open LockBrowser.xcodeproj`
3. Target > Signing & Capabilities: pick your team, change the bundle ID.
4. Run on your device. A free Apple ID works, but the install expires after 7 days.

Behaviour
- Appears as "Calc+", a working calculator. First launch asks you to set a code (6+ digits).
- Type the code and press = to open the browser, or hold = for Touch ID.
- Wrong codes are silent. After 5, codes are ignored for a growing delay.
- If enrolled fingerprints change, enter the code once to re-enable Touch ID.
- Locks when backgrounded or with the lock button.
- Forgotten code: delete and reinstall (this also wipes browsing data).
