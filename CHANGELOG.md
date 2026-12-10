# Changelog

## 1.9.1 — 2026-12-10

### Fixed

- Minimal mode: Today amount and Today token were vertically offset because the framed amount lost its text baseline. Both rows now use center alignment so the two values sit on the same line.

## 1.9.0 — 2026-12-07

First public release of the native macOS app.

### Features

- Desktop floating widget with balance, today's spend/tokens, 00–24 token chart,
  peak/off-peak countdown and status.
- Expandable detail panel: Today, Available balance, 12-week cost heatmap and
  stats (peak day + 7d/30d averages) without scrolling.
- Click any heatmap cell, Today or Peak day to open a day-detail popover with
  peak/off-peak split and model breakdown; click another day to switch.
- Minimal mode with Today amount, Today tokens and balance.
- SwiftUI UI with Liquid Glass on macOS 26+, vibrancy fallback on macOS 14–25.
- Chinese, Traditional Chinese and English UI; language-aware column widths.
- Idle pointer ripple and balance-increase effects.
- Local usage history persists beyond the platform's 31-day API window.

### Fixes

- Peak/off-peak value columns align when a period is zero.
- English labels (`Off-peak`, `Balance`, `Today`) no longer wrap or truncate.
- Popover model rows inherit the same value typography as period rows.
- Closing the detail panel clears the day popover.
- Minimal-mode values share one size and align in fixed columns.
- Time and percentage columns in the compact split align separately.
