-- Only the short token leaves the client. Keep names local and compare the
-- current party on receipt of a reply, including when no new chat arrived.
local previous, token
local sequence = 0

return function(party)
    local count = party and party.party1_count or 0
    if count < 2 or count > 6 then
        previous, token = nil, nil
        return nil
    end
    local names = {}
    for i = 0, 5 do
        local member = party['p' .. i]
        if member and member.name and member.name ~= '' then
            names[#names + 1] = member.name
        end
    end
    if #names ~= count then
        previous, token = nil, nil
        return nil
    end
    table.sort(names)
    local roster = table.concat(names, '|')
    if roster ~= previous then
        sequence = (sequence + 1) % 10000
        token = string.format('p%010d%04d', os.time(), sequence)
        previous = roster
    end
    return token
end
