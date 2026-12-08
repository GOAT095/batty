# Batty

Native macOS SwiftUI menu bar & dashboard app for Apple Silicon Macs to cap battery charging while plugged in and run directly from the AC power adapter once the limit is reached.

## Features

- **Max Charge Limit (50%–100%)**: Uses macOS's native `PowerUISmartChargeClient` (`powerd` firmware charge limit) so your Mac stops charging at your chosen percentage and draws power directly from the AC adapter — even during sleep, and compatible with macOS 27+.
- **Sailing Mode (Hysteresis)**: Prevents micro-charging cycles by only recharging once the battery drops below your configured buffer (default `limit - 5%`).
- **Heat Protection**: Reads AppleSMC battery temperature sensors (`TB0T`–`TB2T`, `B0AT`) and pauses charging when the battery exceeds your temperature threshold (default `38 °C`).
- **Hold Above Limit**: If you plug in above your target limit, Batty holds the current level on AC power instead of unnecessarily draining the battery.
- **One-Click Top Up to 100%**: Temporarily bypasses the limit for travel and automatically restores protection once 100% is reached.
- **Live Telemetry & Dashboard**: Circular battery/limit gauge, adapter vs. system wattage (`AppleSmartBattery` `PowerTelemetryData`), battery health & cycle count, and a live power history sparkline.

## Build & Run

```bash
./build.sh
open build/Batty.app
```

Requirements: Apple Silicon Mac, macOS 14+ (native firmware charge limit requires macOS 26.4+), Xcode Command Line Tools.
# batty
