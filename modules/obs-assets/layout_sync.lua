local obs = obslua

local layout_path = ""
local last_layout = nil

local slots = {
    display = { source = "Display", bounds_type = 1 },
    webcam = { source = "Webcam", bounds_type = 2, mirror_x = true },
    chat = { source = "Restream Chat", bounds_type = 1 },
    qr = { source = "Livepix QR", bounds_type = 2 },
}

local function number_field(object, key)
    local value = object:match('"' .. key .. '"%s*:%s*([%-]?[%d%.]+)')
    return value and tonumber(value) or nil
end

local function read_slot(layout, name)
    local object = layout:match('"' .. name .. '"%s*:%s*{([^}]+)}')
    if not object then
        return nil
    end

    local result = {
        x = number_field(object, "x"),
        y = number_field(object, "y"),
        width = number_field(object, "width"),
        height = number_field(object, "height"),
    }
    if not result.x or not result.y or not result.width or not result.height then
        return nil
    end
    return result
end

local function set_slot(scene, config, rect)
    local item = obs.obs_scene_find_source(scene, config.source)
    if not item then
        return false
    end
    if config.source == "Restream Chat" then
        local source = obs.obs_sceneitem_get_source(item)
        local settings = obs.obs_source_get_settings(source)
        local width = math.floor(rect.width + 0.5)
        local height = math.floor(rect.height + 0.5)
        if obs.obs_data_get_int(settings, "width") ~= width
            or obs.obs_data_get_int(settings, "height") ~= height then
            obs.obs_data_set_int(settings, "width", width)
            obs.obs_data_set_int(settings, "height", height)
            obs.obs_source_update(source, settings)
        end
        obs.obs_data_release(settings)
    end

    local transform = obs.obs_transform_info()
    transform.pos.x = rect.x
    transform.pos.y = rect.y
    transform.rot = 0
    transform.scale.x = config.mirror_x and -1 or 1
    transform.scale.y = 1
    transform.alignment = 5
    transform.bounds_type = config.bounds_type
    transform.bounds_alignment = 0
    transform.bounds.x = rect.width
    transform.bounds.y = rect.height
    transform.crop_to_bounds = false
    obs.obs_sceneitem_set_info2(item, transform)

    local crop = obs.obs_sceneitem_crop()
    obs.obs_sceneitem_set_crop(item, crop)
    return true
end

local function apply_layout(contents)
    local parsed = {}
    for name in pairs(slots) do
        parsed[name] = read_slot(contents, name)
        if not parsed[name] then
            obs.script_log(obs.LOG_WARNING, "Invalid OBS layout JSON for slot " .. name)
            return false
        end
    end

    local scene_source = obs.obs_get_source_by_name("STREAM")
    if not scene_source then
        return false
    end
    local scene = obs.obs_scene_from_source(scene_source)
    if not scene then
        obs.obs_source_release(scene_source)
        return false
    end

    local success = true
    for name, config in pairs(slots) do
        if not set_slot(scene, config, parsed[name]) then
            success = false
        end
    end
    obs.obs_source_release(scene_source)
    return success
end

local function sync_layout()
    if layout_path == "" then
        return
    end
    local file = io.open(layout_path, "r")
    if not file then
        return
    end
    local contents = file:read("*a")
    file:close()

    if contents == last_layout then
        return
    end
    if apply_layout(contents) then
        last_layout = contents
        obs.script_log(obs.LOG_INFO, "Applied OBS layout.json changes")
    end
end

function script_description()
    return "Applies layout.json slot geometry to the STREAM scene."
end

function script_properties()
    local properties = obs.obs_properties_create()
    obs.obs_properties_add_text(
        properties,
        "layout_path",
        "Layout JSON path",
        obs.OBS_TEXT_DEFAULT
    )
    return properties
end

function script_load(settings)
    layout_path = obs.obs_data_get_string(settings, "layout_path")
    sync_layout()
    obs.timer_add(sync_layout, 300)
end

function script_unload()
    obs.timer_remove(sync_layout)
end
