# SiliconFit: Anti-Freeze Local LLM Manager for Apple Silicon

Native macOS SwiftUI + Menu Bar + CLI utility that measures **real free Unified Memory**, macOS Metal `iogpu.wired_limit_mb` caps, and KV-cache memory growth before downloading or launching open-weight LLMs (including **Apple MLX**, **GGUF**, **Ollama**, and **Uncensored / Abliterated** models).

## Why SiliconFit?
Most local AI tools only check total system RAM (`16 GB` or `18 GB`), which causes macOS to spill into SSD swap and freeze the UI when a browser, IDE, or large context window is active. SiliconFit prevents swap thrashing:
- Reads live Mach VM wired/active/reclaimable memory, swap usage, and Metal `recommendedMaxWorkingSetSize`.
- Calculates exact **Weights + KV Cache (FP16 / Q8 / Q4) + macOS safety reserve** before launching.
- Searches **Hugging Face Hub live** (`siliconfit search` or inside the macOS app) and immediately computes memory fit and safe context ceilings for any MLX or GGUF model.
- Streams real download progress via Ollama `/api/pull` or `mlx_lm.server`, caps `num_ctx`, and auto-stops runaway loads on critical memory pressure.

## Quick Start

```bash
# Run unit tests (CommandLineTools Swift Testing)
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing

# Check live Apple Silicon RAM, Metal limits & swap
swift run siliconfit check

# Recommend calibrated models for your current free memory
swift run siliconfit recommend
swift run siliconfit recommend --uncensored

# Search Hugging Face Hub live and rank models against your free RAM
swift run siliconfit search dolphin --uncensored
swift run siliconfit search qwen2.5

# Build standalone SiliconFit.app bundle
./scripts/build_app.sh
open dist/SiliconFit.app
```

## Releases & Community
- Prebuilt macOS app (`SiliconFit.app`) + `siliconfit` CLI: [GitHub Releases](https://github.com/LookForExcuses/siliconfit/releases)
- Telegram channel & presets bot: [t.me/aidevsecopsbot](https://t.me/aidevsecopsbot)
- X (Twitter): [x.com/ViceBuilder](https://x.com/ViceBuilder)
