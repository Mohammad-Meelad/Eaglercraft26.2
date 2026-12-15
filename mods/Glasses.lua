-- name: Glasses
-- id: glasses
-- version: 2.1.0
-- author: Meelad
-- description: Adds One Glass (8 iron ingots around 1 glass pane) and Glasses (One Glass + dye + One Glass in the middle row). The dye picks the color. Right-click Glasses to wear them.
-- permissions: commands

local DYES = {
    { id = "white", name = "White", color = 16383998 },
    { id = "orange", name = "Orange", color = 16351261 },
    { id = "magenta", name = "Magenta", color = 13061821 },
    { id = "light_blue", name = "Light Blue", color = 3847130 },
    { id = "yellow", name = "Yellow", color = 16701501 },
    { id = "lime", name = "Lime", color = 8439583 },
    { id = "pink", name = "Pink", color = 15961002 },
    { id = "gray", name = "Gray", color = 4673362 },
    { id = "light_gray", name = "Light Gray", color = 10329495 },
    { id = "cyan", name = "Cyan", color = 1481884 },
    { id = "purple", name = "Purple", color = 8991416 },
    { id = "blue", name = "Blue", color = 3949738 },
    { id = "brown", name = "Brown", color = 8606770 },
    { id = "green", name = "Green", color = 6192150 },
    { id = "red", name = "Red", color = 11546150 },
    { id = "black", name = "Black", color = 1908001 }
}

-- One Glass: 8 iron ingots around 1 glass pane.
items.register("one_glass", {
    name = "One Glass",
    texture = "minecraft:block/glass",
    tooltip = "8 iron ingots and 1 glass pane"
})

recipes.shaped({
    pattern = { "III", "IGI", "III" },
    key = { I = "minecraft:iron_ingot", G = "minecraft:glass_pane" },
    result = "one_glass"
})

-- Glasses: One Glass + dye + One Glass in the middle row.
local function addGlasses(dye)
    local itemId = dye.id .. "_glasses"
    local itemName = dye.name .. " Glasses"

    items.register(itemId, {
        name = itemName,
        texture = "minecraft:block/" .. dye.id .. "_stained_glass",
        tooltip = { "One Glass + " .. dye.name .. " dye + One Glass", "Right-click to wear" },
        onUse = function()
            commands.run("clear @s glasses:" .. itemId .. " 1")
            commands.run("give @s minecraft:leather_helmet[minecraft:custom_name={text:\""
                .. itemName
                .. "\",italic:false},minecraft:dyed_color="
                .. dye.color
                .. ",minecraft:lore=[{text:\"Tinted glass\",italic:true,color:\"gray\"}]] 1")
            sound.play("minecraft:item.armor.equip_leather", 1, 1)
        end
    })

    recipes.shaped({
        pattern = { "GDG" },
        key = { G = "one_glass", D = "minecraft:" .. dye.id .. "_dye" },
        result = itemId
    })
end

for _, dye in ipairs(DYES) do
    addGlasses(dye)
end
