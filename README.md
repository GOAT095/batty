# Batty

**Keep your MacBook battery healthy while plugged in.**

Batty is a lightweight, native SwiftUI menu bar and dashboard app for Apple Silicon Macs. Set a custom maximum charge limit (50%–100%) so your Mac stops charging once it hits your target and runs directly from the AC power adapter—reducing battery wear without root daemons or risky SMC writes.

## Preview

<p align="center">
  <img src="assets/screenshot.png" alt="Batty Menu Bar UI" width="380" />
</p>

## Why Batty?

Leaving a MacBook plugged in at 100% all day accelerates lithium-ion battery aging, especially when the battery stays warm. macOS's built-in Charge Limit only offers 80%–100% in 5% steps and lacks hysteresis or heat protection, while older third-party charge limiters broke on macOS 27 when Apple gated legacy SMC charge-control keys.

**Batty** works natively on **macOS 26.4+ and macOS 27+** by driving Apple's own `PowerUISmartChargeClient` firmware limit—no root helper, no SMC writes, and full persistence even when your Mac sleeps.

## Features

- **Custom Max Charge Limit (50%–100%)**: Slide to any percentage or pick a quick preset (`60%`, `75%`, `80%`, `90%`, `100%`).
- **True AC Power Bypass**: Once the limit is reached, charging stops at the firmware level and your Mac runs directly off the wall adapter.
- **Sailing Mode (Hysteresis)**: Prevents constant micro-charging by waiting until the battery naturally drops below a configurable floor (default `limit - 5%`) before charging back up.
- **Heat Protection**: Monitors AppleSMC battery temperature sensors (`TB0T`–`TB2T`, `B0AT`) and pauses charging if the battery gets too warm (default `38 °C`).
- **Hold Above Limit**: Plugging in above your cap? Batty holds your current charge on AC power instead of draining the battery down.
- **One-Click Top Up to 100%**: Need full range for a trip? Click **Charge to 100% Once** and Batty automatically restores your cap as soon as it hits 100%.
- **Live Telemetry & Dashboard**: See live battery percentage, adapter vs. system wattage, battery temperature, health %, cycle count, and a real-time power history sparkline.
- **Native & Lightweight**: Built 100% in SwiftUI + IOKit with zero third-party dependencies. Supports Launch at Login.

## Requirements

- **Mac**: Apple Silicon MacBook (M1 / M2 / M3 / M4 / M5)
- **OS**: macOS 26.4 or later (tested on macOS 27.2.1)
- **Build Tools**: Xcode Command Line Tools (`xcode-select --install`)

## Installation & Build

```bash
git clone https://github.com/goat095/batty.git
cd batty
./build.sh
cp -R build/Batty.app /Applications/
open -n /Applications/Batty.app
```

## How It Works

1. **Firmware Charge Limiting**: Batty communicates with `PowerUISmartChargeClient` (`PowerUI.framework`) to set macOS's native Manual Charge Limit (`pmset -g battlimit`). Because this is enforced by `powerd` and the system firmware, it keeps protecting your battery even during sleep.
2. **Read-Only Hardware Telemetry**: Battery percentage, adapter wattage, system load, voltage, current, and cycle count are read from `AppleSmartBattery` via `IOKit`. Battery temperature is read directly from `AppleSMC` sensors without modifying any SMC keys.

> **Tip**: Leave **System Settings → Battery → Charge Limit** untouched while Batty is running, as both control the same underlying macOS limit.

## Safety & Uninstalling

- Batty **never writes to SMC registers** and requires **no root privileges**.
- To return to default macOS charging at any time, toggle **Max Charge Limit** off (or set it to `100%`) and quit Batty.

## License

MIT
