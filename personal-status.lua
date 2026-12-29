-- Only return fields intended for the license owner's Discord DM.
local function label(value, limit)
    if type(value) == 'string' then
        return (value:sub(1, limit):gsub("[^%w .%-%']", ''))
    end
end

local function vitals(source)
    return {hp = source.hp, mp = source.mp, tp = source.tp}
end

local function percentage(value)
    local number = tonumber(value)
    if number and number >= 0 and number <= 100 then return math.floor(number) end
end

local function party_location(member, player, info)
    local me = member.name == player.name
    local id = me and info.zone or tonumber(member.zone)
    if not id or id <= 0 then return end
    local zone = resources and resources.zones and resources.zones[id]
    local name = zone and (zone.en or zone.name)
    if type(name) ~= 'string' or name == '' or name == 'unknown' then return end
    name = name:sub(1,64):gsub("[^%w .%-%'#%[%]]", '')
    if id ~= info.zone or not windower.ffxi.get_position then return name end

    -- Calling get_position without an index always returns our own square.
    local ok, pos
    if me then
        ok, pos = pcall(windower.ffxi.get_position)
    else
        local mob = member.mob
        if not mob or type(mob.index) ~= 'number' or mob.index <= 0
            or (mob.id and member.id and mob.id ~= member.id) then return name end
        ok, pos = pcall(windower.ffxi.get_position, mob.index)
    end
    if ok and type(pos) == 'string' then
        local col, row = pos:upper():match('^%s*%(?([A-P])%-(%d%d?)%)?%s*$')
        if row and tonumber(row) >= 1 and tonumber(row) <= 16 then
            return name, col .. '-' .. tonumber(row)
        end
    end
    return name
end

-- Keep missing mob data distinct from status 0 (idle). Do not send the mob table.
local function party_status(member, player, info)
    local zone = tonumber(member.zone)
    if zone and zone > 0 and info.zone and zone ~= info.zone then return -1 end
    local status = member.mob and member.mob.status
    if status == nil and member.name == player.name then status = player.status end
    if type(status) == 'number' then return status end
    if not member.mob then return -1 end
    return -2
end

return function(session, mode, expires)
    local settings = addon_state.settings
    local left, reason = require('clock-sync').remaining(session, expires)
    if not left then return reason end
    if addon_state.unloading or not settings or not settings.websocket
        or (mode ~= 'character_status' and mode ~= 'party_status') then return 'blocked' end
    local info, player = windower.ffxi.get_info(), windower.ffxi.get_player()
    local license = settings.personal[session.player]
    if not info or not info.logged_in or info.zoning or not player or player.name ~= session.player
        or info.server ~= addon_state.server_id or addon_state.server_name ~= session.server
        or not license or license.server_name ~= session.server
        or session.dll.ws_state(session.id) ~= 'connected' then return 'unavailable' end

    local data
    if mode == 'character_status' then
        if not player.vitals then return 'unavailable' end
        data = vitals(player.vitals)
        data.maxHp, data.maxMp = player.vitals.max_hp, player.vitals.max_mp
        data.job, data.level = label(player.main_job, 8), player.main_job_level
        data.sub, data.subLevel = label(player.sub_job, 8), player.sub_job_level
        local zone = info.zone and resources.zones[info.zone]
        data.zone = zone and label(zone.en or zone.name, 64)
    else
        local party = windower.ffxi.get_party()
        if not party then return 'unavailable' end
        if (party.party1_count or 0) < 2 then return 'no_party' end
        data = {}
        local hp_count, mp_count = 0, 0
        for i = 0, 5 do
            local member = party['p' .. i]
            if member and member.name and member.name ~= '' then
                local row = vitals(member)
                row.status = party_status(member, player, info)
                row.zone, row.position = party_location(member, player, info)
                row.hpp, row.mpp = percentage(member.hpp), percentage(member.mpp)
                if row.hp and row.hpp then hp_count = hp_count + 1 end
                if row.mp and row.mpp then mp_count = mp_count + 1 end
                row.name = label(member.name, 24)
                data[#data + 1] = row
            end
        end
        if #data ~= party.party1_count then return 'unavailable' end
        session.party_summary = string.format('HPP %d/%d, MPP %d/%d', hp_count, #data, mp_count, #data)
    end
    return 'ok', json.stringify(data)
end
