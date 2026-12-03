# Keep Mac Mic

Stop your Mac from switching the microphone to your Bluetooth headphones.

When you connect AirPods or other Bluetooth headphones, macOS also makes them your **microphone**. Headphone mics usually sound worse than your Mac's built-in one, and using the mic can drop the headphones into lower-quality "call" audio.

Keep Mac Mic runs quietly in the background and switches the input back to your Mac's **built-in microphone** whenever something else takes over. Your headphones stay your speakers. Only the mic is kept on the Mac.

<img src="images/menu-bar-icon.png" alt="Keep Mac Mic's shield icon in the menu bar: filled when on, outline when off" width="520">

## Features

- **Works with any headphones.** AirPods, Sony, Bose, Beats, USB headsets. It doesn't look for a device name. It always picks your Mac's built-in mic.
- **Menu bar switch.** Click the shield icon to turn it on or off. A filled shield means it's on and an outline means it's off. Your choice is remembered.
- **Fast.** It reacts as soon as the input changes, checks again a second later, and checks every 5 seconds as a backup.
- **Starts at login.** Nothing to remember.
- **Small and open.** One script you can read top to bottom. It builds the app on your own Mac, with no downloads and no network access.

## Install

Open **Terminal** and run:

```bash
curl -fsSL https://raw.githubusercontent.com/Farid18baku/keep-mac-mic/main/keep-mac-mic.sh | bash
```

Look for the shield in your menu bar.

If macOS asks you to install the **Command Line Tools**, click **Install**, wait for it to finish, then run the command again. The tools are free from Apple and are needed to build the app.

Prefer to read it first? [Download `keep-mac-mic.sh`](keep-mac-mic.sh), look it over, then run `bash keep-mac-mic.sh`.

## Use

Click the shield icon in the menu bar:

<img src="images/menu.png" alt="Keep Mac Mic's menu open in the menu bar, with 'Keep Mac mic as input' checked and 'Input now: MacBook Air Microphone' below it" width="420">

| Menu item | What it does |
|---|---|
| **Keep Mac mic as input** | Turns it on (checkmark) or off. |
| **Input now: …** | Shows the mic your Mac is using right now. |
| **Open Sound Settings…** | Opens System Settings → Sound so you can choose a mic yourself. |
| **Quit Keep Mac Mic** | Closes it until your next login. |

Want to use your headphone mic for a call? Turn Keep Mac Mic **off**, pick the headphones in Sound settings, and turn it back on afterwards.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/Farid18baku/keep-mac-mic/main/keep-mac-mic.sh | bash -s uninstall
```

This stops the app and removes all of its files.

## Good to know

- **Apps with their own mic setting.** Zoom, Google Meet, Teams, Discord and similar apps can choose a mic separately from macOS. Set them to your Mac's built-in microphone, or to "Same as System".
- **Lid closed.** On recent MacBooks the built-in mic is turned off when the lid is closed. With nothing to switch to, Keep Mac Mic does nothing.
- **Wired headsets.** A headset plugged into the headphone jack may also count as "built-in", so its mic may be kept instead.
- **Macs without a built-in mic** (Mac mini, Mac Studio, Mac Pro): it has nothing to switch to.

## Requirements

- macOS 12 Monterey or later
- Apple's Command Line Tools (the installer offers to install them)

## How it works

The script writes a small Swift program to `~/Library/Application Support/KeepMacMic/`, builds it with `swiftc`, and registers it as a login item using a LaunchAgent in `~/Library/LaunchAgents/`.

The program listens for Core Audio changes to the default input device and to the device list. When the default input isn't the built-in mic, it switches it back. A log of every switch is kept at:

```
~/Library/Application Support/KeepMacMic/log.txt
```

## License

[MIT](LICENSE)
