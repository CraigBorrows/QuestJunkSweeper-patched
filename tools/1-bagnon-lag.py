import sys
p=sys.argv[1]; s=open(p,newline='').read(); nl='\r\n' if '\r\n' in s else '\n'
def rep(a,b):
    global s
    a=a.replace('\n',nl); b=b.replace('\n',nl)
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
rep('''    local td = Q.Table(tdBag2)
''','''    -- LOCAL PATCH (bagnon-lag): bind Bagnon's own item buttons instead of
    -- walking every UI frame (EnumerateFrames) each time the bags open.
    local bagnonItem = Q.Table(Field(Q.Table(Bagnon), "ContainerItem"))
    if bagnonItem and not installed.bagnon and type(Field(bagnonItem, "Update")) == "function" then
        installed.bagnon = pcall(hooksecurefunc, bagnonItem, "Update", function(button)
            if readers[button] then Q.ScheduleBags(); return end
            local bag = Q.Number(Field(button, "bag"), true)
            if not bag or bag > Q.LastBag() then return end
            Bind(button, "Bagnon", function(b) return Field(b, "bag"), Method(b, "GetID") end)
        end)
    end
    local td = Q.Table(tdBag2)
''')
rep('''Baganator=installed.bgr, EllesmereUIBags=installed.eui}''','''Baganator=installed.bgr, EllesmereUIBags=installed.eui, Bagnon=installed.bagnon}''')
rep('''    if installed.better or installed.adi or installed.bgr or installed.eui then return false end''','''    if installed.better or installed.adi or installed.bgr or installed.eui or installed.bagnon then return false end''')
open(p,'w',newline='').write(s)
