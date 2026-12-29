local _, Q = ...

-- Hand-maintained display text only; never classification or report evidence.
-- source cites the item; owner links the explicit confirmation of both texts.
Q.ItemTooltipHints = {
    -- Rune of Opening: item-use note supplied by the owner, not a quest link.
    [3745] = { en = "Not a quest item. Opens chests around Dalaran.", de = "Kein Questgegenstand. Öffnet Kisten um Dalaran.", source = "https://www.wowhead.com/forever/item=3745", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/156#issuecomment-41746" },
    -- Cache of Mau'ari
    [12384] = { en = "Needed for the Juju buffs (Might, Power, ...). Keep it in your inventory.", de = "Wird für die Juju-Buffs (Might, Power usw.) benötigt. Im Inventar behalten.", source = "https://www.wowhead.com/forever/item=12384", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/135#issuecomment-38107" },
    -- Goblin Transponder
    [9173] = { en = "Needed for the goblin transport from Booty Bay to Gnomeregan. Can be re-obtained next to the teleporter if lost.", de = "Wird für den Goblin-Transport von Booty Bay nach Gnomeregan benötigt. Kann neben dem Teleporter neu geholt werden.", source = "https://www.wowhead.com/forever/item=9173", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/135#issuecomment-38107" },
}
