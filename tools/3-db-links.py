"""Missing quest links from QuestieDB 1.1.14 for QuestJunkSweeper 0.5.2 (index 1.1.0), plus 2 reusable keeps.
Usage: python3 -I <this> <QuestJunkSweeper folder>"""
import sys
d=sys.argv[1]; T='LOCAL PATCH (db-links)'
def put(n,body):
    p=f'{d}/{n}.lua'; s=open(p,encoding='utf-8',newline='').read(); h=f'Q.{n} = {{'
    if T in s: sys.exit('already patched')
    assert s.count(h)==1; return p,s.replace(h,h+'\n    -- '+T+'\n'+body)
assert '"version": "1.1.0"' in open(d+'/ItemQuestIndex.lua').read() or 'v1.1.0' in open(d+'/ItemQuestIndex.lua').read(), 'addon index changed; regenerate'
a=put('ItemQuestOverrides',r"""    [5388] = { quests = { 1045 } }, -- Ran Bloodtooth's Skull
    [6074] = { quests = { 96222 } }, -- War Horn Mouthpiece
    [8244] = { quests = { 93685, 93686 } }, -- Flawless Draenethyst Sphere
    [9319] = { quests = { 2932 } }, -- Nimboya's Laden Pike
    [10687] = { quests = { 3568 } }, -- Empty Vial Labeled #1
    [10688] = { quests = { 3568 } }, -- Empty Vial Labeled #2
    [10689] = { quests = { 3568 } }, -- Empty Vial Labeled #3
    [10690] = { quests = { 3568 } }, -- Empty Vial Labeled #4
    [13180] = { quests = { 97179 } }, -- Stratholme Holy Water
    [18335] = { quests = { 97184, 98685 } }, -- Pristine Black Diamond
    [18752] = { quests = { 97176 } }, -- Exorcism Censer
    [18753] = { quests = { 97180, 97182 } }, -- Arcanite Barding
    [18775] = { quests = { 97182 } }, -- Manna-Enriched Horse Feed
    [18792] = { quests = { 97183, 97185 } }, -- Blessed Arcanite Barding
    [18880] = { quests = { 97169 } }, -- Darkreaver's Head
    [21928] = { quests = { 84148, 84149, 84150, 84151, 84152, 84153, 84154, 97447 } }, -- Winterspring Blood Sample
    [21986] = { quests = { 84189 } }, -- Banner of Provocation
    [22047] = { quests = { 84179, 84180, 84181, 84182, 84183, 84184, 84185, 84186, 84187, 84188, 84190, 84191, 84192, 84193, 84194, 97413, 97449 } }, -- Top Piece of Lord Valthalak's Amulet
    [22381] = { quests = { 84155, 84156, 84157, 84158, 84159, 84160, 84161, 84162, 97411 } }, -- Silithus Venom Sample
    [211273] = { quests = { 78830 } }, -- Trapped Critter
    [213562] = { quests = { 93176 } }, -- Bug Catching Net
    [213563] = { quests = { 93176 } }, -- Field Guide
    [216956] = { quests = { 79939 } }, -- Torn Letter
    [217161] = { quests = { 95385 } }, -- Torn Mystical Scroll
    [217609] = { quests = { 80453 } }, -- Talisman of Kazdor
    [217737] = { quests = { 80454 } }, -- Modified Talisman
    [219488] = { quests = { 81826 } }, -- Star-Touched Dragonegg
    [219490] = { quests = { 81830 } }, -- Elunar Relic
    [219491] = { quests = { 81832 } }, -- Dreampearl
    [219518] = { quests = { 81864 } }, -- Harpy Screed
    [219519] = { quests = { 81863 } }, -- Mad Keeper's Notes
    [219520] = { quests = { 81861 } }, -- Moonglow Dragonegg
    [219928] = { quests = { 81789 } }, -- Intelligence Report: Agol'watha
    [219937] = { quests = { 81817 } }, -- Intelligence Report: Shaol'watha
    [219938] = { quests = { 81820 } }, -- Intelligence Report: Skulk Rock
    [219957] = { quests = { 81858 } }, -- Intelligence Report: Oneiros
    [219958] = { quests = { 81859 } }, -- Intelligence Report: Twin Colossals
    [219959] = { quests = { 81860 } }, -- Intelligence Report: Ruins of Ravenwind
    [221519] = { quests = { 82135 } }, -- Mannoroc Orb
    [226404] = { quests = { 83934 } }, -- Tarnished Undermine Real
    [226698] = { quests = { 84211 } }, -- Vertically Composited Patch Hampler
    [226699] = { quests = { 84211 } }, -- Brass-fitted Flam-Tamp Flange
    [226856] = { quests = { 84137 } }, -- Guided Buoyancy Accelerant
    [227285] = { quests = { 84212 } }, -- Fantastic Inventions
    [227689] = { quests = { 84319 } }, -- Partially-Digested Plate Armor
    [235334] = { quests = { 86777 } }, -- Feardred's Amulet
    [235470] = { quests = { 86926 } }, -- Satyrweed
    [235471] = { quests = { 86926 } }, -- Fel Mote
    [235472] = { quests = { 86927 } }, -- Legashi Firewater
    [235509] = { quests = { 86812 } }, -- Satyrweed Tincture
    [235510] = { quests = { 86813 } }, -- Bramblesnap's Panacea
    [235518] = { quests = { 86814 } }, -- Timbermaw War Banner
    [235645] = { quests = { 86925 } }, -- Legashi Firewater Recipe
    [236631] = { quests = { 87346 } }, -- Bloodmaw's Basher
    [248975] = { quests = { 92959 } }, -- Seed of the Ancients
    [249692] = { quests = { 92065 } }, -- Head of Varrox Bleakhoof
    [249693] = { quests = { 92066 } }, -- Totem of Ursol
    [249694] = { quests = { 92066 } }, -- Totem of Ursoc
    [249698] = { quests = { 92070 } }, -- Feathered Charm Necklace
    [250725] = { quests = { 92009 } }, -- Crate of Exotic Parts
    [254392] = { quests = { 92743 } }, -- Conqueror's Helm
    [254663] = { quests = { 92844 } }, -- Gently Cursed Bone
    [254840] = { quests = { 92847 } }, -- Imbued Tears
    [254841] = { quests = { 92847 } }, -- Petrified Bark
    [254842] = { quests = { 92873 } }, -- Well Cursed Bone
    [255662] = { quests = { 96018 } }, -- Mana Sieve
    [255667] = { quests = { 96018 } }, -- Coalesced Mana Crystal
    [255875] = { quests = { 93037 } }, -- Necromantic Garb
    [255878] = { quests = { 93044 } }, -- Tear of Theradras
    [255945] = { quests = { 93041 } }, -- Accursed Skull
    [256058] = { quests = { 93045 } }, -- Uthek's Staff
    [256061] = { quests = { 93045 } }, -- Uthek's Draenethyst Staff
    [256892] = { quests = { 93129 } }, -- Stolen Supplies
    [258323] = { quests = { 93406 } }, -- Missing Mail
    [259229] = { quests = { 93546 } }, -- Vindael's Spectral Pickaxe
    [259268] = { quests = { 93547 } }, -- Bag of Thorn Seeds
    [260237] = { quests = { 93606 } }, -- Virulent Blood of Agamaggan
    [260245] = { quests = { 93606 } }, -- Vibrant Flower
    [262803] = { quests = { 93834 } }, -- Burrow Beetle Bits
    [262816] = { quests = { 93833 } }, -- Intact Owl Body
    [263029] = { quests = { 93830 } }, -- Empty Waterskin
    [263030] = { quests = { 93830 } }, -- Filled Hyjal Waterskin
    [265821] = { quests = { 94748, 94888 } }, -- Twilight Key
    [266148] = { quests = { 94829 } }, -- Farmers' Mementos
    [267079] = { quests = { 90647, 92169 } }, -- Staff of the Mountain
    [268507] = { quests = { 95107 } }, -- Broken Staff
    [269944] = { quests = { 93747 } }, -- Bag of Enchanted Seeds
    [269998] = { quests = { 95611 } }, -- Sacred Stag Bundle
    [270301] = { quests = { 93521 } }, -- Ve'han's Research Notes
    [270865] = { quests = { 98824 } }, -- Titan Relic
    [271629] = { quests = { 95951 } }, -- Wood Bundle
    [271879] = { quests = { 96003 } }, -- Eye of Endless Influence
    [271882] = { quests = { 96018 } }, -- Pile of Pylon Parts
    [271892] = { quests = { 96027 } }, -- Good Rock
    [271992] = { quests = { 96060 } }, -- Phantasmal Blade
    [272017] = { quests = { 96075 } }, -- Nefarion's Remit
    [272018] = { quests = { 96075 } }, -- Overseer's License
    [272019] = { quests = { 96075 } }, -- Bronzebeard Wedding Contract
    [272020] = { quests = { 96076 } }, -- Felvine Seed
    [272021] = { quests = { 96076 } }, -- Ancient Memento
    [272022] = { quests = { 96076 } }, -- Earthstone Diamond Pinky Ring
    [272026] = { quests = { 96088 } }, -- Ysera's Tear
    [272027] = { quests = { 96088 } }, -- Mark of Xavius
    [272028] = { quests = { 96088 } }, -- Freya's Sigil
    [273050] = { quests = { 96246 } }, -- Blackmaw Pouch
    [273296] = { quests = { 96435 } }, -- Bag of Ashen Warlock Bones
    [273323] = { quests = { 95316 } }, -- Slimy Pinecone
    [273857] = { quests = { 96303 } }, -- Enchanted Branch
    [273883] = { quests = { 96332 } }, -- Ca'zass's Head
    [274151] = { quests = { 93444 } }, -- Tender Nightsaber Haunch
    [274162] = { quests = { 93444 } }, -- Venom-dripping Heart
    [274373] = { quests = { 95273 } }, -- Barkskin Purification Tonic
    [274414] = { quests = { 95379 } }, -- Pristine Fel-Slime Crystal
    [274795] = { quests = { 92102, 93551, 96550 } }, -- Embroidered Scabbard
    [274958] = { quests = { 96601 } }, -- Especially Delicious Berries
    [275706] = { quests = { 96786 } }, -- Syndicate Uniform
    [275991] = { quests = { 96979 } }, -- Galvinquam's Drinking Gourd
    [276783] = { quests = { 97185 } }, -- Spirit of Retribution
    [276785] = { quests = { 97185 } }, -- Danitha's Satchel
    [278515] = { quests = { 97663 } }, -- Mus'hale's Stolen Supplies
    [278836] = { quests = { 97883 } }, -- Head of Rend Blackhand
    [279415] = { quests = { 8961 } }, -- Ash of Asharell
    [284844] = { quests = { 95682 } }, -- Dragonmaw Dispatch
    [286648] = { quests = { 99258 } }, -- Depleted Crystal Heart
""")
b=put('ItemKeepOverrides',"""    [11078] = { source = "Blackrock Depths vault", owner = "local" }, -- Relic Coffer Key
    [21986] = { source = "Blackrock Depths arena", owner = "local" }, -- Banner of Provocation
""")
for p,s in (a,b): open(p,'w',encoding='utf-8',newline='').write(s)
print('patched')
