# SiliconFit: Anti-Freeze Local LLM Manager for Apple Silicon

<p align="left">
  <a href="https://github.com/LookForExcuses/siliconfit/releases/latest"><img src="https://img.shields.io/badge/release-v0.1.1-F59E0B?style=flat-square&labelColor=0D1117" alt="Release v0.1.1"></a>
  <a href="https://github.com/LookForExcuses/siliconfit/releases"><img src="https://img.shields.io/github/downloads/LookForExcuses/siliconfit/total?style=flat-square&label=downloads&color=34D399&labelColor=0D1117" alt="GitHub Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-94A3B8?style=flat-square&labelColor=0D1117" alt="macOS 14+">
  <img src="https://img.shields.io/badge/arch-Apple_Silicon-94A3B8?style=flat-square&labelColor=0D1117" alt="Apple Silicon">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-64748B?style=flat-square&labelColor=0D1117" alt="MIT License"></a>
  <a href="https://t.me/aidevsecopsbot"><img src="https://img.shields.io/badge/Telegram-@aidevsecopsbot-26A5E4?style=flat-square&logo=telegram&logoColor=white&labelColor=0D1117" alt="Telegram"></a>
  <a href="https://x.com/ViceBuilder"><img src="https://img.shields.io/badge/X-@ViceBuilder-F8FAFC?style=flat-square&logo=x&logoColor=white&labelColor=0D1117" alt="X @ViceBuilder"></a>
  <a href="https://www.youtube.com/@SynapseAIBlog"><img src="https://img.shields.io/badge/YouTube-SYNAPSE-FF0000?style=flat-square&logo=youtube&logoColor=white&labelColor=0D1117" alt="YouTube"></a>
  <a href="https://www.instagram.com/synapsai_dev/"><img src="https://img.shields.io/badge/Instagram-@synapsai__dev-E4405F?style=flat-square&logo=instagram&logoColor=white&labelColor=0D1117" alt="Instagram"></a>
</p>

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
