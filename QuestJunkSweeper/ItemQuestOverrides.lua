local _, Q = ...

-- Hand-maintained quest links absent from ItemQuestIndex.lua.
Q.ItemQuestOverrides = {
    -- Unfinished Masterwork Sword: objective of quest 93450 (Phantasmal Problems).
    -- https://www.wowhead.com/forever/item=258734/unfinished-masterwork-sword
    -- https://www.wowhead.com/forever/quest=93450/phantasmal-problems
    [258734] = { quests = { 93450 } },
}
