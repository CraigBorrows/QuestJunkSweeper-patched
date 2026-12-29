local _, Q = ...

-- Explicit owner decisions: protect these items, never add quest links.
Q.ItemKeepOverrides = {
    -- LOCAL PATCH (db-links)
    [11078] = { source = "Blackrock Depths vault", owner = "local" }, -- Relic Coffer Key
    [21986] = { source = "Blackrock Depths arena", owner = "local" }, -- Banner of Provocation

    -- LOCAL PATCH (item-fixes)
    [17191] = { source = "Maraudon portal", owner = "local" }, -- Scepter of Celebras
    [276561] = { source = "https://wowfwiki.com/wiki/Black_Tome", owner = "local" }, -- Black Tome
    -- Rune of Opening
    [3745] = { source = "https://www.wowhead.com/forever/item=3745", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/156#issuecomment-41746" },
    -- Goblin Transponder
    [9173] = { source = "https://www.wowhead.com/forever/item=9173", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/135#issuecomment-38107" },
    -- Security DELTA Data Access Card: engineer recipe use, no quest relevance; owner requested exclusion.
    [9327] = { source = "https://www.wowhead.com/forever/item=9327", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/164#issuecomment-43433" },
    -- Gahz'ridian Detector
    [9978] = { source = "https://www.wowhead.com/forever/item=9978", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/156#issuecomment-41746" },
    -- Cache of Mau'ari
    [12384] = { source = "https://www.wowhead.com/forever/item=12384", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/156#issuecomment-41746" },
}
