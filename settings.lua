-- settings.lua (Factorio 2.1 API 基準)
data:extend({
  -- 起動時設定（startup）: 夜の暗さ緩和レベル
  {
    type = "int-setting",
    name = "bright-nights-daynight-hud-night-brightness",
    setting_type = "startup",
    default_value = 60,
    minimum_value = 0,
    maximum_value = 100,
    order = "a",
  },
  -- プレイヤー別設定（runtime-per-user）: HUD表示のON/OFF
  {
    type = "bool-setting",
    name = "bright-nights-daynight-hud-visible",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "a",
  },
  -- プレイヤー別設定（runtime-per-user）: HUD配置位置
  {
    type = "string-setting",
    name = "bright-nights-daynight-hud-position",
    setting_type = "runtime-per-user",
    default_value = "bottom-right",
    allowed_values = {
      "bottom-right",
      "top-left",
      "bottom-left",
      "top-right",
    },
    order = "b",
  },
  -- プレイヤー別設定（runtime-per-user）: 表示対象惑星
  {
    type = "string-setting",
    name = "bright-nights-daynight-hud-target-planet",
    setting_type = "runtime-per-user",
    default_value = "current",
    allowed_values = {
      "current",
      "nauvis",
      "vulcanus",
      "fulgora",
      "gleba",
      "aquilo",
    },
    order = "c",
  },
  -- プレイヤー別設定（runtime-per-user）: 未解放・未到達惑星の挙動
  {
    type = "string-setting",
    name = "bright-nights-daynight-hud-unready-behavior",
    setting_type = "runtime-per-user",
    default_value = "hide",
    allowed_values = {
      "hide",
      "fallback-to-current",
    },
    order = "d",
  },
})
