CommandHandlers = {}
CommandHandlers['ws'] = personal_socket.command

---------------------------------------------------------------------
-- TODO: Implement command handlers, which will execute when
-- corresponding commands are passed to your addon via the 
-- Windower console or the FFXI chat.
---------------------------------------------------------------------

---------------------------------------------------------------------
-- Handler for the colortest command
--
CommandHandlers['colortest'] = function (...)
    local output = '\n'
    for i = 1, 144 do
        if i > 1 and i % 12 == 1 then
            output = output .. '\n'
        end

        output = output .. colorize(i, '%03d ':format(i))
    end

    windower.add_to_chat(1, output)
end

CommandHandlers['lslist'] = function(...)
    writeMessage('Tracked Linkshells on %s':format(colorize(ChatColors.green, addon_state.server_name or '<unknown server>')))
    writeMessage('  Slot #1: %s %s':format(
        colorize(ChatColors.green, addon_state.ls1 and addon_state.ls1.name or '<none>'),
        colorize(ChatColors.yellow, addon_state.ls1 and addon_state.ls1.type or '')))
    writeMessage('  Slot #2: %s %s':format(
        colorize(ChatColors.green, addon_state.ls2 and addon_state.ls2.name or '<none>'),
        colorize(ChatColors.yellow, addon_state.ls2 and addon_state.ls2.type or '')))
end

CommandHandlers['list'] = CommandHandlers['lslist']

CommandHandlers['routing'] = function (...)
    local args = {...}
    local player = addon_state.player
    if not player or not player.name then
        writeColoredMessage(ChatColors.red, 'A logged-in character is required to configure routing.')
        return
    end
    if #args == 0 or (#args == 1 and args[1] == 'status') then
        writeMessage('XIChat routing: %s', getRoutingRecipient() or 'off')
        return
    end
    local recipient
    if #args == 2 and args[1] == '-name' and #args[2] <= 15 and args[2]:match('^[A-Za-z]+$') then
        recipient = capitalizeFirst(args[2]:lower())
    elseif #args ~= 1 or args[1] ~= 'off' then
        writeColoredMessage(ChatColors.red, 'Usage: //xic routing -name <player> or //xic routing off|status')
        return
    end
    if recipient and recipient:lower() == player.name:lower() then
        writeColoredMessage(ChatColors.red, 'The routing recipient must be another character.')
        return
    end
    local ok, err = pcall(settings_manager.saveRoutingRecipient, settings_manager, player.name, recipient)
    if not ok then
        writeColoredMessage(ChatColors.red, 'Failed to save routing settings: %s', tostring(err))
        return
    end
    if addon_state.settings then
        addon_state.settings.routing_recipient = recipient
    end
    writeMessage('XIChat routing: %s', getRoutingRecipient() or 'off')
end

CommandHandlers['notify'] = function (...)
    local message = table.concat({...}, ' ')
    if message == '' then
        writeColoredMessage(ChatColors.red, 'Usage: //xic notify <message>')
        return
    end

    if not addon_state.player or not addon_state.player.name or not addon_state.server_name then
        print('XIChat: A logged-in character and server are required to send a notification.')
        return
    end

    message_queue:enqueue({
        timestamp = makePortableTimestamp(),
        player_name = addon_state.player.name,
        server_name = addon_state.server_name,
        message = message,
        sender = 'XIChat',
        mode = 'notification'
    })
end

CommandHandlers['reload'] = function(...)
    local settings = loadSettings(true)
    if settings then
        writeMessage(colorize(ChatColors.green, 'XIChat Settings reloaded!'))
    else
        print('XIChat: Warning: Failed to reload settings!')
    end
end
CommandHandlers['r'] = CommandHandlers['reload']
