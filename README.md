# Bright Nights & Day/Night HUD

A lightweight Quality-of-Life mod for **Factorio 2.1** (works with both vanilla and **Space Age**) that lets you customize visual night brightness and adds a compact 2-icon HUD showing the current day/night phase and monitored planet.

## Features

- **Customizable Night Brightness (`startup` setting, `0`–`100%`, default `60%`)**
  - Softens visual darkness on Nauvis so belts, inserters, and terrain stay easy to read at night while keeping a subtle moonlit atmosphere.
  - Set `0` for exact vanilla night darkness, `60` for a comfortable moonlit night, or `100` for full daylight visibility.
  - **100% visual only**: solar panel output, accumulator math, lamps, and day/night cycle length (`25,200` ticks / 7 minutes on Nauvis) remain completely vanilla.
- **Compact 2-Icon Day/Night & Planet HUD**
  - Displays crisp custom PNG icons for all 4 phases (**Day**, **Dusk**, **Night**, **Dawn**) side by side with the monitored planet/surface icon (uses official Space Age planet sprites when available, with bundled fallback icons for space platforms and custom surfaces).
  - Hovering shows the target planet, current phase, `daytime` (`0.00`–`1.00`), and tracking mode.
  - Updated once per second (`on_nth_tick(60)`) with change detection, and skipped completely when hidden.
- **Flexible Per-User Runtime Settings (applied immediately, no reload required)**
  - **Show Day/Night HUD** (`true` / `false`, default `true`)
  - **HUD Position** (`bottom-right` default, `top-left`, `bottom-left`, `top-right`) — automatically adapts to display resolution and UI scale.
  - **Target Planet** (`current` default, `nauvis`, `vulcanus`, `fulgora`, `gleba`, `aquilo`)
  - **Locked / Unavailable Planet Behavior** (`hide` default, or `fallback-to-current`) — safely handles Space Age planets that are not yet researched/visited, as well as non-Space-Age saves.
- **Languages**: English (`en`) and Japanese (`ja`).

---

# 日本語概要

**Factorio 2.1**（バニラ・**Space Age** 両対応）向けの軽量 QoL MOD です。夜間の見づらさを好みに合わせて緩和しつつ、現在の日夜サイクル（昼間・日没・夜間・日の出）と対象惑星をコンパクトな 2 連アイコン HUD で表示します。

## 主な機能

- **夜間の明るさカスタマイズ（起動時設定 `0`〜`100%`・デフォルト `60%`）**
  - `0` でバニラ標準の暗さ、`60` でうす暗い月明かり程度、`100` で昼と同等の明るさに調整可能。
  - **見た目のみの変更**のため、太陽光発電・蓄電池・ランプ・昼夜サイクル長（バニラ 25,200 tick / 7分）には一切影響しません。
- **日夜サイクル＋惑星の 2 連アイコン HUD**
  - 絵文字を使わない専用 PNG アイコンで「昼間・日没・夜間・日の出」と対象惑星を表示。ホバーで惑星名・状態・`daytime`（`0.00`〜`1.00`）・表示モードを確認できます。
  - `on_nth_tick(60)` による 1 秒間隔の差分更新で低負荷（非表示設定時は更新処理も完全スキップ）。
- **ゲーム中に即時反映できるプレイヤー別設定**
  - HUD 表示 ON/OFF（デフォルト ON）
  - 4 隅密着配置（デフォルト右下／左上／左下／右上、解像度・UI スケール自動追従）
  - 対象惑星の自動追従／固定（Nauvis・Vulcanus・Fulgora・Gleba・Aquilo）
  - 未研究・未到達惑星（または Space Age 未導入）時の安全ガード（非表示待機／現在地フォールバック）

## License

MIT License — see [LICENSE](LICENSE).
