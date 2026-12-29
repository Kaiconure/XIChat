-- ========================================================================= --
-- EVENT HANDLERS
-- ========================================================================= --

function addon_onLoad()
    addon_state.player = windower.ffxi.get_player()
    http.select_module(addon_state.player and addon_state.player.name)
    --print('addon_onLoad: Player=%s':format(addon_state.player and addon_state.player.name or 'nil'))

    loadSettings()

    -- Start the background threads
    coroutine.schedule(MessageSenderCoRoutine, 0)
    coroutine.schedule(QueryLinkshellStateCoRoutine, 5)

    showWelcomeMessage()

    --print('addon_onLoad: Has settings? %s':format(addon_state.settings and 'Yes' or 'No'))

    queryEquippedLinkshells('load', true)
end

function addon_onUnload()
    addon_state.unloading = true
    personal_socket.stop()

    addon_state.server_id = nil
    addon_state.server_name = nil
    addon_state.player = nil
    addon_state.settings = nil
end

function addon_onLogin(name)
    addon_state.player = windower.ffxi.get_player()
    http.select_module(name)
    --print('addon_onLogin: Player=%s':format(addon_state.player and addon_state.player.name or 'nil'))

    loadSettings(true)
    showWelcomeMessage()

    --print('addon_onLogin: Has settings? %s':format(addon_state.settings and 'Yes' or 'No'))

    queryEquippedLinkshells('login', true)
end

function addon_onLogout(name)
    personal_socket.stop()
    require('party-context')(nil)
    http.disable_logging()
    http.select_module(nil)

    addon_state.server_id = nil
    addon_state.server_name = nil
    addon_state.player = nil
    addon_state.settings = nil
end

function addon_onLinkshellChange(new_name, old_name)
    queryEquippedLinkshells('linkshell_change', false)
end

function addon_onStatusChange(new_status_id, old_status_id)
    if type(new_status_id) ~= 'number' then return end

    -- Both Dead (2) and Engaged Dead (3) count as KO.
    local is_ko = new_status_id == 2 or new_status_id == 3
    local was_ko = old_status_id == 2 or old_status_id == 3
    if is_ko == was_ko then return end

    local route = getRoutingRecipient()
    if not route and not isPersonalMessageTypeAllowed('defeat') then return end

    local info = windower.ffxi.get_info()
    local zone = info and info.zone and resources.zones[info.zone]
    local message = '%s has %s%s.':format(
        addon_state.player.name,
        is_ko and 'been defeated' or 'returned from defeat',
        zone and ' in %s':format(zone.name) or ''
    )

    if route then
        routePersonalNotification(message)
        return
    end

    message_queue:enqueue({
        timestamp = makePortableTimestamp(),
        player_name = addon_state.player.name,
        server_name = addon_state.server_name,
        message = message,
        mode = 'defeat'
    })
end

function addon_onZoneChange(new_zone_id, old_zone_id)
    addon_state.chat_block_until = require('clock-sync').seconds() + 5

    -- Exit early of this message type is not allowed
    if not isPersonalMessageTypeAllowed('zone') then
        return
    end

    addon_state.zone_time = os.clock()

    local old_zone = old_zone_id and resources.zones and resources.zones[old_zone_id]
    local zone = resources.zones and resources.zones[new_zone_id]

    if zone then
        local me = windower.ffxi.get_player()
        local info = windower.ffxi.get_info()

        local message = nil
        if old_zone then
            message = '%s has zoned into %s from %s.':format(
                me and me.name or 'Player',
                zone.name,
                old_zone.name
            )
        else
            message = '%s has Zoned into %s.':format(
                me and me.name or 'Player',
                zone.name
            )
        end

        message_queue:enqueue({
            timestamp = makePortableTimestamp(),
            player_name = addon_state.player.name,
            server_name = addon_state.server_name,
            message = message,
            mode = 'zone'
        })
    end
end

function addon_onExamined(examined_by, examined_by_index)
    if type(examined_by) == 'string' and getRoutingRecipient() then
        routePersonalNotification('%s was checked by %s.':format(addon_state.player.name, examined_by), examined_by)
        return
    end
    -- Exit early of this message type is not allowed
    if not isPersonalMessageTypeAllowed('examine') then
        return
    end

    if type(examined_by) == 'string' then
        local me = windower.ffxi.get_mob_by_target('me')
        local examiner = examined_by_index and windower.ffxi.get_mob_by_index(examined_by_index)
        -- The examined event is always directed at the local player. If an
        -- index resolves, reject stale matches and non-player entities.
        local direct = not examiner or (examiner.is_npc == false and examiner.name == examined_by)

        message_queue:enqueue({
            timestamp = makePortableTimestamp(),
            player_name = addon_state.player.name,
            server_name = addon_state.server_name,
            message = '%s has examined %s.':format(examined_by, me and me.name or 'you'),
            mode = 'interaction',
            sub_mode = 'examine',
            interaction_target = direct and addon_state.player.name or nil,
            sender = examined_by
        })
    end
end

function addon_onEmote(emote_id, sender_id, target_id, is_motion_only)

    -- Exit early of this message type is not allowed
    if not isPersonalMessageTypeAllowed('emote') and not getRoutingRecipient() then
        return
    end

    local target = target_id and windower.ffxi.get_mob_by_id(target_id)
    if not target then
        return
    end

    local me = windower.ffxi.get_mob_by_target('me')
    if not me then
        return
    end

    local emote = emote_id and resources.emotes and resources.emotes[emote_id]
    local sender = sender_id and windower.ffxi.get_mob_by_id(sender_id)    

    if target then
        if 
            target.id == me.id or
            (sender and sender.id == me.id) or
            (sender and sender.spawn_type == 13) or -- 13 seems to be the spawn type for player party members
            target.spawn_type == 13
        then
            local message = '%s received a [%s] emote from %s.':format(
                target.name,
                capitalizeFirst(emote and emote.command or 'Unknown'),
                sender and sender.name or 'Unknown'
            )

            -- Observed party emotes are still notifications, but only a
            -- different player targeting this character can receive a reply.
            local direct = target.id == me.id and sender and sender.id ~= me.id and sender.is_npc == false

            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                server_name = addon_state.server_name,
                message = message,
                mode = 'interaction',
                sub_mode = 'emote',
                interaction_target = direct and addon_state.player.name or nil,
                sender = sender and sender.name
            })
        end
    end
end

function addon_onIncomingText(original_message, modified_message, original_mode, modified_mode, blocked)
    ---------------------------------------------------------------------------------
    -- Output from /lsmes (linkshell 1 info)
    if original_mode == 205 then
        local ls1name = string.match(original_message, '^%[1]< (%a+): %a+ >%s*$')
        if ls1name then
            addon_state.ls1name = ls1name
            addon_state.ls1 = nil

            local _, ls_by_name = findEquippedLinkshells()
            if ls_by_name and ls_by_name[ls1name] then
                addon_state.ls1 = ls_by_name[ls1name]
            end
        end
        
        return
    end

    ---------------------------------------------------------------------------------
    -- Output from /servmes (server info)
    -- if original_mode == 0x0C8 then
    --     local servername = string.match(original_message, '^<<< Welcome to (%a+)! >>>*$')
    --     if servername then
    --         addon_state.server_name = servername
    --         writeMessage(colorize(ChatColors.gray, 'Detected server name: %s':format(colorize(ChatColors.green, servername))))
    --     end

    --     return
    -- end

    ---------------------------------------------------------------------------------
    -- Output from /ls2mes (linkshell 2 info)
    if original_mode == 217 then
        local ls2name = string.match(original_message, '^%[2]< (%a+): %a+ >%s*$')
        if ls2name then
            addon_state.ls2name = ls2name
            addon_state.ls2 = nil

            local _, ls_by_name = findEquippedLinkshells()
            if ls_by_name and ls_by_name[ls2name] then
                addon_state.ls2 = ls_by_name[ls2name]
            end
        end

        return
    end

    ---------------------------------------------------------------------------------
    -- ls2 outgoing (6) or incoming (14)
    if original_mode == 6 or original_mode == 14 then
        if
            addon_state.ls1name and
            addon_state.player and addon_state.player.name
        then

            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                linkshell_name = addon_state.ls1name,
                server_name = addon_state.server_name,
                message = original_message,
                mode = 'linkshell'
            })
        end

        return
    end

    ---------------------------------------------------------------------------------
    -- LS2 outgoing (213) or incoming (214)
    if original_mode == 213 or original_mode == 214 then
        if
            addon_state.ls2name and
            addon_state.player and addon_state.player.name
        then

            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                linkshell_name = addon_state.ls2name,
                server_name = addon_state.server_name,
                message = original_message,
                mode = 'linkshell'
            })
        end

        return
    end

    ---------------------------------------------------------------------------------
    -- Tell incoming (12) or outgoing (4)
    if original_mode == 12 or original_mode == 4 then
        -- Exit early of this message type is not allowed
        if not isPersonalMessageTypeAllowed('tell') and not getRoutingRecipient() then
            return
        end

        -- We need to sanitize the message for this part, to strip control characters out of the first part at least.
        -- The purpose of this code is to identify *actual* tells rather than addons which annoying try to send
        -- fake tells to communicate with you.
        local sanitized = string.gsub(original_message, '[^%a%d%p ]', '')
        local is_valid_outgoing = 
            string.match(sanitized, '^>>(%a+) : ')    -- >>Kaladin : Hello, world!    [A tell to Kaladin]
        local is_valid_incoming = not is_valid_outgoing 
            and string.match(sanitized, '^(%a+)>> ')  -- Kaladin>> Hey to you!        [A tell from Kaladin]

        if is_valid_incoming or is_valid_outgoing then
            if getRoutingRecipient() then
                local peer = is_valid_outgoing or is_valid_incoming
                local notice = '%s %s a tell: %s':format(addon_state.player.name,
                    is_valid_outgoing and 'sent' or 'received', original_message)
                if not require('tell-relay').notify(peer, notice) then
                    routePersonalNotification(notice, peer)
                end
                return
            end
            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                server_name = addon_state.server_name,
                message = original_message,
                mode = 'tell',
                sender = is_valid_outgoing or is_valid_incoming -- Note: The match checks are set up so they will capture the other party's name
            })
        end

        return
    end

    ---------------------------------------------------------------------------------
    -- Party incoming (13) or outgoing (5)
    if original_mode == 13 or original_mode == 5 then
        -- Exit early of this message type is not allowed
        if not isPersonalMessageTypeAllowed('party') then
            return
        end

        -- We need to sanitize the message for this part, to strip control characters out of the first part at least.
        -- The purpose of this code is to identify *actual* party chat rather than addons which annoyingly try to
        -- send fake messages to communicate with you.
        local sanitized = string.gsub(original_message, '[^%a%d%p ]', '')
        local is_valid = string.match(sanitized, '^%((%a+)%) ') -- (Kaladin) Hello, World!

        if is_valid then
            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                server_name = addon_state.server_name,
                message = original_message,
                mode = 'party',
                party_context = addon_state.settings.websocket and addon_state.settings.party_send
                    and require('party-context')(windower.ffxi.get_party()) or nil,
                sender = is_valid -- Note: The match check is set up so it will capture the party member's name
            })
        end

        return
    end

    -- Error messages. Some of these should be sent as notifications.
    if original_mode == 123 then

        local is_failed_tell = string.find(original_message, 'Your tell was not received')
        if is_failed_tell then
            if not isPersonalMessageTypeAllowed('tell') then
                return
            end

            local sanitized = string.gsub(string.sub(original_message, is_failed_tell, -2), '[^%a%d%p ]', '')

            message_queue:enqueue({
                timestamp = makePortableTimestamp(),
                player_name = addon_state.player.name,
                server_name = addon_state.server_name,
                message = sanitized,
                mode = 'tell'
            })

            return
        end
    end

    -- local test = string.find(original_message, 'Your tell was not received')
    -- if test then
    --     print('Found match with id=%d [%s]':format(original_mode, original_message))
    -- end
end

local function queueBazaarSale(original)
    if not isPersonalMessageTypeAllowed('bazaar') and not getRoutingRecipient() then
        return
    end

    -- 0x10A is sent to the seller only after a successful sale. Its documented
    -- fields contain no price, proceeds, or tax; do not interpret unknown fields.
    if type(original) ~= 'string' or #original < 32 then
        return
    end
    local sale = packets.parse('incoming', original)
    local buyer = sale['Buyer Name']
    local item_id = sale['Item ID']
    local quantity = sale['Quantity']
    if type(buyer) ~= 'string' or buyer == '' or
        type(item_id) ~= 'number' or item_id <= 0 or
        type(quantity) ~= 'number' or quantity <= 0 then
        return
    end

    local item = resources.items and resources.items[item_id]
    local item_name = item and (item.en or item.name) or ('Item #%d'):format(item_id)
    local message = ("%s purchased %d x %s from %s's bazaar."):format(
        buyer, quantity, item_name, addon_state.player.name)
    if getRoutingRecipient() then
        routePersonalNotification(message, buyer)
        return
    end

    message_queue:enqueue({
        timestamp = makePortableTimestamp(),
        player_name = addon_state.player.name,
        server_name = addon_state.server_name,
        message = message,
        mode = 'bazaar',
        sender = buyer,
        buyer_name = buyer,
        item_id = item_id,
        item_name = item_name,
        quantity = quantity
    })
end

function addon_onIncomingChunk(id, original, modified, injected, blocked)

    if id == 0x10A and not injected and not blocked then
        queueBazaarSale(original)
    end

	if id == 0x00B then
        addon_state.items_initialized = false
    elseif id == 0x00A then
		addon_state.items_initialized = false
	elseif id == 0x01D and not addon_state.items_initialized then
        -- Items have been loaded
        addon_state.items_initialized = true
	end
end

function addon_onAddonCommand(command, ...)
    --
    -- An event handler for when the addon receives a command
    --

    if command and CommandHandlers[command] then
        CommandHandlers[command](...)
    else
        writeColoredMessage(ChatColors.red, 'Unknown command: %s':format(command or 'nil'))
    end
end
