local _, Q = ...

-- Hand-maintained obsolete conditions, never generated or inferred from reports.
-- Format: [itemID] = { when = "completed" | "accepted", quest = ID,
-- source = "https://www.wowhead.com/forever/item=ID",
-- owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/110#issuecomment-ID" }.
-- Alternatively use quests = { ID, ID, ... } (2–8 unique IDs), never both fields.
-- For when = "always", omit both quest fields; any known use still protects.
-- Any one quest meeting when makes the condition true; otherwise keep.
-- Quest-based entries replace generated links. Always retains all usage protection.
-- Maintained and live protection still applies to every condition.
-- source documents the evidence; owner links the explicit per-item confirmation.
Q.ItemObsoleteOverrides = {
    -- LOCAL PATCH (item-fixes)
    -- Bethor's Potion: only counters Thule Ravenclaw's hex; done after Assault on Fenris Isle.
    [3251] = { when = "completed", quest = 442, source = "https://warcraft.wiki.gg/wiki/Bethor%27s_Potion", owner = "local" },
    -- Owner-bestaetigt keine Funktion; Evidenzverdikt UNKLAR (Owner-Ausnahme, Issue 185).
    [3711] = { when = "always", source = "https://www.wowhead.com/forever/item=3711/belamoores-research-journal", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/186#issuecomment-50034" },
    -- Translated Letter: reward from quest 252; confirmed safe after completion.
    [3248] = { when = "completed", quest = 252, source = "https://www.wowhead.com/forever/item=3248", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/110#issuecomment-33469" },
    -- Skonk's List: provided by quest 79677; confirmed safe after acceptance.
    -- disabled locally: [283389] = { when = "accepted", quest = 79677, source = "https://www.wowhead.com/forever/item=283389", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/110#issuecomment-33469" },
    -- Crystal Pylon User's Manual: reward from quest 4321 (Making Sense of It); confirmed safe after completion.
    [11482] = { when = "completed", quest = 4321, source = "https://www.wowhead.com/forever/item=11482", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/147#issuecomment-38307" },
    -- Lost Shipping Crate: provided for four alternative quests of which only one can be completed; confirmed safe after completing any one of them.
    [276067] = { when = "completed", quests = { 93443, 94841, 94895, 94930 }, source = "https://www.wowhead.com/forever/item=276067", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/147#issuecomment-38307" },
    -- Beacon Torch: provided for faction alternatives 5097 and 5098; confirmed safe after completing either quest.
    [12815] = { when = "completed", quests = { 5097, 5098 }, source = "https://www.wowhead.com/forever/item=12815", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/157#issuecomment-41566" },
    -- Lamora's Key: owner-confirmed safe to delete after completion of quest 95124; Wowhead evidence verdict was UNKLAR, owner exception.
    [268520] = { when = "completed", quest = 95124, source = "https://www.wowhead.com/forever/item=268520", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/164#issuecomment-43433" },
    -- Mason's Note: provided by quest 96337; no item turn-in, owner-confirmed safe after acceptance (evidence #193).
    -- Quest: https://www.wowhead.com/forever/quest=96337/more-valuable-than-gold
    [274077] = { when = "accepted", quest = 96337, source = "https://www.wowhead.com/forever/item=274077/masons-note", owner = "https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/193#issuecomment-53368" },
}
