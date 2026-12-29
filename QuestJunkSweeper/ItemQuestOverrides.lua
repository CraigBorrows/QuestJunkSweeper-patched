local _, Q = ...

-- Hand-maintained quest links absent from ItemQuestIndex.lua.
Q.ItemQuestOverrides = {
    -- LOCAL PATCH (item-fixes)
    -- Upper/Lower/Middle Map Fragment combine into 9254, which starts Cuergo's Gold.
    [9251] = { quests = { 2882 } },
    [9252] = { quests = { 2882 } },
    [9253] = { quests = { 2882 } },
    -- Unfinished Masterwork Sword: objective of quest 93450 (Phantasmal Problems).
    -- https://www.wowhead.com/forever/item=258734/unfinished-masterwork-sword
    -- https://www.wowhead.com/forever/quest=93450/phantasmal-problems
    [258734] = { quests = { 93450 } },
}
