-- control.lua (Factorio 2.1 API 基準 / bright-nights-daynight-hud)
-- バニラ Nauvis 標準サイクル（25,200 ticks = 420秒）
--   昼間  : 12,600 ticks (210秒 / 50%) -> 0.75 .. 1.00 / 0.00 .. 0.25
--   日没  :  5,040 ticks ( 84秒 / 20%) -> 0.25 .. 0.45
--   夜間  :  2,520 ticks ( 42秒 / 10%) -> 0.45 .. 0.55
--   日の出:  5,040 ticks ( 84秒 / 20%) -> 0.55 .. 0.75
local TICKS_PER_DAY = 25200
local DAYTIME_PARAMETERS = {
  dusk = 0.25,
  evening = 0.45,
  morning = 0.55,
  dawn = 0.75,
}

-- =========================================================
-- MOD設定名・デフォルト値
-- =========================================================
local NIGHT_BRIGHTNESS_SETTING = "bright-nights-daynight-hud-night-brightness"
local HUD_VISIBLE_SETTING = "bright-nights-daynight-hud-visible"
local HUD_POSITION_SETTING = "bright-nights-daynight-hud-position"
local TARGET_PLANET_SETTING = "bright-nights-daynight-hud-target-planet"
local UNREADY_BEHAVIOR_SETTING = "bright-nights-daynight-hud-unready-behavior"

local DEFAULT_NIGHT_BRIGHTNESS = 60
local DEFAULT_HUD_VISIBLE = true
local DEFAULT_HUD_POSITION = "bottom-right"
local DEFAULT_TARGET_PLANET = "current"
local DEFAULT_UNREADY_BEHAVIOR = "hide"

-- 夜の明るさ緩和を適用するサーフェス
local TARGET_NIGHT_SURFACES = {
  nauvis = true,
}

-- =========================================================
-- 日夜サイクル＋惑星表示HUDの設定（4位置の微調整はここを変更）
-- =========================================================
local HUD_FRAME_NAME = "bndh_day_phase_hud"
local HUD_FLOW_NAME = "bndh_day_phase_flow"
local HUD_PHASE_BUTTON_NAME = "bndh_day_phase_button"
local HUD_PLANET_BUTTON_NAME = "bndh_day_planet_button"

local VALID_TARGET_PLANETS = {
  current = true,
  nauvis = true,
  vulcanus = true,
  fulgora = true,
  gleba = true,
  aquilo = true,
}

local VALID_UNREADY_BEHAVIORS = {
  hide = true,
  ["fallback-to-current"] = true,
}

-- HUD要素の論理サイズ（2連アイコン: 40px + 間隔2px + 40px = 82x40 / display_scale = 1.0 基準）
local HUD_BUTTON_SIZE = 40
local HUD_ICON_SPACING = 2
local HUD_FALLBACK_SIZE = {
  width = (HUD_BUTTON_SIZE * 2) + HUD_ICON_SPACING,
  height = HUD_BUTTON_SIZE,
}

-- 中央下部ツールバー（クイックバー＋ショートカットバー）の干渉回避判定用（論理px）
local BOTTOM_BAR_HALF_WIDTH = 470
local BOTTOM_BAR_HEIGHT = 100

-- 4位置ごとの基準高さおよび微調整オフセット（すべて論理px / display_scale = 1.0 基準）
-- dx: 右方向が正(+)、左方向が負(-)
-- dy: 下方向が正(+)、上方向が負(-)
local HUD_POSITION_CONFIG = {
  ["bottom-right"] = {
    -- 画面右下隅に密着（x = screen_w - hud_w, y = screen_h - hud_h）
    dx = 0,
    dy = 0,
  },
  ["top-left"] = {
    -- 画面左上隅に密着（x = 0, y = 0）
    dx = 0,
    dy = 0,
  },
  ["bottom-left"] = {
    -- 画面左端密着（x = 0）、左下HUD（武装・装備パネル）の直上に隣接
    adjacent_hud_height = 104,
    dx = 0,
    dy = 0,
  },
  ["top-right"] = {
    -- 画面右端密着（x = screen_w - hud_w）、右上HUD（ボタン群＋研究バー＋ミニマップ）の直下に隣接
    adjacent_hud_height = 340,
    dx = 0,
    dy = 0,
  },
}

-- 4状態の定義（絵文字不使用・PNGスプライト名とロケールキー）
local PHASE_INFO = {
  day = {
    sprite = "bndh-phase-day",
    label_key = "bndh.phase-day",
  },
  dusk = {
    sprite = "bndh-phase-dusk",
    label_key = "bndh.phase-dusk",
  },
  night = {
    sprite = "bndh-phase-night",
    label_key = "bndh.phase-night",
  },
  dawn = {
    sprite = "bndh-phase-dawn",
    label_key = "bndh.phase-dawn",
  },
}

-- 惑星表示名・発見研究名・同梱フォールバックスプライト定義
local PLANET_DISPLAY_NAMES = {
  nauvis = "Nauvis",
  vulcanus = "Vulcanus",
  fulgora = "Fulgora",
  gleba = "Gleba",
  aquilo = "Aquilo",
}

local PLANET_DISCOVERY_TECH = {
  vulcanus = "planet-discovery-vulcanus",
  fulgora = "planet-discovery-fulgora",
  gleba = "planet-discovery-gleba",
  aquilo = "planet-discovery-aquilo",
}

local PLANET_FALLBACK_SPRITES = {
  nauvis = "bndh-planet-nauvis",
  vulcanus = "bndh-planet-vulcanus",
  fulgora = "bndh-planet-fulgora",
  gleba = "bndh-planet-gleba",
  aquilo = "bndh-planet-aquilo",
}

local PLATFORM_FALLBACK_SPRITE = "bndh-planet-platform"
local UNKNOWN_PLANET_SPRITE = "bndh-planet-unknown"

-- =========================================================
-- 夜間の明るさ計算（startup 設定連動）
-- =========================================================
local function get_night_brightness_setting()
  local entry = settings and settings.startup and settings.startup[NIGHT_BRIGHTNESS_SETTING]
  local val = entry and tonumber(entry.value)
  if not val then
    val = DEFAULT_NIGHT_BRIGHTNESS
  end
  return math.max(0, math.min(100, math.floor(val + 0.5)))
end

-- 0: バニラ標準 ({0, 0, 0} / data.lua 側の LUT 上書きなし)
-- 1〜100: brightness_visual_weights を算出（60 で従来の {r=0.50, g=0.46, b=0.38} に一致、100 で昼と同等）
local function compute_night_visual_weights(brightness_percent)
  if brightness_percent <= 0 then
    return { r = 0, g = 0, b = 0 }
  end

  local level = math.max(0.01, math.min(1.0, brightness_percent / 100))
  local base_w = (1.0 - level) / 0.85
  return {
    r = base_w * 1.06,
    g = base_w * 0.98,
    b = base_w * 0.81,
  }
end

local function apply_day_night_settings(surface)
  if not (surface and surface.valid and TARGET_NIGHT_SURFACES[surface.name]) then
    return
  end

  local brightness_percent = get_night_brightness_setting()
  surface.ticks_per_day = TICKS_PER_DAY
  surface.daytime_parameters = DAYTIME_PARAMETERS
  surface.brightness_visual_weights = compute_night_visual_weights(brightness_percent)
end

local function apply_to_all_target_surfaces()
  for name in pairs(TARGET_NIGHT_SURFACES) do
    local surface = game.surfaces[name]
    if surface then
      apply_day_night_settings(surface)
    end
  end
end

-- =========================================================
-- プレイヤー別設定取得・スプライト安全解決・惑星解放判定
-- =========================================================
local function is_hud_enabled_for_player(player)
  if player and player.valid then
    local player_settings = settings.get_player_settings(player)
    local entry = player_settings and player_settings[HUD_VISIBLE_SETTING]
    if entry and type(entry.value) == "boolean" then
      return entry.value
    end
  end
  return DEFAULT_HUD_VISIBLE
end

local function get_player_setting_value(player, setting_name, default_value, valid_map)
  if player and player.valid then
    local player_settings = settings.get_player_settings(player)
    local entry = player_settings and player_settings[setting_name]
    if entry and valid_map[entry.value] then
      return entry.value
    end
  end
  return default_value
end

local function get_player_hud_position(player)
  return get_player_setting_value(player, HUD_POSITION_SETTING, DEFAULT_HUD_POSITION, HUD_POSITION_CONFIG)
end

local function get_player_target_planet(player)
  return get_player_setting_value(player, TARGET_PLANET_SETTING, DEFAULT_TARGET_PLANET, VALID_TARGET_PLANETS)
end

local function get_player_unready_behavior(player)
  return get_player_setting_value(player, UNREADY_BEHAVIOR_SETTING, DEFAULT_UNREADY_BEHAVIOR, VALID_UNREADY_BEHAVIORS)
end

local function is_valid_sprite(path)
  return type(path) == "string" and helpers and helpers.is_valid_sprite_path(path)
end

local function resolve_phase_sprite(phase)
  local info = PHASE_INFO[phase] or PHASE_INFO.day
  if is_valid_sprite(info.sprite) then
    return info.sprite
  end
  return ""
end

local function resolve_planet_sprite(surface)
  if surface and surface.valid then
    if surface.platform and surface.platform.valid then
      if is_valid_sprite(PLATFORM_FALLBACK_SPRITE) then
        return PLATFORM_FALLBACK_SPRITE
      end
    else
      local planet_name = (surface.planet and surface.planet.valid and surface.planet.name) or surface.name
      if type(planet_name) == "string" then
        -- 1. バニラ / Space Age 公式の space-location / planet スプライトを優先使用
        local space_loc_sprite = "space-location/" .. planet_name
        if is_valid_sprite(space_loc_sprite) then
          return space_loc_sprite
        end
        local planet_sprite = "planet/" .. planet_name
        if is_valid_sprite(planet_sprite) then
          return planet_sprite
        end
        -- 2. 同梱の惑星PNGスプライトへフォールバック
        local fallback_sprite = PLANET_FALLBACK_SPRITES[planet_name]
        if fallback_sprite and is_valid_sprite(fallback_sprite) then
          return fallback_sprite
        end
      end
    end
  end

  if is_valid_sprite(UNKNOWN_PLANET_SPRITE) then
    return UNKNOWN_PLANET_SPRITE
  end
  return ""
end

local function get_surface_display_name(surface)
  if not (surface and surface.valid) then
    return { "bndh.surface-unknown" }
  end
  if surface.platform and surface.platform.valid then
    return { "bndh.surface-platform", surface.platform.name or surface.name }
  end
  local planet_name = (surface.planet and surface.planet.valid and surface.planet.name) or surface.name
  return PLANET_DISPLAY_NAMES[planet_name] or planet_name
end

local function is_planet_unlocked_for_force(force, planet_name)
  if planet_name == "nauvis" then
    return true
  end
  if not (force and force.valid) then
    return false
  end

  -- Space Age 未導入など、惑星プロトタイプ自体が存在しない場合は即 false
  local planet = game.planets and game.planets[planet_name]
  if not planet then
    return false
  end

  -- Factorio 2.0/2.1 標準の space-location 解放状態を確認
  if prototypes and prototypes.space_location and prototypes.space_location[planet_name] then
    if force.is_space_location_unlocked(planet_name) then
      return true
    end
  end

  -- 補助判定: 発見テクノロジーの完了状態を確認
  local tech_name = PLANET_DISCOVERY_TECH[planet_name]
  if tech_name and force.technologies then
    local tech = force.technologies[tech_name]
    if tech and tech.valid and tech.researched then
      return true
    end
  end

  return false
end

local function resolve_target_surface(player)
  local target_key = get_player_target_planet(player)
  if target_key == "current" then
    local current = player.surface
    if current and current.valid then
      return current, { mode = "current", target_key = "current" }
    end
    return nil, { mode = "hidden", target_key = "current", reason_key = "bndh.reason-surface-invalid" }
  end

  local planet = game.planets and game.planets[target_key]
  local unlocked = is_planet_unlocked_for_force(player.force, target_key)
  local target_surface = (planet and planet.surface) or game.surfaces[target_key]

  if unlocked and target_surface and target_surface.valid then
    return target_surface, { mode = "fixed", target_key = target_key }
  end

  local reason_key
  if not planet then
    reason_key = "bndh.reason-no-planet"
  elseif not unlocked then
    reason_key = "bndh.reason-unresearched"
  else
    reason_key = "bndh.reason-unvisited"
  end

  local behavior = get_player_unready_behavior(player)
  if behavior == "fallback-to-current" then
    local current = player.surface
    if current and current.valid then
      return current, { mode = "fallback", target_key = target_key, reason_key = reason_key }
    end
  end

  return nil, { mode = "hidden", target_key = target_key, reason_key = reason_key }
end

-- =========================================================
-- 日夜サイクル＋惑星HUDのロジック
-- =========================================================
local function get_hud_state(player_index)
  storage.hud_state = storage.hud_state or {}
  local state = storage.hud_state[player_index]
  if not state then
    state = {}
    storage.hud_state[player_index] = state
  end
  return state
end

local function destroy_player_hud(player)
  if not (player and player.valid) then
    return
  end

  local frame = player.gui.screen[HUD_FRAME_NAME]
  if frame and frame.valid then
    frame.destroy()
  end

  if storage.hud_state then
    storage.hud_state[player.index] = nil
  end
end

local function get_day_phase(surface)
  if surface.always_day then
    return "day"
  end

  local t = surface.daytime
  if t >= surface.dusk and t < surface.evening then
    return "dusk"
  elseif t >= surface.evening and t < surface.morning then
    return "night"
  elseif t >= surface.morning and t < surface.dawn then
    return "dawn"
  else
    return "day"
  end
end

local function get_style_logical_dimension(style, axis)
  if not style then
    return nil
  end
  local min_val = style["minimal_" .. axis]
  if min_val and min_val > 0 then
    return min_val
  end
  local nat_val = style["natural_" .. axis]
  if nat_val and nat_val > 0 then
    return nat_val
  end
  return nil
end

local function get_hud_pixel_size(frame, scale)
  local logical_w = nil
  local logical_h = nil

  if frame and frame.valid then
    local fstyle = frame.style
    local pad_x = (fstyle.left_padding or 0) + (fstyle.right_padding or 0)
    local pad_y = (fstyle.top_padding or 0) + (fstyle.bottom_padding or 0)

    local flow = frame[HUD_FLOW_NAME]
    if flow and flow.valid then
      local children = flow.children
      local count = #children
      if count > 0 then
        local sum_w = 0
        local max_h = 0
        local valid_children = 0
        for _, child in ipairs(children) do
          if child and child.valid and child.visible then
            local cw = get_style_logical_dimension(child.style, "width") or HUD_BUTTON_SIZE
            local ch = get_style_logical_dimension(child.style, "height") or HUD_BUTTON_SIZE
            sum_w = sum_w + cw
            if ch > max_h then
              max_h = ch
            end
            valid_children = valid_children + 1
          end
        end
        if valid_children > 0 then
          local spacing = flow.style.horizontal_spacing or HUD_ICON_SPACING
          logical_w = sum_w + ((valid_children - 1) * spacing) + pad_x
          logical_h = max_h + pad_y
        end
      end
    end

    local fw = get_style_logical_dimension(fstyle, "width")
    local fh = get_style_logical_dimension(fstyle, "height")
    if fw and (not logical_w or fw > logical_w) then
      logical_w = fw
    end
    if fh and (not logical_h or fh > logical_h) then
      logical_h = fh
    end
  end

  logical_w = logical_w or HUD_FALLBACK_SIZE.width
  logical_h = logical_h or HUD_FALLBACK_SIZE.height

  return math.floor(logical_w * scale + 0.5), math.floor(logical_h * scale + 0.5)
end

local function position_player_hud(player, frame)
  if not (player and player.valid and frame and frame.valid) then
    return
  end

  local pos_key = get_player_hud_position(player)
  local cfg = HUD_POSITION_CONFIG[pos_key] or HUD_POSITION_CONFIG[DEFAULT_HUD_POSITION]

  local res = player.display_resolution
  local screen_w = res.width
  local screen_h = res.height
  local scale = player.display_scale or 1.0
  local hud_w, hud_h = get_hud_pixel_size(frame, scale)

  local x = 0
  local y = 0

  if pos_key == "top-left" then
    x = 0
    y = 0
  elseif pos_key == "bottom-left" then
    local bottom_left_h = math.floor((cfg.adjacent_hud_height or 104) * scale + 0.5)
    x = 0
    y = screen_h - bottom_left_h - hud_h
  elseif pos_key == "top-right" then
    local top_right_h = math.floor((cfg.adjacent_hud_height or 340) * scale + 0.5)
    x = screen_w - hud_w
    y = top_right_h
  else
    -- bottom-right（デフォルト）：画面右下隅に密着
    x = screen_w - hud_w
    y = screen_h - hud_h

    -- 低解像度・高UIスケールで下部クイックバー右端と干渉する場合のみ上方向へ自動回避
    local bottom_bar_right_edge = (screen_w / 2) + (BOTTOM_BAR_HALF_WIDTH * scale)
    if x < bottom_bar_right_edge then
      y = screen_h - math.floor(BOTTOM_BAR_HEIGHT * scale + 0.5) - hud_h
    end
  end

  -- 各位置の微調整オフセット（dx, dy）を加算
  x = x + math.floor((cfg.dx or 0) * scale + 0.5)
  y = y + math.floor((cfg.dy or 0) * scale + 0.5)

  -- 画面外に見切れないよう上限・下限クランプ
  local max_x = math.max(0, screen_w - hud_w)
  local max_y = math.max(0, screen_h - hud_h)
  x = math.max(0, math.min(x, max_x))
  y = math.max(0, math.min(y, max_y))

  frame.location = { x = x, y = y }
end

local function apply_compact_hud_styles(frame, flow, phase_button, planet_button)
  frame.style.top_padding = 0
  frame.style.bottom_padding = 0
  frame.style.left_padding = 0
  frame.style.right_padding = 0
  frame.style.top_margin = 0
  frame.style.bottom_margin = 0
  frame.style.left_margin = 0
  frame.style.right_margin = 0

  flow.style.horizontal_spacing = HUD_ICON_SPACING
  flow.style.top_padding = 0
  flow.style.bottom_padding = 0
  flow.style.left_padding = 0
  flow.style.right_padding = 0
  flow.style.top_margin = 0
  flow.style.bottom_margin = 0
  flow.style.left_margin = 0
  flow.style.right_margin = 0

  for _, btn in ipairs({ phase_button, planet_button }) do
    btn.style.width = HUD_BUTTON_SIZE
    btn.style.height = HUD_BUTTON_SIZE
    btn.style.top_margin = 0
    btn.style.bottom_margin = 0
    btn.style.left_margin = 0
    btn.style.right_margin = 0
  end
end

local function ensure_player_hud(player)
  if not (player and player.valid) then
    return nil, nil, nil, false
  end

  local screen = player.gui.screen
  local frame = screen[HUD_FRAME_NAME]
  if frame and frame.valid then
    local flow = frame[HUD_FLOW_NAME]
    local phase_btn = flow and flow.valid and flow[HUD_PHASE_BUTTON_NAME]
    local planet_btn = flow and flow.valid and flow[HUD_PLANET_BUTTON_NAME]
    if flow and flow.valid and phase_btn and phase_btn.valid and planet_btn and planet_btn.valid then
      apply_compact_hud_styles(frame, flow, phase_btn, planet_btn)
      return frame, phase_btn, planet_btn, false
    end
    frame.destroy()
  end

  frame = screen.add({
    type = "frame",
    name = HUD_FRAME_NAME,
    direction = "horizontal",
  })

  local flow = frame.add({
    type = "flow",
    name = HUD_FLOW_NAME,
    direction = "horizontal",
  })

  local phase_btn = flow.add({
    type = "sprite-button",
    name = HUD_PHASE_BUTTON_NAME,
    style = "slot_button",
    sprite = resolve_phase_sprite("day"),
  })

  local planet_btn = flow.add({
    type = "sprite-button",
    name = HUD_PLANET_BUTTON_NAME,
    style = "slot_button",
    sprite = resolve_planet_sprite(player.surface),
  })

  apply_compact_hud_styles(frame, flow, phase_btn, planet_btn)
  position_player_hud(player, frame)

  storage.hud_state = storage.hud_state or {}
  storage.hud_state[player.index] = {}

  return frame, phase_btn, planet_btn, true
end

local function build_hud_tooltip(surface, phase, daytime_str, mode_info)
  local info = PHASE_INFO[phase] or PHASE_INFO.day
  local phase_label = { info.label_key }
  if surface.always_day then
    phase_label = { "bndh.phase-always-day", phase_label }
  end
  local surface_display = get_surface_display_name(surface)

  local mode_line
  if mode_info.mode == "fixed" then
    local fixed_name = PLANET_DISPLAY_NAMES[mode_info.target_key] or mode_info.target_key
    mode_line = { "bndh.mode-fixed", fixed_name }
  elseif mode_info.mode == "fallback" then
    local fixed_name = PLANET_DISPLAY_NAMES[mode_info.target_key] or mode_info.target_key
    local reason_label = { mode_info.reason_key or "bndh.reason-unavailable" }
    mode_line = { "bndh.mode-fallback", fixed_name, reason_label }
  else
    mode_line = { "bndh.mode-current" }
  end

  return {
    "bndh.tooltip",
    surface_display,
    phase_label,
    daytime_str,
    mode_line,
  }
end

local function update_player_hud(player, force)
  if not (player and player.valid) then
    return
  end

  -- HUD表示設定が OFF の場合は即座に破棄して以降の処理をスキップ
  if not is_hud_enabled_for_player(player) then
    destroy_player_hud(player)
    return
  end

  local frame, phase_btn, planet_btn, was_created = ensure_player_hud(player)
  if not (frame and frame.valid and phase_btn and phase_btn.valid and planet_btn and planet_btn.valid) then
    return
  end

  local force_refresh = force or was_created
  local state = get_hud_state(player.index)
  local surface, mode_info = resolve_target_surface(player)

  if not (surface and surface.valid) then
    if force_refresh or state.visible ~= false or frame.visible then
      frame.visible = false
      state.visible = false
      state.mode = mode_info.mode
      state.target_key = mode_info.target_key
    end
    return
  end

  local became_visible = (state.visible == false) or (not frame.visible)
  if force_refresh or became_visible then
    frame.visible = true
    state.visible = true
    position_player_hud(player, frame)
  end

  local phase = get_day_phase(surface)
  local daytime_str = string.format("%.2f", surface.daytime)
  local always_day = surface.always_day
  local surface_name = surface.name
  local platform_name = (surface.platform and surface.platform.valid and surface.platform.name) or ""
  local planet_sprite = resolve_planet_sprite(surface)

  local phase_changed = force_refresh or became_visible or (state.phase ~= phase)
  local planet_sprite_changed = force_refresh or became_visible or (state.planet_sprite ~= planet_sprite)
  local tooltip_changed = phase_changed
    or planet_sprite_changed
    or (state.daytime_str ~= daytime_str)
    or (state.surface_name ~= surface_name)
    or (state.platform_name ~= platform_name)
    or (state.always_day ~= always_day)
    or (state.mode ~= mode_info.mode)
    or (state.target_key ~= mode_info.target_key)
    or (state.reason_key ~= mode_info.reason_key)

  if phase_changed then
    phase_btn.sprite = resolve_phase_sprite(phase)
    state.phase = phase
  end

  if planet_sprite_changed then
    planet_btn.sprite = planet_sprite
    state.planet_sprite = planet_sprite
  end

  if tooltip_changed then
    local tip = build_hud_tooltip(surface, phase, daytime_str, mode_info)
    phase_btn.tooltip = tip
    planet_btn.tooltip = tip
    state.daytime_str = daytime_str
    state.surface_name = surface_name
    state.platform_name = platform_name
    state.always_day = always_day
    state.mode = mode_info.mode
    state.target_key = mode_info.target_key
    state.reason_key = mode_info.reason_key
  end
end

local function refresh_player_hud(player)
  if not (player and player.valid) then
    return
  end
  update_player_hud(player, true)
end

local function refresh_all_players_hud()
  for _, player in pairs(game.players) do
    refresh_player_hud(player)
  end
end

-- =========================================================
-- イベント登録
-- =========================================================
script.on_init(function()
  storage.ping_count = storage.ping_count or 0
  storage.hud_state = storage.hud_state or {}
  apply_to_all_target_surfaces()
  refresh_all_players_hud()
end)

script.on_configuration_changed(function()
  storage.ping_count = storage.ping_count or 0
  storage.hud_state = storage.hud_state or {}
  apply_to_all_target_surfaces()
  refresh_all_players_hud()
end)

script.on_event(defines.events.on_surface_created, function(event)
  local surface = game.get_surface(event.surface_index)
  apply_day_night_settings(surface)
  for _, player in pairs(game.connected_players) do
    if is_hud_enabled_for_player(player) then
      update_player_hud(player, true)
    end
  end
end)

script.on_event(defines.events.on_surface_deleted, function()
  for _, player in pairs(game.connected_players) do
    if is_hud_enabled_for_player(player) then
      update_player_hud(player, true)
    end
  end
end)

script.on_event(defines.events.on_research_finished, function(event)
  local research = event.research
  local force = research and research.valid and research.force
  if force and force.valid then
    for _, player in pairs(force.players) do
      if player and player.valid and player.connected and is_hud_enabled_for_player(player) then
        update_player_hud(player, true)
      end
    end
  end
end)

script.on_event(defines.events.on_player_created, function(event)
  local player = game.get_player(event.player_index)
  refresh_player_hud(player)
end)

script.on_event(defines.events.on_player_joined_game, function(event)
  local player = game.get_player(event.player_index)
  refresh_player_hud(player)
end)

script.on_event(defines.events.on_player_changed_surface, function(event)
  local player = game.get_player(event.player_index)
  if player and is_hud_enabled_for_player(player) then
    update_player_hud(player, true)
  end
end)

local function on_display_changed(event)
  local player = game.get_player(event.player_index)
  if player and is_hud_enabled_for_player(player) then
    refresh_player_hud(player)
  end
end

script.on_event(defines.events.on_player_display_resolution_changed, on_display_changed)
script.on_event(defines.events.on_player_display_scale_changed, on_display_changed)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  if event.setting_type ~= "runtime-per-user" then
    return
  end
  if event.setting ~= HUD_VISIBLE_SETTING
    and event.setting ~= HUD_POSITION_SETTING
    and event.setting ~= TARGET_PLANET_SETTING
    and event.setting ~= UNREADY_BEHAVIOR_SETTING
  then
    return
  end

  if event.player_index then
    local player = game.get_player(event.player_index)
    refresh_player_hud(player)
  else
    refresh_all_players_hud()
  end
end)

script.on_event(defines.events.on_player_removed, function(event)
  if storage.hud_state then
    storage.hud_state[event.player_index] = nil
  end
end)

-- 毎秒（60 tickごと）に日夜状態を確認し、HUD有効かつ変化時のみUIを更新
script.on_nth_tick(60, function()
  for _, player in pairs(game.connected_players) do
    if is_hud_enabled_for_player(player) then
      update_player_hud(player, false)
    end
  end
end)

-- =========================================================
-- 動作確認コマンド
-- =========================================================
commands.add_command("bndh_ping", { "bndh.ping-help" }, function(event)
  storage.ping_count = (storage.ping_count or 0) + 1
  local player = event.player_index and game.get_player(event.player_index)
  local msg = { "bndh.ping-response", storage.ping_count }
  if player then
    player.print(msg)
  else
    game.print(msg)
  end
end)
