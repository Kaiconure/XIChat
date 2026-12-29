-- The native worker owns the socket and all network I/O.
local submit = require('personal-chat')
local query = require('personal-status')
local relay = require('tell-relay')
local clock = require('clock-sync')
local ws = {}
local current
local status = 'disabled'

function ws.stop()
    local session = current
    current = nil
    status = 'disabled'
    relay.cancel()
    if session then session.dll.ws_stop(session.id) end
end

local function poll(session)
    while current == session do
        local dll, id = session.dll, session.id
        local state = dll.ws_state(id)
        if state == 'heartbeat_expired' then
            ws.stop()
            ws.start()
            return
        end
        if state ~= 'starting' and state ~= 'connecting' and state ~= 'authenticating'
            and state ~= 'connected' and state ~= 'reconnecting' then
            ws.stop()
            status = state
            if state ~= 'permission_denied' then writeMessage('XIChat WebSocket: %s', state) end
            return
        end
        -- Even an empty poll refreshes the watchdog. Limit work on each frame.
        clock.socket(session)
        relay.poll(session)
        for i = 1, 5 do
            local event, value, mode, to, text, expires, generation = dll.ws_receive(id)
            if not event then break end
            if event == 'ready' then
                writeMessage('XIChat WebSocket: diagnostics ready.')
            elseif event == 'pong' then
                writeMessage('XIChat WebSocket: pong in %d ms.', value)
            elseif event == 'query' and dll.ws_ack then
                if mode == 'party_status' then session.party_summary = nil end
                local ok, result, data = pcall(query, session, mode, expires)
                dll.ws_ack(id, value, ok and result or 'unavailable', generation, ok and data or nil)
            elseif (event == 'chat' or event == 'command') and dll.ws_ack then
                local ok, result = pcall(submit, session, value, mode, to, text, expires, event, generation)
                if not ok or result ~= 'relaying' then
                    dll.ws_ack(id, value, ok and result or 'unknown', generation)
                end
            end
        end
        coroutine.sleep(0.1)
    end
end

function ws.start()
    local settings, player = addon_state.settings, addon_state.player
    if current or addon_state.unloading or not settings or not settings.websocket or not player then return end
    local license = settings.personal[player.name]
    if not license or license.server_name ~= addon_state.server_name
        or not license.api_key:match('^%a+%-%S+$') then
        status = 'personal license required'
        return
    end
    local dll = http.http
    for _, name in ipairs({'ws_start', 'ws_stop', 'ws_state', 'ws_receive', 'ws_send'}) do
        if type(dll[name]) ~= 'function' then
            status = 'unsupported DLL'
            return
        end
    end
    local host = settings.service_host
    if not host or not host:match('^[%w%.%-]+:?%d*$') then
        status = 'invalid service host'
        return
    end
    local chat = type(dll.ws_ack) == 'function'
    local id = dll.ws_start('wss://' .. host .. '/ws/personal', license.api_key, player.name, license.server_name,
        chat and settings.tell_send == true, chat and settings.party_send == true, chat,
        chat and settings.ls1_send == true, chat and settings.ls2_send == true,
        chat and settings.command_send == true, chat and settings.tell_send == true)
    if not id then
        status = 'start failed'
        return
    end
    local session = {dll = dll, id = id, player = player.name, server = license.server_name}
    clock.connecting(settings, dll)
    current = session
    coroutine.schedule(function() poll(session) end, 0)
end

function ws.command(action, toggle)
    local player, settings = addon_state.player, addon_state.settings
    if not player or not settings then
        writeMessage('XIChat WebSocket: log in first.')
        return
    end
    local mode = (action == 'tell' or action == 'party' or action == 'ls1'
        or action == 'ls2' or action == 'command') and action or nil
    if mode then action = toggle or 'invalid' end
    if action == 'on' or action == 'off' then
        if mode and action == 'on' and (not settings.websocket or not http.http.ws_ack) then
            writeMessage('XIChat: enable WebSockets and load a chat-capable DLL first.')
            return
        end
        ws.stop()
        local key = mode and (mode .. '_send') or 'websocket'
        settings[key] = action == 'on'
        local saved = pcall(settings_manager.saveWebSocket, settings_manager, player.name, settings[key], mode)
        if not saved then
            settings.websocket = false
            writeMessage('XIChat WebSocket: stopped. Could not save your preference.')
            return
        end
        ws.start()
    elseif action == 'retry' then
        ws.stop()
        ws.start()
    elseif action == 'ping' then
        if not current or not current.dll.ws_send(current.id, 'ping') then
            writeMessage('XIChat WebSocket: disconnected or queue full.')
        end
        return
    elseif action and action ~= 'status' then
        writeMessage('Usage: //xic ws on|off|status|retry|ping or //xic ws tell|party|ls1|ls2|command on|off')
        return
    end
    writeMessage('XIChat HTTP module: %s', http.module_name or 'unknown')
    writeMessage('XIChat clock: %s', clock.describe())
    writeMessage('XIChat local settings: tell %s, party %s', settings.tell_send and 'per license' or 'off',
        settings.party_send and 'per license' or 'off')
    writeMessage('XIChat local settings: LS1 %s, LS2 %s, Windower commands %s',
        settings.ls1_send and 'per license' or 'off', settings.ls2_send and 'per license' or 'off',
        settings.command_send and 'per license' or 'off')
    if current then
        local state, retries, incoming, outgoing = current.dll.ws_state(current.id)
        writeMessage('XIChat WebSocket: %s (%s), retries %d, queued in/out %d/%d',
            player.name, state, retries or 0, incoming or 0, outgoing or 0)
        if current.party_summary then
            writeMessage('XIChat last party snapshot: %s', current.party_summary)
        end
    else
        writeMessage('XIChat WebSocket: %s (%s)', player.name, status)
    end
end

return ws
