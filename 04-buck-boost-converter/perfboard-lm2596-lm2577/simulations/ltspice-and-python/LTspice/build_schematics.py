"""Write the two editable Rev C LTspice schematics and chip symbols."""
from pathlib import Path


OUT = Path(__file__).resolve().parent


def save(name, lines):
    (OUT / name).write_text("\n".join(lines) + "\n", encoding="ascii")


def chip(name, model, pins):
    lines = ["Version 4", "SymbolType CELL", "RECTANGLE Normal -112 -64 112 64",
             "WINDOW 0 0 -76 Center 2", "SYMATTR Prefix X", f"SYMATTR Value {model}"]
    for number, (label, x, y, side) in enumerate(pins, 1):
        lines += [f"PIN {x} {y} {side} 8", f"PINATTR PinName {number}_{label}",
                  f"PINATTR SpiceOrder {number}"]
    save(name + ".asy", lines)


chip("LM2596T-ADJ", "LM2596_ADJ_REVC", [
    ("VIN", -112, -32, "LEFT"), ("SW", 112, -32, "RIGHT"),
    ("GND", -64, 64, "BOTTOM"), ("FB", 112, 32, "RIGHT"),
    ("ON_OFF", 48, 64, "BOTTOM"),
])
chip("LM2577T-ADJ", "LM2577_ADJ_REVC", [
    ("COMP", 112, 32, "RIGHT"), ("FB", 112, -32, "RIGHT"),
    ("GND", 0, 64, "BOTTOM"), ("SW", 0, -64, "TOP"),
    ("VIN", -112, -32, "LEFT"),
])


class Schematic:
    def __init__(self):
        self.lines = ["Version 4", "SHEET 1 1480 750"]

    def wire(self, *points):
        for a, b in zip(points, points[1:]):
            assert a != b and (a[0] == b[0] or a[1] == b[1]), (a, b)
            self.lines.append(f"WIRE {a[0]} {a[1]} {b[0]} {b[1]}")

    def flag(self, x, y, name="0"):
        self.lines.append(f"FLAG {x} {y} {name}")

    def text(self, x, y, value, directive=False):
        self.lines.append(f"TEXT {x} {y} Left 2 {'!' if directive else ';'}{value}")

    def part(self, symbol, x, y, ref, value=None, angle="R0", spice=None):
        self.lines += [f"SYMBOL {symbol} {x} {y} {angle}", f"SYMATTR InstName {ref}"]
        if value is not None:
            self.lines.append(f"SYMATTR Value {value}")
        if spice is not None:
            self.lines.append(f"SYMATTR SpiceLine {spice}")

    def vertical(self, symbol, x, upper, ref, value, spice=None):
        dx, first, last = {"voltage": (0, 16, 96), "cap": (16, 0, 64),
                           "res": (16, 16, 96)}[symbol]
        self.part(symbol, x-dx, upper-first, ref, value, spice=spice)
        return x, upper+last-first

    def horizontal(self, symbol, left, y, ref, value, spice=None):
        first, last = {"res": (16, 96), "ind": (16, 96), "diode": (0, 64)}[symbol]
        self.part(symbol, left-first, y+16, ref, value, angle="R270", spice=spice)
        return left+last-first, y

    def input(self, bus, xs, target):
        for x, typ, ref, value, spice in [
            (xs[0], "voltage", "VIN_SRC", "24", None),
            (xs[1], "cap", "CIN", "470u", "Rser=0.03"),
            (xs[2], "cap", "CBYP", "100n", None),
        ]:
            self.wire((x,bus),(x,bus+112))
            bottom = self.vertical(typ,x,bus+112,ref,value,spice)
            self.wire(bottom,(x,bus+224))
            self.flag(x,bus+224)
        self.wire(*[(x,bus) for x in xs],target)
        self.flag(xs[1],bus,"VIN24")

    def output(self, x, bus, cap, load, name, two=False):
        branches = [x, x+112, x+224] if two else [x,x+224]
        self.wire(*[(a,bus) for a in branches])
        self.flag(branches[-1],bus,name)
        for i,a in enumerate(branches):
            self.wire((a,bus),(a,bus+112))
            bottom = (self.vertical("res",a,bus+112,"RLOAD",load) if a==branches[-1]
                      else self.vertical("cap",a,bus+112,f"COUT{i+1}",cap,"Rser=0.03"))
            self.wire(bottom,(a,bus+224))
            self.flag(a,bus+224)

    def commands(self, out, current_limit):
        self.text(48,580,".include RevC_behavior.lib",True)
        self.text(48,612,".tran 0 30m 0 250n",True)
        self.text(48,644,f".meas tran VOUT_AVG AVG V({out}) FROM=25m TO=30m",True)
        self.text(48,676,f".meas tran IL_PEAK MAX I(L1) FROM=25m TO=30m",True)
        self.text(720,580,current_limit)
        self.text(720,612,"Educational behavioral model; no IC current-limit or thermal protection.")


s=Schematic()
s.text(48,40,"Rev C  |  LM2596T-ADJ  |  24 V to 16 V buck")
s.input(224,[48,160,272],(400,224))
s.part("LM2596T-ADJ",512,256,"U1")
s.text(428,254,"LM2596T-ADJ")
s.wire((448,320),(448,416)); s.flag(448,416)
s.wire((560,320),(560,416)); s.flag(560,416)
s.wire((624,224),(720,224),(768,224))
s.part("diode",704,384,"D1","SB560_DEMO",angle="R180")
s.wire((688,384),(688,416)); s.flag(688,416)
s.wire((688,320),(688,272),(720,272),(720,224))
end=s.horizontal("ind",768,224,"L1","220u","Rser=0.06")
s.wire(end,(960,224),(1088,224))
s.output(1088,224,"470u","8","V16")
s.wire((624,288),(640,288),(640,432),(800,432),(960,432))
s.flag(800,432,"FB16")
s.wire((800,432),(800,448))
bot=s.vertical("res",800,448,"RFB_LO","1k")
s.wire(bot,(800,544)); s.flag(800,544)
s.wire((960,224),(960,272),(960,304))
bot=s.vertical("res",960,304,"RFB_HI","12.008k")
s.wire(bot,(960,432))
s.wire((960,432),(1056,432),(1056,384))
bot=s.vertical("cap",1056,304,"CFF","2.7n")
s.wire(bot,(1056,384))
s.wire((1056,304),(1056,272),(960,272))
s.commands("V16","RFB_HI = 11k + nominal trim setting.")
save("Buck_16V_RevC.asc",s.lines)

s=Schematic()
s.text(48,40,"Rev C  |  LM2577T-ADJ  |  24 V to 28 V boost")
s.input(336,[48,160,272],(400,336))
s.wire((272,336),(272,160),(384,160))
end=s.horizontal("ind",384,160,"L1","220u","Rser=0.06")
s.wire(end,(512,160),(672,160))
s.wire((512,160),(512,304))
end=s.horizontal("diode",672,160,"D1","SB560_DEMO")
s.wire(end,(960,160),(1088,160))
s.output(1088,160,"470u","14","V28",True)
s.part("LM2577T-ADJ",512,368,"U2")
s.text(428,367,"LM2577T-ADJ")
s.wire((512,432),(512,512)); s.flag(512,512)
s.wire((624,336),(864,336),(960,336)); s.flag(864,336,"FB28")
s.wire((960,160),(960,208))
bot=s.vertical("res",960,208,"RFB_HI","21.764k")
s.wire(bot,(960,336),(960,368))
bot=s.vertical("res",960,368,"RFB_LO","1k")
s.wire(bot,(960,512)); s.flag(960,512)
s.wire((624,400),(704,400),(704,416))
bot=s.vertical("res",704,416,"RCOMP","2k")
s.wire(bot,(704,512))
bot=s.vertical("cap",704,512,"CCOMP","1u")
s.flag(*bot)
s.commands("V28","14 ohm is a simulation load; 28 V / 2 A has not been hardware-verified.")
save("Boost_28V_RevC.asc",s.lines)
