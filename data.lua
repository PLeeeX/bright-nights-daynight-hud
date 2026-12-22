-- data.lua (Factorio 2.1 API 基準 / bright-nights-daynight-hud)
-- 昼夜サイクルはバニラ Nauvis 標準設定（1日 = 25,200 ticks = 420秒）を維持:
--   昼間（完全に明るい）    : 12,600 ticks (210秒 / 50%) -> 0.75 .. 1.00 / 0.00 .. 0.25
--   日没（暗くなる遷移）    :  5,040 ticks ( 84秒 / 20%) -> 0.25 .. 0.45
--   夜間（完全に暗い）      :  2,520 ticks ( 42秒 / 10%) -> 0.45 .. 0.55
--   日の出（明るくなる遷移）:  5,040 ticks ( 84秒 / 20%) -> 0.55 .. 0.75
--
-- 夜間の視認性改善（startup 設定連動）:
--   bright-nights-daynight-hud-night-brightness が 1〜100 の場合のみ、
--   Nauvis の夜間LUTを "identity" に変更し、control.lua 側の brightness_visual_weights で
--   設定値に応じた明るさへ調整する。0 の場合はバニラ標準の夜間LUTをそのまま維持する。

local TICKS_PER_DAY = 25200 -- 7分 (420秒 @ 60 ticks/sec)
local NIGHT_BRIGHTNESS_SETTING = "bright-nights-daynight-hud-night-brightness"
local DEFAULT_NIGHT_BRIGHTNESS = 60

local function get_night_brightness_setting()
  local entry = settings and settings.startup and settings.startup[NIGHT_BRIGHTNESS_SETTING]
  local val = entry and tonumber(entry.value)
  if not val then
    val = DEFAULT_NIGHT_BRIGHTNESS
  end
  return math.max(0, math.min(100, math.floor(val + 0.5)))
end

local night_brightness = get_night_brightness_setting()

local nauvis = data.raw["planet"] and data.raw["planet"]["nauvis"]
if nauvis then
  nauvis.surface_properties = nauvis.surface_properties or {}
  nauvis.surface_properties["day-night-cycle"] = TICKS_PER_DAY

  if night_brightness > 0 then
    nauvis.surface_render_parameters = nauvis.surface_render_parameters or {}
    nauvis.surface_render_parameters.day_night_cycle_color_lookup = {
      { 0.0, "identity" },
    }
  end
end

-- 日夜サイクル＋惑星表示HUD用のスプライト定義（64x64 PNG）
local MOD_PATH = "__bright-nights-daynight-hud__"

data:extend({
  {
    type = "sprite",
    name = "bndh-phase-day",
    filename = MOD_PATH .. "/graphics/day-phase-day.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-phase-dusk",
    filename = MOD_PATH .. "/graphics/day-phase-dusk.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-phase-night",
    filename = MOD_PATH .. "/graphics/day-phase-night.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-phase-dawn",
    filename = MOD_PATH .. "/graphics/day-phase-dawn.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  -- 惑星・サーフェスアイコン用スプライト定義（64x64 PNG・フォールバック兼用）
  {
    type = "sprite",
    name = "bndh-planet-nauvis",
    filename = MOD_PATH .. "/graphics/planet-nauvis.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-vulcanus",
    filename = MOD_PATH .. "/graphics/planet-vulcanus.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-fulgora",
    filename = MOD_PATH .. "/graphics/planet-fulgora.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-gleba",
    filename = MOD_PATH .. "/graphics/planet-gleba.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-aquilo",
    filename = MOD_PATH .. "/graphics/planet-aquilo.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-platform",
    filename = MOD_PATH .. "/graphics/planet-platform.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
  {
    type = "sprite",
    name = "bndh-planet-unknown",
    filename = MOD_PATH .. "/graphics/planet-unknown.png",
    width = 64,
    height = 64,
    flags = { "gui-icon" },
  },
})
