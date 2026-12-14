-- VeinMiner Mod for Eaglercraft
-- Automatically mines connected ores, logs/wood, and packed/blue ice
-- Damages the held tool per block, breaks/destroys the tool at 0 durability, and stops

local MAX_BLOCKS = 64
local isMining = false

-- Whitelist of block IDs / names that trigger VeinMiner
local ALLOWED_BLOCKS = {
    -- Ores (Regular & Deepslate)
    ["coal_ore"] = true, ["deepslate_coal_ore"] = true,
    ["iron_ore"] = true, ["deepslate_iron_ore"] = true,
    ["copper_ore"] = true, ["deepslate_copper_ore"] = true,
    ["gold_ore"] = true, ["deepslate_gold_ore"] = true,
    ["redstone_ore"] = true, ["deepslate_redstone_ore"] = true,
    ["emerald_ore"] = true, ["deepslate_emerald_ore"] = true,
    ["lapis_ore"] = true, ["deepslate_lapis_ore"] = true,
    ["diamond_ore"] = true, ["deepslate_diamond_ore"] = true,
    ["nether_quartz_ore"] = true,
    ["nether_gold_ore"] = true,
    ["ancient_debris"] = true,

    -- Wood & Logs (All variants including Spruce)
    ["oak_log"] = true, ["stripped_oak_log"] = true,
    ["spruce_log"] = true, ["stripped_spruce_log"] = true,
    ["birch_log"] = true, ["stripped_birch_log"] = true,
    ["jungle_log"] = true, ["stripped_jungle_log"] = true,
    ["acacia_log"] = true, ["stripped_acacia_log"] = true,
    ["dark_oak_log"] = true, ["stripped_dark_oak_log"] = true,
    ["mangrove_log"] = true, ["stripped_mangrove_log"] = true,
    ["cherry_log"] = true, ["stripped_cherry_log"] = true,
    ["crimson_stem"] = true, ["stripped_crimson_stem"] = true,
    ["warped_stem"] = true, ["stripped_warped_stem"] = true,
    ["log"] = true, ["log2"] = true, -- Legacy IDs

    -- Packed & Blue Ice
    ["packed_ice"] = true,
    ["blue_ice"] = true
}

-- Normalize block name (strips "minecraft:" prefix if present)
local function normalizeBlockName(rawName)
    if not rawName then return "" end
    local name = tostring(rawName):lower()
    name = name:gsub("^minecraft:", "")
    return name
end

-- Check if a block is on the whitelist
local function isAllowedBlock(blockName)
    local clean = normalizeBlockName(blockName)
    return ALLOWED_BLOCKS[clean] == true
end

-- Check if two blocks belong to the same vein
local function isSameVein(targetClean, neighborClean)
    if targetClean == neighborClean then
        return true
    end
    if targetClean:find("redstone_ore") and neighborClean:find("redstone_ore") then
        return true
    end
    return false
end

-- Breadth-First Search (3x3x3 cube around each block) to find connected vein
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
                            local block = world.getBlock(nx, ny, nz)
                            if block then
                                local nClean = normalizeBlockName(block.name or block.id)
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

-- Check whether the held tool is broken/empty
local function isToolBroken(item)
    if not item then return true end
    if item.count ~= nil and item.count <= 0 then return true end
    if item.maxDamage and item.maxDamage > 0 and item.damage then
        return item.damage >= item.maxDamage
    end
    return false
end

-- Apply 1 durability damage and shatter/remove the tool if it reaches 0 durability
local function damageAndBreakTool(player, heldItem)
    if not heldItem then return false end

    -- Skip durability loss if player is in Creative mode
    if player.isCreative and player.isCreative() then
        return false
    end

    -- Apply 1 point of durability damage
    if heldItem.damageItem then
        heldItem.damageItem(1, player)
    elseif player.damageHeldItem then
        player.damageHeldItem(1)
    elseif heldItem.damage ~= nil and heldItem.maxDamage and heldItem.maxDamage > 0 then
        heldItem.damage = heldItem.damage + 1
    end

    -- Check if the tool just hit or exceeded its max durability
    if isToolBroken(heldItem) then
        if heldItem.breakItem then
            heldItem.breakItem(player)
        elseif player.breakHeldItem then
            player.breakHeldItem()
        else
            -- Fallback: play item break sound and clear the main-hand slot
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
        return true -- Signals that the tool broke
    end

    return false
end

-- Main block-break event hook
events.on("block_break", function(event)
    if isMining then return end

    local player = event.player
    local world = event.world
    local block = event.block

    if not player or not world or not block then return end

    local targetClean = normalizeBlockName(block.name or block.id)
    if not isAllowedBlock(targetClean) then
        return
    end

    local heldItem = player.getHeldItem and player.getHeldItem() or nil
    local hasDamageableTool = heldItem and heldItem.maxDamage and heldItem.maxDamage > 0

    -- If holding a damageable tool that already broke on the very first block, stop immediately
    if hasDamageableTool and isToolBroken(heldItem) then
        return
    end

    isMining = true

    local connected = getConnectedBlocks(world, block.x, block.y, block.z, targetClean)

    for _, pos in ipairs(connected) do
        -- Break the next connected block and drop its items
        world.breakBlock(pos.x, pos.y, pos.z, true, player)

        -- Damage the tool; if this block breaks the tool, destroy it and stop mining the vein
        if hasDamageableTool then
            local brokeNow = damageAndBreakTool(player, heldItem)
            if brokeNow then
                break
            end
        end
    end

    isMining = false
end)
