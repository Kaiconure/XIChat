-- All timestamps are milliseconds. Keep samples local to the configured host
-- and module. Polling a completed request later must not move the sample time.
local clock = {}
local dll, host, sample, pending, retry

function clock.reset()
    dll, host, sample, pending, retry = nil, nil, nil, nil, 0
end

local function select_host(settings, module)
    if not module or not module.monotonic_ms or not settings or not settings.service_host
        or not settings.service_host:match('^[%w%.%-]+:?%d*$') then return false end
    if dll ~= module or host ~= settings.service_host then
        clock.reset()
        dll, host = module, settings.service_host
    end
    return true
end

local function accept(source, start, finish, utc)
    if type(utc) ~= 'number' or utc < 1000000000000 or utc > 9999999999999
        or not start or not finish or finish < start or finish - start > 2000
        or (sample and finish <= sample.finish) then return end
    sample = {source=source, finish=finish, rtt=finish-start, utc=utc}
end

local function fresh(now)
    return sample and now >= sample.finish and now - sample.finish <= 90000
end

function clock.socket(session)
    if session.dll.ws_timing and select_host(addon_state.settings, session.dll) then
        accept('WebSocket', session.dll.ws_timing(session.id))
    end
end

-- Give the socket handshake a chance before issuing a separate HTTP probe.
function clock.connecting(settings, module)
    if select_host(settings, module) then retry = module.monotonic_ms() + 3000 end
end

function clock.seconds()
    local module = http and http.http
    if module and module.monotonic_ms then return module.monotonic_ms() / 1000 end
    return os.time()
end

function clock.poll(settings, module)
    if not select_host(settings, module) or not dll.send_async or not dll.receive then return end
    local now = dll.monotonic_ms()
    if pending then
        local result = dll.receive(pending.id)
        if not result and now < pending.until_ms then return end
        pending = nil
        if result and result.success then
            local ok, data = pcall(json.parse, result.payload)
            if ok and type(data) == 'table' then
                accept('HTTP', result.started_ms, result.completed_ms, data.unix_time)
            end
        end
    end
    if now < retry or (fresh(now) and now - sample.finish < 60000) then return end
    if not next(settings.linkshells or {}) and not (settings.personal or {})[settings.player_name] then return end
    retry = now + 10000
    local id = dll.send_async({url='https://' .. host .. '/api/time/now', method='GET', timeout=3})
    if id then pending = {id=id, until_ms=now+5000} end
end

function clock.utc_ms()
    if not dll then return end
    local now = dll.monotonic_ms()
    if fresh(now) then return math.floor(sample.utc + now - sample.finish + sample.rtt / 2) end
end

function clock.remaining(session, expires)
    local deadline = tonumber(expires)
    if not deadline then return nil, 'expired' end
    if not session.dll or not session.dll.monotonic_ms then
        local left = deadline - os.time() * 1000
        if left <= 0 or left > 19000 then return nil, 'expired' end
        return left
    end
    local now = session.dll.monotonic_ms()
    if dll ~= session.dll or host ~= addon_state.settings.service_host or not fresh(now) then
        return nil, 'clock_unavailable'
    end
    -- For execution use the upper bound, charging the entire round trip.
    -- This also accounts for time queued while the game thread was busy.
    local left = deadline - (sample.utc + now - sample.finish + sample.rtt)
    if left <= 0 or left > 19000 then return nil, 'expired' end
    return left
end

function clock.describe()
    local utc = clock.utc_ms()
    if not utc then return dll and 'waiting for a reliable sample' or 'legacy system clock' end
    return string.format('%s, round trip %d ms, clock correction about %+.0f s',
        sample.source, sample.rtt, utc / 1000 - os.time())
end

return clock
