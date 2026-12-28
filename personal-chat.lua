-- Only a dedicated command frame may reach the Windower console.
-- Keep duplicate protection across reconnects, without retaining message text.
local seen, next_send = {}, 0

return function(session, id, mode, to, text, expires, event, generation)
    local settings = addon_state.settings
    local command = event == 'command' and mode == 'command'
    local chat = (event == nil or event == 'chat') and
        (mode == 'tell' or mode == 'party' or mode == 'ls1' or mode == 'ls2' or mode == 'routed_tell')
    local permission = mode == 'routed_tell' and 'tell' or mode
    if addon_state.unloading or not settings or not settings.websocket
        or not (chat or command) or settings[permission .. '_send'] ~= true
        or type(id) ~= 'string' or not id:match('^%d+$') or #id > 20
        or type(text) ~= 'string' or #text > 120 or not text:find('%S')
        or text:find('[^ -~]') or text:find(';') or text:find('^%s*/')
        or (chat and text:find('[<>]')) then
        return 'blocked'
    end
    local now = os.time()
    local deadline = tonumber(expires)
    if not deadline or deadline <= now * 1000 or deadline > (now + 19) * 1000 then return 'expired' end
    for key, expiry in pairs(seen) do
        if expiry <= now then seen[key] = nil end
    end
    if seen[id] or now < next_send then return 'blocked' end

    local info = windower.ffxi.get_info()
    local player = windower.ffxi.get_player()
    local license = settings.personal[session.player]
    if not info or not info.logged_in or info.zoning or not player or player.name ~= session.player
        or info.server ~= addon_state.server_id or addon_state.server_name ~= session.server
        or not license or license.server_name ~= session.server or now < (addon_state.chat_block_until or 0)
        or not windower.ffxi.get_mob_by_target('me') then
        return 'unavailable'
    end

    local input
    if mode == 'tell' then
        if type(to) ~= 'string' or #to > 15 or not to:match('^[A-Za-z]+$') then return 'blocked' end
        input = '/tell ' .. to .. ' ' .. text
    elseif mode == 'routed_tell' then
        if session.dll.ws_state(session.id) ~= 'connected' then return 'unavailable' end
        seen[id], next_send = now + 30, now + 2
        return require('tell-relay').send(session, id, to, text, expires, generation)
    elseif mode == 'party' then
        local party = windower.ffxi.get_party()
        if not party or (party.party1_count or 0) < 2 then return 'no_party' end
        if to ~= '' and (type(to) ~= 'string' or to ~= require('party-context')(party)) then
            return 'party_changed'
        end
        input = '/party ' .. text
    elseif to ~= '' then
        return 'blocked'
    elseif not command then
        -- Resolve the slot at submission, independently of LS notification licenses.
        input = (mode == 'ls1' and '/linkshell ' or '/linkshell2 ') .. text
    end
    if session.dll.ws_state(session.id) ~= 'connected' then return 'unavailable' end
    seen[id], next_send = now + 30, now + 2
    if command then
        if windower.send_command(text) == false then return 'unknown' end
    elseif windower.chat.input(input) == false then return 'unknown' end
    return 'submitted'
end
