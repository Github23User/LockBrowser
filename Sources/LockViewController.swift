import UIKit
import LocalAuthentication

/// Looks and works like a calculator. Passcode then "=" unlocks; holding "=" uses Touch ID.
final class LockViewController: UIViewController {
    var onUnlock: (() -> Void)?
    private let display = UILabel()
    private let hint = UILabel()
    private var entry = ""            // digits as typed, leading zeros kept
    private var stored: Double?
    private var op: String?
    private var firstCode: String?
    private var context: LAContext?
    private var changing = 0          // 0 no, 1 current code, 2 new code

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        display.textColor = .white
        display.font = .systemFont(ofSize: 64, weight: .light)
        display.textAlignment = .right
        display.adjustsFontSizeToFitWidth = true
        display.minimumScaleFactor = 0.4
        hint.textColor = .gray
        hint.textAlignment = .right

        let rows = [["C", "±", "%", "÷"], ["7", "8", "9", "×"], ["4", "5", "6", "−"],
                    ["1", "2", "3", "+"], ["0", ".", "="]]
        let pad = UIStackView(arrangedSubviews: rows.map { row in
            let line = UIStackView(arrangedSubviews: row.map(makeKey))
            line.spacing = 10
            line.distribution = .fillEqually
            return line
        })
        pad.axis = .vertical
        pad.spacing = 10
        pad.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [hint, display, pad])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
            pad.heightAnchor.constraint(equalTo: safe.heightAnchor, multiplier: 0.65)
        ])
        prepare()
    }

    private func makeKey(_ title: String) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 28)
        b.backgroundColor = "÷×−+=".contains(title) ? .systemOrange : UIColor(white: 0.2, alpha: 1)
        b.layer.cornerRadius = 14
        b.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        if title == "=" {
            b.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(held)))
        }
        return b
    }

    func prepare() {
        context?.invalidate()
        entry = ""; stored = nil; op = nil; firstCode = nil; changing = 0
        display.text = "0"
        hint.text = Passcode.isSet ? " " : "Set code: 6+ digits, then ="
    }

    func startChange() {
        changing = 1
        hint.text = "Current code, then ="
    }

    @objc private func tapped(_ sender: UIButton) {
        guard let key = sender.currentTitle else { return }
        switch key {
        case "0"..."9", ".":
            if entry.count >= 15 || (key == "." && entry.contains(".")) { return }
            if entry.isEmpty && op == nil { stored = nil }
            entry += key
            var shown = String(entry.drop(while: { $0 == "0" }))
            if shown.isEmpty || shown.hasPrefix(".") { shown = "0" + shown }
            display.text = shown
        case "C":
            if changing > 0 { prepare(); onUnlock?(); return }
            entry = ""; stored = nil; op = nil
            display.text = "0"
        case "±", "%":
            let v = current * (key == "±" ? -1 : 0.01)
            entry = ""
            if op == nil { stored = v } else { entry = String(v) }
            show(v)
        case "=":
            if !Passcode.isSet || changing == 2 { return setUp() }
            if changing == 1 {
                if tryUnlockCode(entry) { changing = 2; hint.text = "New code, then =" }
                else { hint.text = "Wrong code" }
                entry = ""; display.text = "0"
                return
            }
            if op == nil && tryUnlockCode(entry) { context?.invalidate(); onUnlock?(); return }
            calculate()
        default:
            if op != nil && !entry.isEmpty { calculate() }
            stored = current
            op = key
            entry = ""
        }
    }

    private var current: Double {
        if !entry.isEmpty { return Double(entry) ?? 0 }
        return stored ?? 0
    }

    private func calculate() {
        guard let a = stored, let o = op else { stored = current; entry = ""; return }
        let b = entry.isEmpty ? a : Double(entry) ?? 0
        let result: Double
        switch o {
        case "+": result = a + b
        case "−": result = a - b
        case "×": result = a * b
        default: result = a / b
        }
        stored = result; op = nil; entry = ""
        show(result)
    }

    private func show(_ v: Double) {
        display.text = v.isFinite ? String(format: "%.10g", v) : "Error"
    }

    private func setUp() {
        let code = entry
        entry = ""; display.text = "0"
        if let first = firstCode {
            if code == first && Passcode.set(code) {
                Passcode.fingerprints = touchIDContext()?.evaluatedPolicyDomainState
                onUnlock?()
            } else {
                firstCode = nil
                hint.text = "No match. Set code again"
            }
        } else if code.count >= 6 && code.allSatisfy({ $0.isNumber }) {
            firstCode = code
            hint.text = "Repeat code, then ="
        } else {
            hint.text = "Use 6+ digits"
        }
    }

    // Fails silently so it still looks like a calculator
    private func tryUnlockCode(_ code: String) -> Bool {
        guard code.count >= 6, code.allSatisfy({ $0.isNumber }) else { return false }
        let defaults = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        guard now >= defaults.double(forKey: "lockedUntil") else { return false }
        if Passcode.check(code) {
            defaults.set(0, forKey: "fails")
            Passcode.fingerprints = touchIDContext()?.evaluatedPolicyDomainState
            return true
        }
        let fails = defaults.integer(forKey: "fails") + 1
        defaults.set(fails, forKey: "fails")
        if fails >= 5 {
            defaults.set(now + min(30 * pow(2, Double(fails - 5)), 3600), forKey: "lockedUntil")
        }
        return false
    }

    private func touchIDContext() -> LAContext? {
        let c = LAContext()
        c.localizedFallbackTitle = ""   // hide the fallback button
        guard c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil),
              c.biometryType == .touchID else { return nil }
        return c
    }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, changing == 0, Passcode.isSet, let c = touchIDContext(),
              let known = Passcode.fingerprints, known == c.evaluatedPolicyDomainState else { return }
        context = c
        c.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                         localizedReason: "Continue") { [weak self] ok, _ in
            DispatchQueue.main.async {
                guard let self = self, self.context === c else { return }
                if ok && UIApplication.shared.applicationState != .background { self.onUnlock?() }
            }
        }
    }
}
