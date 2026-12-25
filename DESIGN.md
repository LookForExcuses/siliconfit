# SiliconFit Design Direction

Reading this as: Native macOS Apple Silicon memory monitor and local LLM launcher for developers, in a high-contrast obsidian instrument style, dial ENERGY 2 / RHYTHM 2 / MOTION 2.

## Dial Settings
- **ENERGY 2 (Balanced)**: Confident native macOS precision instrument with clear focal hierarchy, crisp 1px hairlines, and tactile press physics without marketing decoration or glow clutter.
- **RHYTHM 2 (Consistent with intentional breaks)**: Live Memory Budget focal bar at top, one highlighted Top Match summary strip when a model fits comfortably, and flat hairline-separated rows below (removing nested box grids and pill spam).
- **MOTION 2 (Transitions and purposeful choreography)**: Interruptible SwiftUI springs (`0.16s` micro, `0.30s` snappy, `0.38s` smooth), `numericText()` transitions on live RAM/swap/context readouts, and one-shot row entry choreography respecting macOS Reduce Motion.

## Palette, Contrast & Surfaces (WCAG AA Checked)
- **Core Neutrals**: Obsidian canvas (`#0D0E12`), instrument surface (`#14161C`), elevated input (`#1A1D25`), hairline divider (`white 8%`), high-contrast secondary text (`white 68%`, > 8:1 on `#14161C`).
- **Deliberate Accent**: Warm Amber (`#F5A623`) reserved for active navigation indicator, Top Match emphasis, and primary CTAs (using `#0D0E12` dark text on `#F5A623` solid buttons to maintain > 8:1 contrast).
- **Semantic Fit Signals**: Emerald (`#2ECC71`) for safe fit / low pressure; Amber (`#F5A623`) for tight fit / warning; Coral (`#EB5757`) for exceeding safe RAM / critical pressure.

## Anti-Slop Constraints Enforced
- Flat hierarchy: eliminate nested bordered cards and multi-badge pill clusters; convey model specs (`8B · 4-bit · MLX · Uncensored`) typographically with one semantic fit signal per row.
- Single deliberate shell: custom high-contrast sidebar with explicit section grouping and active shape marker, custom obsidian search field with working clear control.
- Zero em dashes, zero decorative emojis, zero invented metrics.
