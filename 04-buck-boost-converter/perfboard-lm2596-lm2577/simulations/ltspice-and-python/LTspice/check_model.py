"""Extract these two schematics to netlists for independent ngspice verification."""
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def netlist(path):
    lines = path.read_text().splitlines()
    parent = {}
    names = {}
    parts = []
    wires = []
    directives = []
    for line in lines:
        token = line.split()
        kind = token[0]
        if kind == "WIRE":
            a, b, c, d = map(int, token[1:])
            wires.append(((a, b), (c, d)))
        elif kind == "FLAG":
            names[tuple(map(int, token[1:3]))] = token[3]
        elif kind == "SYMBOL":
            parts.append((token[1], *map(int, token[2:4]), token[4], {}))
        elif kind == "SYMATTR":
            parts[-1][-1][token[1]] = " ".join(token[2:])
        elif kind == "TEXT" and " !" in line:
            directives.append(line.split(" !", 1)[1])

    def find(x):
        parent.setdefault(x, x)
        while parent[x] != x:
            x = parent[x]
        return x

    for start, end in wires:
        parent[find(start)] = find(end)
    labels = {}
    for xy, label in names.items():
        key = find(xy)
        assert key not in labels or labels[key] == label
        labels[key] = label

    builtin = {"voltage": [(0, 16), (0, 96)], "cap": [(16, 0), (16, 64)],
               "res": [(16, 16), (16, 96)], "ind": [(16, 16), (16, 96)],
               "diode": [(16, 0), (16, 64)]}
    symbols = {}
    for sym in ("LM2596T-ADJ", "LM2577T-ADJ"):
        contents = (HERE / (sym + ".asy")).read_text()
        symbols[sym] = (
            [tuple(map(int, p)) for p in re.findall(r"^PIN (-?\d+) (-?\d+) ", contents, re.M)],
            re.search(r"^SYMATTR Value (\S+)", contents, re.M)[1],
        )
    deck = ["* " + path.stem]
    for sym, x, y, rot, attrs in parts:
        pins = []
        for a, b in (symbols[sym][0] if sym in symbols else builtin[sym]):
            da, db = {"R0": (a, b), "R180": (-a, -b), "R270": (b, -a)}[rot]
            xy = (x+da, y+db)
            assert xy in parent, (path.name, attrs["InstName"], xy)
            key = find(xy)
            pins.append(labels.get(key, f"N{key[0]}_{key[1]}"))
        value = attrs.get("Value")
        ref = attrs["InstName"]
        if sym in symbols:
            value = symbols[sym][1]
            ref = "X" + ref
        if sym in {"cap", "ind"} and "SpiceLine" in attrs:
            extra = attrs["SpiceLine"].split("=")[1]
            mid = f"N_{ref}"
            deck.append(f"Rseries_{ref} {pins[0]} {mid} {extra}")
            pins[0] = mid
        deck.append(" ".join([ref, *pins, value]))
    directives = [line.replace(".tran 0 ", ".tran 250n ") for line in directives]
    return deck + directives + [".end"]


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    model = (HERE / "RevC_behavior.lib").read_text().replace("if(", "ternary_fcn(")
    model = model.replace("limit(1.23-V(FB,GND),-1,1)", "max(-1,min(1,1.23-V(FB,GND)))")
    model = model.replace("limit((time-8m)/1m,0,1)", "max(0,min(1,(time-8m)/1m))")
    model = re.sub(r"(Bduty .*? V=)limit\((.*),0,(.*)\)$", r"\1max(0,min(\2,\3))", model, flags=re.M)
    (out / "RevC_behavior.lib").write_text(model)
    for schematic in sorted(HERE.glob("*.asc")):
        (out / schematic.with_suffix(".cir").name).write_text("\n".join(netlist(schematic)) + "\n")
