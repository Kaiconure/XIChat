-- Local Windower IPC is shared by instances on this computer. Only use data
-- messages here. Never interpolate received text into a console command.
local relay = {}
local pending, seen, next_send = nil, {}, 0

local probes, sequence = {}, 0

local function publish(kind, server, main, alt, peer, payload)
    windower.send_ipc_message(table.concat({'xic-tell-v1', kind, server, main, alt, peer, payload}, ' '))
end

function relay.notify(peer, notice)
    local main = getRoutingRecipient()
    if not main or main:lower() == peer:lower() then return false end
    local server, alt, settings = addon_state.server_name, addon_state.player.name, addon_state.settings
    if not settings.websocket or not settings.tell_send then return false end
    -- Ask before sending the notice. An older recipient only understands Send,
    -- and sending both copies would produce duplicate Discord notifications.
    sequence = sequence + 1
    local id = tostring(sequence)
    local function finish(ready)
        probes[id] = nil
        if addon_state.settings ~= settings or getRoutingRecipient() ~= main
            or addon_state.server_name ~= server or addon_state.unloading then return end
        if ready then
            local body = windower.convert_auto_trans(notice):gsub('[^ -~]', '')
            if pcall(publish, 'notice', server, main, alt, peer, body) then return end
        end
        routePersonalNotification(notice, peer)
    end
    probes[id] = {main=main, peer=peer, finish=finish}
    if not pcall(publish, 'probe', server, main, alt, peer, id) then
        probes[id] = nil
        return false
    end
    coroutine.schedule(function()
        if probes[id] then finish(false) end
    end, 1)
    return true
end

function relay.send(session, id, route, text, expires, generation)
    local alt, peer = route:match('^([A-Za-z]+)%.([A-Za-z]+)$')
    if pending or not alt or #alt > 15 or #peer > 15 or alt:lower() == peer:lower()
        or alt:lower() == session.player:lower() or peer:lower() == session.player:lower() then return 'blocked' end
    -- IPC peers share this computer's clock, including older addon versions.
    local left, reason = require('clock-sync').remaining(session, expires)
    if not left then return reason end
    local deadline = os.time() * 1000 + math.min(left, 6000)
    pending = {session=session, id=id, generation=generation, alt=alt, peer=peer,
        deadline=require('clock-sync').seconds() * 1000 + math.min(left, 6000)}
    if not pcall(publish, 'reply', session.server, session.player, alt, peer,
        string.format('%s %.0f %s', id, deadline, text)) then
        pending = nil
        return 'unknown'
    end
    return 'relaying'
end

function relay.cancel()
    pending = nil
end

function relay.poll(session)
    local request = pending
    if not request or request.session ~= session then return end
    if not request.result and require('clock-sync').seconds() * 1000 < request.deadline then return end
    pending = nil
    session.dll.ws_ack(session.id, request.id, request.result or 'relay_timeout', request.generation)
end

local function deliver(main, peer, id, expires, text, info)
    local now, settings = require('clock-sync').seconds(), addon_state.settings
    if getRoutingRecipient() ~= main or not settings.websocket or not settings.tell_send then return 'relay_denied' end
    local wall = os.time()
    if expires <= wall * 1000 or expires > (wall + 7) * 1000 then return 'expired' end
    if info.zoning or now < (addon_state.chat_block_until or 0)
        or not windower.ffxi.get_mob_by_target('me') then return 'unavailable' end
    for key, expiry in pairs(seen) do
        if expiry <= now then seen[key] = nil end
    end
    if seen[id] or now < next_send or #text > 120 or not text:find('%S')
        or text:find('[^ -~]') or text:find('[;<>]') or text:find('^%s*/') then return 'blocked' end
    seen[id], next_send = now + 30, now + 2
    if windower.chat.input('/tell ' .. peer .. ' ' .. text) == false then return 'unknown' end
    return 'submitted'
end

function relay.receive(message)
    local kind, server, main, alt, peer, body =
        message:match('^xic%-tell%-v1 (%a+) (%a+) (%a+) (%a+) (%a+) (.+)$')
    if not kind or server ~= addon_state.server_name or addon_state.unloading
        or #main > 15 or #alt > 15 or #peer > 15 or main:lower() == alt:lower()
        or peer:lower() == alt:lower() or peer:lower() == main:lower() then return end
    local target = (kind == 'reply' or kind == 'ready') and alt or main
    local settings = addon_state.settings
    if not settings or settings.player_name ~= target or not addon_state.player or addon_state.player.name ~= target then return end
    local info, player = windower.ffxi.get_info(), windower.ffxi.get_player()
    if not info or not info.logged_in or info.server ~= addon_state.server_id or not player or player.name ~= target then return end

    if kind == 'probe' and settings.personal[main] and body:match('^%d+$') then
        publish('ready', server, main, alt, peer, body)
    elseif kind == 'ready' then
        local probe = probes[body]
        if probe and probe.main == main and probe.peer == peer then probe.finish(true) end
    elseif kind == 'notice' and settings.personal[main] then
        message_queue:enqueue({timestamp=makePortableTimestamp(), player_name=main, server_name=server,
            mode='notification', sender='XIChat', message=body, routed_tell=alt .. '.' .. peer})
    elseif kind == 'reply' then
        local id, expires, text = body:match('^(%d+) (%d+) (.+)$')
        if not id or #id > 20 or #expires > 14 then return end
        local ok, result = pcall(deliver, main, peer, id, tonumber(expires), text, info)
        publish('ack', server, main, alt, peer, id .. ' ' .. (ok and result or 'unknown'))
    elseif kind == 'ack' and pending and not pending.result then
        local id, result = body:match('^(%d+) ([a-z_]+)$')
        if pending.id == id and pending.alt == alt and pending.peer == peer
            and pending.session.player == main and pending.session.server == server then pending.result = result end
    end
end

return relay
