-- name: Glasses
-- id: glasses
-- version: 1.0.0
-- author: Meelad
-- description: Gives you tinted "Glasses" when you pay 8 iron ingots and 1 glass pane. Use /glasses red, /glasses blue, /glasses green, /glasses yellow, /glasses orange, /glasses purple, /glasses pink, /glasses black, /glasses white or /glasses clear.
-- permissions: commands

-- A mod cannot add a real new item, a model, a texture or a crafting table recipe.
-- So this mod uses a leather helmet: tinted, renamed "Glasses", and it takes the
-- same 8 iron + 1 glass pane from your inventory as the recipe you described.

local COLORS = {
    red = 11546150,
    blue = 3949738,
    green = 6192150,
    yellow = 16701501,
    orange = 16351261,
    purple = 8991416,
    pink = 15961002,
    black = 1908001,
    white = 16383998,
    clear = 8606770
}

local used = {}

local function run(cmd)
    if commands and commands.run then
        commands.run(cmd)
    end
end

local function makeGlasses(colorName)
    local color = COLORS[colorName]
    if color == nil then
        return false
    end
    local held = nil
    if player and player.heldItem then
        held = player.heldItem()
    end
    local hasIron = true
    local hasPane = true
    -- Count what the player carries, then take it.
    local okIron, ironCount = pcall(function()
        return inventory and inventory.count and inventory.count("minecraft:iron_ingot") or 0
    end)
    local okPane, paneCount = pcall(function()
        return inventory and inventory.count and inventory.count("minecraft:glass_pane") or 0
    end)
    if not okIron or ironCount < 8 then hasIron = false end
    if not okPane or paneCount < 1 then hasPane = false end
    if not hasIron or not hasPane then
        run("tellraw @s {\"text\":\"Glasses need 8 iron ingots and 1 glass pane.\",\"color\":\"red\"}")
        return false
    end
    run("clear @s minecraft:iron_ingot 8")
    run("clear @s minecraft:glass_pane 1")
    run("give @s minecraft:leather_helmet[minecraft:custom_name='{\"text\":\"Glasses\",\"italic\":false}',minecraft:dyed_color=" .. color .. ",minecraft:lore=['{\"text\":\"Tinted glass\",\"italic\":true,\"color\":\"gray\"}']] 1")
    run("tellraw @s {\"text\":\"You made a pair of Glasses.\",\"color\":\"green\"}")
    return true
end

local function onChat(e)
    local msg = nil
    if type(e) == "table" then
        msg = e.message or e.text or e.msg
    end
    if type(msg) ~= "string" then return end
    local color = string.match(msg, "^/glasses%s+(%a+)$")
    if not color then
        if msg == "/glasses" then
            run("tellraw @s {\"text\":\"Use /glasses red, blue, green, yellow, orange, purple, pink, black, white or clear\",\"color\":\"gray\"}")
        end
        return
    end
    makeGlasses(string.lower(color))
end

local registered = false
for _, name in ipairs({ "player_chat", "chat_message", "chat" }) do
    local ok = pcall(function()
        on(name, onChat)
    end)
    if ok then
        registered = true
        break
    end
end

if not registered and type(chat) == "table" and chat.on then
    pcall(function()
        chat.on("message", onChat)
    end)
end
