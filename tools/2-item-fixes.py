"""Local item corrections for QuestJunkSweeper 0.5.2. Usage: python3 -I <this> <QuestJunkSweeper folder>"""
import sys,re
d=sys.argv[1]; T='LOCAL PATCH (item-fixes)'
F={n:open(f'{d}/{n}.lua',encoding='utf-8',newline='').read() for n in('ItemKeepOverrides','ItemQuestOverrides','ItemObsoleteOverrides','ItemTooltipHints')}
if any(T in s for s in F.values()): sys.exit('already patched')
def add(n,table,body):
    head=f'Q.{table} = {{'; assert F[n].count(head)==1,n
    F[n]=F[n].replace(head,head+f'\n    -- {T}\n'+body.strip('\n'))
def absent(n,*ids):
    for i in ids: assert f'[{i}]' not in F[n],(n,i,'now handled upstream; review')
absent('ItemKeepOverrides',17191,276561); absent('ItemQuestOverrides',9251,9252,9253); absent('ItemObsoleteOverrides',3251); absent('ItemTooltipHints',17191,276561)
add('ItemKeepOverrides','ItemKeepOverrides','''
    [17191] = { source = "Maraudon portal", owner = "local" }, -- Scepter of Celebras
    [276561] = { source = "https://wowfwiki.com/wiki/Black_Tome", owner = "local" }, -- Black Tome
''')
add('ItemQuestOverrides','ItemQuestOverrides','''
    -- Upper/Lower/Middle Map Fragment combine into 9254, which starts Cuergo's Gold.
    [9251] = { quests = { 2882 } },
    [9252] = { quests = { 2882 } },
    [9253] = { quests = { 2882 } },
''')
add('ItemTooltipHints','ItemTooltipHints','''
    [17191] = { en = "Opens the Maraudon portal shortcut. Keep it.", de = "Opens the Maraudon portal shortcut. Keep it.", source = "local", owner = "local" },
    [276561] = { en = "Use at the Ambermill Leyline Focus to make the Tome of Dalaran (summons Lyn the Ignored).", de = "Use at the Ambermill Leyline Focus to make the Tome of Dalaran (summons Lyn the Ignored).", source = "https://wowfwiki.com/wiki/Black_Tome", owner = "local" },
''')
add('ItemObsoleteOverrides','ItemObsoleteOverrides','''
    -- Bethor's Potion: only counters Thule Ravenclaw's hex; done after Assault on Fenris Isle.
    [3251] = { when = "completed", quest = 442, source = "https://warcraft.wiki.gg/wiki/Bethor%27s_Potion", owner = "local" },
''')
# Skonk's List: drop the "junk once accepted" rule; the index links it to quest 79677.
s,n=re.subn(r'(?m)^    (\[283389\] = \{ when = "accepted")', r'    -- disabled locally: \1', F['ItemObsoleteOverrides']); assert n==1
F['ItemObsoleteOverrides']=s
for n,s in F.items(): open(f'{d}/{n}.lua','w',encoding='utf-8',newline='').write(s)
print('patched')
