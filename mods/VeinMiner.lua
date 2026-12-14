-- name: VeinMiner 26.4
-- id: veinminer
-- version: 1.5.0
-- author: Meelad
-- description: Automatically breaks connected ores, logs, and ice only (never dirt, grass, or stone) and damages your tool.
-- permissions: commands

local MAX_BLOCKS = 64

-- ONLY these exact blocks will ever trigger VeinMiner (no dirt, grass, stone, or leaves)
local ALLOWED_BLOCKS = {
    -- Ores
    ["minecraft:coal_ore"] = true,
    ["minecraft:deepslate_coal_ore"] = true,
    ["minecraft:iron_ore"] = true,
    ["minecraft:deepslate_iron_ore"] = true,
    ["minecraft:copper_ore"] = true,
    ["minecraft:deepslate_copper_ore"] = true,
    ["minecraft:gold_ore"] = true,
    ["minecraft:deepslate_gold_ore"] = true,
    ["minecraft:nether_gold_ore"] = true,
    ["minecraft:redstone_ore"] = true,
    ["minecraft:deepslate_redstone_ore"] = true,
    ["minecraft:emerald_ore"] = true,
    ["minecraft:deepslate_emerald_ore"] = true,
    ["minecraft:lapis_ore"] = true,
    ["minecraft:deepslate_lapis_ore"] = true,
    ["minecraft:diamond_ore"] = true,
    ["minecraft:deepslate_diamond_ore"] = true,
    ["minecraft:nether_quartz_ore"] = true,
    ["minecraft:ancient_debris"] = true,

    -- All Logs & Wood (including Spruce)
    ["minecraft:oak_log"] = true,
    ["minecraft:spruce_log"] = true,
    ["minecraft:birch_log"] = true,
    ["minecraft:jungle_log"] = true,
    ["minecraft:acacia_log"] = true,
    ["minecraft:dark_oak_log"] = true,
    ["minecraft:mangrove_log"] = true,
    ["minecraft:cherry_log"] = true,
    ["minecraft:pale_oak_log"] = true,
    ["minecraft:crimson_stem"] = true,
    ["minecraft:warped_stem"] = true,
    ["minecraft:oak_wood"] = true,
    ["minecraft:spruce_wood"] = true,
    ["minecraft:birch_wood"] = true,
    ["minecraft:jungle_wood"] = true,
    ["minecraft:acacia_wood"] = true,
    ["minecraft:dark_oak_wood"] = true,
    ["minecraft:mangrove_wood"] = true,
    ["minecraft:cherry_wood"] = true,
    ["minecraft:pale_oak_wood"] = true,

    -- Ice
    ["minecraft:packed_ice"] = true,
    ["minecraft:blue_ice"] = true
}

local function normalizeId(raw)
    if type(raw) == "table" then
        raw = raw.id or raw.name or ""
    end
    if type(raw) ~= "string" then return "" end
    local id = string.match(raw, "^([^%[]+)") or raw
    if id ~= "" and not string.find(id, ":") then
        id = "minecraft:" .. id
    end
    return id
end

local isVeinMining = false

on("block_break", function(e)
    if isVeinMining then return end

    local targetId = normalizeId(e.block)
    if not ALLOWED_BLOCKS[targetId] then
        return
    end

    local gamemode = player.gamemode()
    local isSurvival = (gamemode == "survival" or gamemode == "adventure")
    local tool = player.heldItem()
    local hasDurability = (tool ~= nil and tool.maxDamage ~= nil and tool.maxDamage > 0)

    -- Cap max blocks so the tool stops at 1 durability instead of shattering
    local allowedBreaks = MAX_BLOCKS
    if isSurvival and hasDurability then
        local remaining = tool.maxDamage - tool.damage - 1
        if remaining <= 0 then
            return
        end
        if remaining < allowedBreaks then
            allowedBreaks = remaining
        end
    end

    isVeinMining = true

    local queue = {{x = e.x, y = e.y, z = e.z}}
    local visited = {}
    visited[e.x .. "," .. e.y .. "," .. e.z] = true

    local brokenCount = 0

    while #queue > 0 and brokenCount < allowedBreaks do
        local curr = table.remove(queue, 1)

        for dx = -1, 1 do
            for dy = -1, 1 do
                for dz = -1, 1 do
                    if not (dx == 0 and dy == 0 and dz == 0) then
                        local nx, ny, nz = curr.x + dx, curr.y + dy, curr.z + dz
                        local key = nx .. "," .. ny .. "," .. nz

                        if not visited[key] then
                            visited[key] = true
                            local neighborId = normalizeId(world.block(nx, ny, nz))
                            if neighborId == targetId then
                                brokenCount = brokenCount + 1
                                if brokenCount <= allowedBreaks then
                                    table.insert(queue, {x = nx, y = ny, z = nz})
                                    commands.run("setblock " .. nx .. " " .. ny .. " " .. nz .. " air destroy")
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Apply proportional durability damage to held tool
    if brokenCount > 0 and isSurvival and hasDurability then
        local updatedTool = player.heldItem()
        if updatedTool and updatedTool.id == tool.id then
            local newDamage = updatedTool.damage + brokenCount
            if newDamage >= updatedTool.maxDamage then
                commands.run("item replace entity @s weapon.mainhand with air")
            else
                commands.run("item replace entity @s weapon.mainhand with " .. updatedTool.id .. "[minecraft:damage=" .. newDamage .. "]")
            end
        end
    end

    isVeinMining = false
end)
