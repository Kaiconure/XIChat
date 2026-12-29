local HTTP_DLL_VERSION  = '17'
local HTTP_DLL_NAME     = 'windower_http' .. HTTP_DLL_VERSION
local ADDON_PATH        = windower.addon_path:gsub('\\', '/'):gsub('//', '/')

package.cpath = package.cpath .. ';' .. (ADDON_PATH .. 'dll/?.dll')

local helper = {}

-- Preserve v16 WebSockets and v15 forwarding during partial upgrades.
local loaded, module = pcall(require, HTTP_DLL_NAME)
if not loaded then
    HTTP_DLL_NAME = 'windower_http16'
    loaded, module = pcall(require, HTTP_DLL_NAME)
end
if loaded then
    helper.http = module
else
    HTTP_DLL_NAME = 'windower_http15'
    helper.http = require(HTTP_DLL_NAME)
end

-- The native build writes a per-character selector only after deploying the DLL.
-- Keep the release module available for logout, character switches and failed builds.
local release_http = helper.http

function helper.select_module(player_name)
    helper.http = release_http
    helper.module_name = HTTP_DLL_NAME
    if not player_name or not player_name:match('^%a+$') then return end

    local path = ADDON_PATH .. 'config/' .. player_name .. '.dll-development.txt'
    local selector = io.open(path, 'r')
    if not selector then return end
    local name = selector:read('*l')
    selector:close()

    if not name or not name:match('^windower_http%d+_dev%d+$') then
        print('XIChat: Invalid development DLL selection. Using ' .. HTTP_DLL_NAME)
        return
    end

    local ok, module = pcall(require, name)
    if ok and type(module) == 'table' and type(module.send_http_request) == 'function'
        and type(module.configure_logging) == 'function' then
        helper.http = module
        helper.module_name = name
        print('XIChat: Loaded development DLL ' .. name)
    else
        print('XIChat: Could not load ' .. name .. '. Using ' .. HTTP_DLL_NAME)
        if not ok then print(tostring(module):match('^[^\r\n]*')) end
    end
end

---------------------------------------------------------------------------------
-- Turn a table of name/value header pairs into a JSON string for use
-- with an HTTP request.
--
helper.make_headers = function(headers_table)
    if type(headers_table) == 'table' then
        return json.stringify(headers_table)
    end
end

---------------------------------------------------------------------------------
-- Turns a Lua object into a JSON string for use as the payload
-- sent with an HTTP request.
--
helper.make_payload = function(payload_object)
    if payload_object then
        return json.stringify(payload_object)
    end
end

---------------------------------------------------------------------------------
-- Sends an HTTP GET request to the specified URL, with optional
-- headers to be included in the request.
--
helper.get = function(url, headers_table)
    local request = {
        url = url,
        method = 'GET',
        headers = helper.make_headers(headers_table)
    }

    return helper.send_request(request)
end

---------------------------------------------------------------------------------
-- Sends a generic HTTP request, fully configured based on the provided
-- request object.
--
helper.send_request = function(request)

    --print('url: %s':format(request.url))

    success, status, payload, headers = helper.http.send_http_request(request)

    return {
        success = success,
        status = status or -1,
        payload = payload,
        headers = headers
    }
end

helper.enable_logging = function(name)
    print('XIChat: Enabling verbose HTTP logging!')
    helper.http.configure_logging(true, name)
end

helper.disable_logging = function()
    helper.http.configure_logging(false)
end

return helper
