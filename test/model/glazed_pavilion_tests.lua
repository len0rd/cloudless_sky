local cute = require("cloudless_sky.extern.cute")
local EndGameBonus = require("cloudless_sky.model.end_game_bonus")
local GameRules = require("cloudless_sky.model.game_rules")
local HeadlessMatch = require("cloudless_sky.bot.headless_match")
local Player = require("cloudless_sky.model.player")
local TileType = require("cloudless_sky.model.tile_type")

local ORANGE = GameRules.DEFAULTS.GLAZED_ORANGE_RULES
local PURPLE = GameRules.DEFAULTS.GLAZED_PURPLE_RULES
local BASE = GameRules.DEFAULTS.BASE_GAME_RULES

--- @return Player a player with \p rules' mat
local function newPlayer(rules)
    return Player(rules.playerMat.stars, rules.startScore, "p", rules.bonusSurrounds.spaces)
end

--- Fill every slot around bonus spaces \p idxs on \p player's mat (any tile that fits)
local function surround(player, idxs)
    local mat = player.mat
    for _, idx in ipairs(idxs) do
        for _, slot in ipairs(mat:bonusAt(idx).slots) do
            local star = mat:getStar(slot[1])
            if not star:isOccupied(slot[2]) then
                for _, tileType in ipairs(TileType.ORDERED) do
                    if star:isTileTypeAllowedInSlot(tileType, slot[2]) then
                        mat:placeTile(tileType, slot[1], slot[2])
                        break
                    end
                end
            end
        end
    end
end

--- @return table|nil the structures bonus in \p bonuses
local function structures(bonuses)
    for _, bonus in ipairs(bonuses) do
        if bonus.kind == EndGameBonus.KIND.STRUCTURES then
            return bonus
        end
    end
    return nil
end

notion("Glazed orange: base outer stars, a set-color center costing 1-6, fountains worth 1", function()
    for ii = 1, 6 do
        check(ORANGE.playerMat.stars[ii].type).is(BASE.playerMat.stars[ii].type)
        check(table.concat(ORANGE.playerMat.stars[ii].cost, ",")).is(table.concat(BASE.playerMat.stars[ii].cost, ","))
    end
    local center = ORANGE.playerMat.stars[7]
    check(center.type).is("MULTI_STATIC")
    check(table.concat(center.cost, ",")).is("1,2,3,4,5,6")
    check(table.concat(center.color, ",")).is("PURPLE,GREEN,ORANGE,YELLOW,BLUE,RED")
    check(GameRules.bonusTiles(ORANGE, "fountain")).is(1)
    check(ORANGE.endGameBonus.starCompletion.MULTI_STATIC).is(15)
    check(ORANGE.endGameBonus.structureSet).is(15)
    check(table.concat(ORANGE.wildPerRound, ",")).is(table.concat(BASE.wildPerRound, ","))
    -- the base game's rules are untouched
    check(BASE.bonusSurrounds.enabled.fountain).is(false)
    check(BASE.endGameBonus.structureSet == nil).is(true)
    check(BASE.endGameBonus.starCompletion.MULTI).is(12)
end)

notion("Glazed purple: mono outer stars, center all 3s, its own wilds, star and number points", function()
    for ii = 1, 6 do
        check(PURPLE.playerMat.stars[ii].type).is("MONO")
    end
    local center = PURPLE.playerMat.stars[7]
    check(center.type).is("MULTI_STATIC")
    check(table.concat(center.cost, ",")).is("3,3,3,3,3,3")
    check(table.concat(center.color, ",")).is("ORANGE,RED,BLUE,YELLOW,GREEN,PURPLE")
    check(table.concat(PURPLE.wildPerRound, ",")).is("ORANGE,RED,BLUE,YELLOW,GREEN,PURPLE")
    local stars = PURPLE.endGameBonus.starCompletion
    check(stars.MULTI_STATIC).is(15)
    check(stars.PURPLE .. stars.GREEN .. stars.YELLOW .. stars.BLUE .. stars.RED .. stars.ORANGE).is("141516171820")
    local numbers = PURPLE.endGameBonus.slotCompletion
    check(numbers[1] .. "," .. numbers[2] .. "," .. numbers[3] .. "," .. numbers[4]).is("3,6,18,12")
    check(PURPLE.endGameBonus.structureSet).is(12)
    check(GameRules.bonusTiles(PURPLE, "fountain")).is(1)
end)

notion("The center star only takes each space's set color", function()
    local star = newPlayer(ORANGE).mat:getStar(7)
    check(star:isTileTypeAllowedInSlot("PURPLE", 1)).is(true)
    check(star:isTileTypeAllowedInSlot("RED", 1)).is(false)
    check(star:isTileTypeAllowedInSlot("RED", 6)).is(true)
end)

notion("Structure sets: one per pillar + statue + window + fountain, each structure used once", function()
    local player = newPlayer(ORANGE)
    check(structures(EndGameBonus.forPlayer(ORANGE, player)) == nil).is(true)
    -- pillar 1, statue 9, window 15, fountain 22: one set
    surround(player, { 1, 9, 15, 22 })
    local bonus = structures(EndGameBonus.forPlayer(ORANGE, player))
    check(bonus.sets).is(1)
    check(bonus.points).is(15)
    -- a second pillar and statue don't make another set without a window and fountain
    surround(player, { 4, 11 })
    check(structures(EndGameBonus.forPlayer(ORANGE, player)).sets).is(1)
    surround(player, { 17, 24 })
    bonus = structures(EndGameBonus.forPlayer(ORANGE, player))
    check(bonus.sets).is(2)
    check(bonus.points).is(30)
    check(#bonus.slots > 0).is(true)
    -- purple side: 12 a set
    check(structures(EndGameBonus.forPlayer(PURPLE, player)).points).is(24)
    -- not part of the base game
    check(structures(EndGameBonus.forPlayer(BASE, player)) == nil).is(true)
end)

notion("Structure sets show in the bonus reference and describe themselves", function()
    local found = structures(EndGameBonus.reference(ORANGE))
    check(found.points).is(15)
    check(EndGameBonus.describe(found):find("Set of 4 structures", 1, true) ~= nil).is(true)
    check(EndGameBonus.describe({ kind = "structures", sets = 2, points = 30 })).is("2 sets of 4 structures = 30 pts")
    check(structures(EndGameBonus.reference(BASE)) == nil).is(true)
end)

notion("Bots play whole Glazed Pavilion games on both sides (2-4 players)", function()
    for _, rules in ipairs({ ORANGE, PURPLE }) do
        for numPlayers = 2, 4 do
            local names = {}
            for ii = 1, numPlayers do
                names[ii] = "p" .. ii
            end
            local result = HeadlessMatch.play({ seed = 40 + numPlayers, playerNames = names, rules = rules, checkInvariants = true })
            check(#result.scores).is(numPlayers)
        end
    end
end)

notion("The bonus reference lists only the star types a rule set's mat can complete", function()
    local function starTypes(rules)
        local types = {}
        for _, bonus in ipairs(EndGameBonus.reference(rules)) do
            if bonus.kind == EndGameBonus.KIND.STAR then
                types[bonus.starType] = true
            end
        end
        return types
    end
    for _, rules in ipairs({ ORANGE, PURPLE }) do
        local types = starTypes(rules)
        check(types.MULTI_STATIC).is(true)
        check(types.MULTI == nil).is(true)
        for _, color in ipairs(TileType.ORDERED) do
            check(types[color]).is(true)
        end
    end
    -- the base game's center is a multicolor star
    local base = starTypes(BASE)
    check(base.MULTI).is(true)
    check(base.MULTI_STATIC == nil).is(true)
end)
