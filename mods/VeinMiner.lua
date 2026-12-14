-- VeinMiner Mod for Eaglercraft (Universal Wood/Jungle Log, Ores & Ice + Tool Break)
local MAX_BLOCKS = 64
local isMining = false
local DEBUG_WOOD = true

local EXACT_ALLOWED = {
    ["14"] = true, ["15"] = true, ["16"] = true, ["17"] = true,
    ["21"] = true, ["56"] = true, ["73"] = true, ["74"] = true,
    ["129"] = true, ["153"] = true, ["162"] = true, ["174"] = true, ["266"] = true,
    ["ancient_debris"] = true, ["packed_ice"] = true, ["blue_ice"] = true,
    ["log"] = true, ["log2"] = true
}

-- Extract and clean the base block name (strips namespaces, "tile.", and "[axis=...]" blockstates)
local function normalizeBlockName(block)
    if not block then return "" end
    local raw = ""
    if type(block) == "string" or type(block) == "number" then
        raw = tostring(block)
    elseif type(block) == "table" or type(block) == "userdata" then
        raw = tostring(block.name or block.id or block.type or block.blockId or "")
    end
    local clean = raw:lower()
    clean = clean:gsub("^minecraft:", "")
    clean = clean:gsub("^tile%.", "")
    clean = clean:gsub("%.name$", "")
    clean = clean:gsub("%[.*%]$", "") -- Strip blockstate tags like [axis=y]
    return clean
end

-- Check if the block is any ore, log/wood (including jungle), or packed/blue ice
local function isAllowedBlock(clean)
    if clean == "" then return false end
    if EXACT_ALLOWED[clean] then return true end

    if clean:find("_ore") or clean:find("ore%.") or clean:find("ore_") then
        return true
    end

    -- Match all log/wood/stem/hyphae formats (e.g., jungle_log, log.jungle, log_jungle, jungle_wood)
    if clean:find("log") or clean:find("_wood") or clean:find("_stem") or clean:find("_hyphae") then
        return true
    end

    if clean:find("packed_ice") or clean:find("blue_ice") then
        return true
    end

    return false
end

-- Check if neighbor belongs to the same vein (ignoring axis/stripped differences on same wood type)
local function isSameVein(targetClean, neighborClean)
    if targetClean == "" or neighborClean == "" then return false end
    if targetClean == neighborClean then return true end

    if targetClean:find("redstone_ore") and neighborClean:find("redstone_ore") then
        return true
    end

    -- Match any two logs/wood of the same species (e.g., stripped_jungle_log + jungle_log)
    local speciesList = {"oak", "spruce", "birch", "jungle", "acacia", "dark_oak", "mangrove", "cherry", "crimson", "warped"}
    for _, species in ipairs(speciesList) do
        if targetClean:find(species) and neighborClean:find(species) then
            if (targetClean:find("log") or targetClean:find("wood") or targetClean:find("stem")) and
               (neighborClean:find("log") or neighborClean:find("wood") or neighborClean:find("stem")) then
                return true
            end
        end
    end

    return false
end

-- Breadth-First Search (3x3x3 cube around each block)
local function getConnectedBlocks(world, startX, startY, startZ, targetClean)
    local visited = {}
    local queue = {{x = startX, y = startY, z = startZ}}
    local results = {}

    local function key(x, y, z)
        return x .. "," .. y .. "," .. z
    end

    visited[key(startX, startY, startZ)] = true

    while #queue > 0 and #results < MAX_BLOCKS do
        local current = table.remove(queue, 1)

        for dx = -1, 1 do
            for dy = -1, 1 do
                for dz = -1, 1 do
                    if not (dx == 0 and dy == 0 and dz == 0) then
                        local nx, ny, nz = current.x + dx, current.y + dy, current.z + dz
                        local k = key(nx, ny, nz)

                        if not visited[k] then
                            visited[k] = true
                            local block = nil
                            if world.getBlock then
                                block = world.getBlock(nx, ny, nz)
                            elseif world.getBlockAt then
                                block = world.getBlockAt(nx, ny, nz)
                            elseif world.getBlockId then
                                block = world.getBlockId(nx, ny, nz)
                            end

                            if block then
                                local nClean = normalizeBlockName(block)
                                if isSameVein(targetClean, nClean) then
                                    table.insert(results, {x = nx, y = ny, z = nz})
                                    table.insert(queue, {x = nx, y = ny, z = nz})
                                    if #results >= MAX_BLOCKS then
                                        return results
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return results
end

local function isToolBroken(item)
    if not item then return true end
    if item.count ~= nil and item.count <= 0 then return true end
    if item.maxDamage and item.maxDamage > 0 and item.damage then
        return item.damage >= item.maxDamage
    end
    return false
end

local function damageAndBreakTool(player, heldItem)
    if not heldItem then return false end
    if player.isCreative and player.isCreative() then return false end

    if heldItem.damageItem then
        heldItem.damageItem(1, player)
    elseif player.damageHeldItem then
        player.damageHeldItem(1)
    elseif heldItem.damage ~= nil and heldItem.maxDamage and heldItem.maxDamage > 0 then
        heldItem.damage = heldItem.damage + 1
    end

    if isToolBroken(heldItem) then
        if heldItem.breakItem then
            heldItem.breakItem(player)
        elseif player.breakHeldItem then
            player.breakHeldItem()
        else
            if player.playSound then
                player.playSound("entity.item.break", 1.0, 1.0)
            end
            if player.setHeldItem then
                player.setHeldItem(nil)
            elseif heldItem.setCount then
                heldItem.setCount(0)
            else
                heldItem.count = 0
            end
        end
        return true
    end

    return false
end

local function onBlockBreak(event)
    if isMining then return end

    local player = event.player
    local world = event.world or (player and player.world)
    local block = event.block

    if not player or not world or not block then return end

    local targetClean = normalizeBlockName(block)
    local allowed = isAllowedBlock(targetClean)

    if not allowed then
        if DEBUG_WOOD then
            local msg = "[VeinMiner] Ignored: '" .. targetClean .. "'"
            if player.sendMessage then player.sendMessage(msg) elseif print then print(msg) end
        end
        return
    end

    local heldItem = player.getHeldItem and player.getHeldItem() or (player.getMainHandItem and player.getMainHandItem() or nil)
    local hasDamageableTool = heldItem and heldItem.maxDamage and heldItem.maxDamage > 0

    if hasDamageableTool and isToolBroken(heldItem) then
        return
    end

    isMining = true

    local bx = block.x or (block.pos and block.pos.x)
    local by = block.y or (block.pos and block.pos.y)
    local bz = block.z or (block.pos and block.pos.z)

    local connected = getConnectedBlocks(world, bx, by, bz, targetClean)

    if DEBUG_WOOD then
        local msg = "[VeinMiner] Matched '" .. targetClean .. "' | Connected: " .. tostring(#connected)
        if player.sendMessage then player.sendMessage(msg) elseif print then print(msg) end
    end

    for _, pos in ipairs(connected) do
        if world.breakBlock then
            world.breakBlock(pos.x, pos.y, pos.z, true, player)
        elseif world.destroyBlock then
            world.destroyBlock(pos.x, pos.y, pos.z, true)
        elseif world.setBlock then
            world.setBlock(pos.x, pos.y, pos.z, "air")
        end

        if hasDamageableTool then
            if damageAndBreakTool(player, heldItem) then
                break
            end
        end
    end

    isMining = false
end

if events and events.on then
    events.on("block_break", onBlockBreak)
    events.on("blockBreak", onBlockBreak)
    events.on("BlockBreakEvent", onBlockBreak)
end
