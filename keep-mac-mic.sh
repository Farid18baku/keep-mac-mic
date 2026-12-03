#!/bin/bash
# Keep Mac Mic
# Always keeps your Mac's built-in microphone as the input,
# even when Bluetooth headphones connect.
# A shield icon in the menu bar lets you turn it on and off.
# https://github.com/Farid18baku/keep-mac-mic
#
# Install:    curl -fsSL https://raw.githubusercontent.com/Farid18baku/keep-mac-mic/main/keep-mac-mic.sh | bash
# Uninstall:  curl -fsSL https://raw.githubusercontent.com/Farid18baku/keep-mac-mic/main/keep-mac-mic.sh | bash -s uninstall
#
# Or, from a downloaded copy:
#   bash keep-mac-mic.sh            (install)
#   bash keep-mac-mic.sh uninstall  (remove)

set -e

LABEL="io.github.farid18baku.keep-mac-mic"
APP_DIR="$HOME/Library/Application Support/KeepMacMic"
BIN="$APP_DIR/keep-mac-mic"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$APP_DIR/log.txt"
DOMAIN="gui/$(id -u)"

stop_agent() {
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  # Wait (up to 5 seconds) until the old copy has fully stopped.
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1 || break
    sleep 0.5
  done
}

# ---------- Uninstall ----------
if [ "${1:-}" = "uninstall" ]; then
  stop_agent
  rm -f "$PLIST"
  rm -rf "$APP_DIR"
  defaults delete keep-mac-mic 2>/dev/null || true  # the on/off setting
  echo "Keep Mac Mic is removed."
  exit 0
fi

# ---------- Check for Apple's Command Line Tools ----------
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Apple's Command Line Tools are needed (free)."
  echo "A window will open to install them."
  echo "When that is done, run this script again."
  xcode-select --install || true
  exit 1
fi

mkdir -p "$APP_DIR" "$HOME/Library/LaunchAgents"

# ---------- The app (Swift) ----------
cat > "$APP_DIR/main.swift" <<'SWIFT'
import AppKit
import CoreAudio

let system = AudioObjectID(kAudioObjectSystemObject)
let settings = UserDefaults.standard

// On/off switch, remembered between restarts. On by default.
var enabled: Bool {
    get { settings.object(forKey: "enabled") as? Bool ?? true }
    set { settings.set(newValue, forKey: "enabled") }
}

func log(_ text: String) {
    let time = ISO8601DateFormatter().string(from: Date())
    print("\(time) \(text)")
    fflush(stdout)
}

func address(_ selector: AudioObjectPropertySelector,
             _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector,
                               mScope: scope,
                               mElement: kAudioObjectPropertyElementMain)
}

func allDevices() -> [AudioDeviceID] {
    var addr = address(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &ids) == noErr else { return [] }
    return ids
}

func hasInput(_ id: AudioDeviceID) -> Bool {
    var addr = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)
    var size: UInt32 = 0
    return AudioObjectGetPropertyDataSize(id, &addr, 0, nil, &size) == noErr && size > 0
}

func transportType(_ id: AudioDeviceID) -> UInt32 {
    var addr = address(kAudioDevicePropertyTransportType)
    var value: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &value)
    return value
}

func deviceName(_ id: AudioDeviceID) -> String {
    var addr = address(kAudioObjectPropertyName)
    var value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    let status = withUnsafeMutablePointer(to: &value) {
        AudioObjectGetPropertyData(id, &addr, 0, nil, &size, $0)
    }
    guard status == noErr, let name = value else { return "Unknown" }
    return name.takeRetainedValue() as String
}

func builtInMic() -> AudioDeviceID? {
    allDevices().first { transportType($0) == kAudioDeviceTransportTypeBuiltIn && hasInput($0) }
}

func currentInput() -> AudioDeviceID {
    var addr = address(kAudioHardwarePropertyDefaultInputDevice)
    var id = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &id)
    return id
}

func setInput(_ id: AudioDeviceID) -> OSStatus {
    var addr = address(kAudioHardwarePropertyDefaultInputDevice)
    var device = id
    return AudioObjectSetPropertyData(system, &addr, 0, nil,
                                      UInt32(MemoryLayout<AudioDeviceID>.size), &device)
}

func keepMacMic(_ reason: String) {
    guard enabled, let mic = builtInMic() else { return }
    let current = currentInput()
    if current == mic { return }
    let status = setInput(mic)
    if status == noErr {
        log("\(reason): switched input from \(deviceName(current)) to \(deviceName(mic))")
    } else {
        log("\(reason): could not switch input (error \(status))")
    }
}

// ---------- Menu bar icon ----------
// On:  filled shield with a mic cut out of it.
// Off: outline shield with a thin mic inside.
func shieldIcon(on: Bool) -> NSImage {
    func symbol(_ name: String, _ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: size, weight: weight))
    }
    func draw(_ image: NSImage?, centerX: CGFloat, centerY: CGFloat, _ op: NSCompositingOperation = .sourceOver) {
        guard let image else { return }
        let s = image.size
        image.draw(in: NSRect(x: centerX - s.width / 2, y: centerY - s.height / 2, width: s.width, height: s.height),
                   from: .zero, operation: op, fraction: 1)
    }
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        if on {
            draw(symbol("shield.fill", 15), centerX: 9, centerY: 9)
            draw(symbol("mic.fill", 8, .bold), centerX: 9, centerY: 9.4, .destinationOut)
        } else {
            draw(symbol("shield", 15), centerX: 9, centerY: 9)
            draw(symbol("mic", 7.5), centerX: 9, centerY: 9.4)
        }
        return true
    }
    image.isTemplate = true   // lets macOS color it for light and dark menu bars
    return image
}

final class MenuBar: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    let toggle = NSMenuItem(title: "Keep Mac mic as input", action: #selector(flip), keyEquivalent: "")
    let inputLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    override init() {
        super.init()
        toggle.target = self
        inputLine.isEnabled = false
        let sound = NSMenuItem(title: "Open Sound Settings…", action: #selector(openSound), keyEquivalent: "")
        sound.target = self
        let quit = NSMenuItem(title: "Quit Keep Mac Mic", action: #selector(quit), keyEquivalent: "q")
        quit.target = self

        menu.addItem(toggle)
        menu.addItem(inputLine)
        menu.addItem(.separator())
        menu.addItem(sound)
        menu.addItem(quit)
        menu.delegate = self
        item.menu = menu
        refresh()
    }

    func refresh() {
        toggle.state = enabled ? .on : .off
        inputLine.title = "Input now: \(deviceName(currentInput()))"
        let label = enabled ? "Keep Mac Mic is on" : "Keep Mac Mic is off"
        let image = shieldIcon(on: enabled)
        image.accessibilityDescription = label
        item.button?.image = image
        item.button?.toolTip = label
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    @objc func flip() {
        enabled.toggle()
        log(enabled ? "Turned on" : "Turned off")
        keepMacMic("turned on")
        refresh()
    }

    @objc func openSound() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func quit() {
        log("Quit from menu")
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
let menuBar = MenuBar()

// React when the input changes or a device connects/disconnects.
for selector in [kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices] {
    var addr = address(selector)
    AudioObjectAddPropertyListenerBlock(system, &addr, DispatchQueue.main) { _, _ in
        keepMacMic("change")
        // Bluetooth sometimes switches again a moment later, so check once more.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            keepMacMic("change (recheck)")
            menuBar.refresh()
        }
    }
}

// Safety net: also check every 5 seconds.
let timer = DispatchSource.makeTimerSource(queue: .main)
timer.schedule(deadline: .now() + 5, repeating: 5)
timer.setEventHandler { keepMacMic("timer") }
timer.resume()

log("Keep Mac Mic started (\(enabled ? "on" : "off"))")
keepMacMic("start")
app.run()
SWIFT

# ---------- Build ----------
echo "Building..."
swiftc -O "$APP_DIR/main.swift" -o "$BIN"

# ---------- Start at login, restart only if it crashes ----------
# (Choosing Quit from the menu keeps it closed until your next login.)
cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$BIN</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <dict>
    <key>SuccessfulExit</key>
    <false/>
  </dict>
  <key>StandardOutPath</key>
  <string>$LOG</string>
  <key>StandardErrorPath</key>
  <string>$LOG</string>
</dict>
</plist>
PLIST

stop_agent
launchctl bootstrap "$DOMAIN" "$PLIST"

echo ""
echo "Done! Keep Mac Mic is running. Look for the shield icon in your menu bar."
echo "It starts by itself when you log in."
echo "To remove it:"
echo "  curl -fsSL https://raw.githubusercontent.com/Farid18baku/keep-mac-mic/main/keep-mac-mic.sh | bash -s uninstall"
