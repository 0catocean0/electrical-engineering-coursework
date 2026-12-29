import argparse
from collections import defaultdict
from pathlib import Path
import os
import re
import struct
import subprocess
from shutil import copy2


ROOT = Path(__file__).resolve().parent
WORK = ROOT / "ProSPICE输出"


def library_model(models, library, name):
    data = (models / f"{library}.LML").read_bytes()
    count = struct.unpack_from("<I", data, 24)[0]
    for index in range(count):
        base = 32 * (index + 1)
        if data[base:base+20].split(b"\0", 1)[0].decode("ascii") == name:
            offset = struct.unpack_from("<I", data, base+20)[0]
            return data[offset+4:].split(b"\0", 1)[0].decode("latin1")
    raise ValueError(f"Model not found: {library}/{name}")


def sections(text):
    parsed = {}
    for block in re.split(r"(?m)^\*", text):
        if "," in block.splitlines()[0] and block[0] != "L":
            title, *rows = block.splitlines()
            name, count, *_ = title.split(",")
            parsed[name] = (int(count), [row for row in rows if row.strip()])
    return parsed


class Schematic:
    def __init__(self):
        self.parts = []
        self.modeldefs = {}
        self.nets = defaultdict(list)
        self.terminal = {}

    def component(self, name, desc, **pins):
        self.parts.append(f"{name},{desc}")
        for p, net in pins.items():
            self.nets[net].append(f"{name},PS,{p}")

    def power_source(self, name, volts, pos, gnd="GND"):
        self.component(name, f"BATTERY,{volts},PRIMITIVE=ANALOGUE", **{"+": pos, "-": gnd})
        self.terminal.update({gnd: "PR", pos: "PR"})

    def resistor(self, name, value, pos, neg):
        self.component(name, f"RESISTOR,{value},PRIMITIVE=ANALOGUE", **{"1": pos, "2": neg})

    def capacitor(self, name, value, pos, neg, attributes=""):
        self.component(name, f"CAPACITOR,{value},PRIMITIVE=ANALOGUE{attributes}", **{"1": pos, "2": neg})

    def add_model(self, source, prefix, pin_map, settings):
        src = sections(source)
        _, raw_settings = src["PROPERTIES"]
        props = dict(row.split("=", 1) for row in raw_settings)
        props.update(settings)
        for line in src["MODELDEFS"][1]:
            name, body = map(str.strip, line.split(":", 1))
            body = re.sub(r"(V[+-]=)([A-Za-z0-9_]+)",
                          lambda m: m[1] + pin_map.get(m[2], prefix + m[2]), body)
            self.modeldefs[name] = body
        for row in src["PARTLIST"][1]:
            name, rest = row.split(",", 1)
            rest = re.sub(r"<([A-Z0-9_]+)>", lambda m: str(props[m[1]]), rest)
            self.parts.append(prefix + name + "," + rest)
        count, rows = src["NETLIST"]
        start = 0
        found_ports = set()
        for _ in range(count):
            net_name, n = rows[start].split(",", 1)
            net = pin_map.get(net_name, prefix + net_name.lstrip("#"))
            found_ports.add(net_name)
            n = int(n)
            for terminal in rows[start+1:start+1+n]:
                if terminal.count(",") >= 2:
                    self.nets[net].append(prefix + terminal)
            start += 1 + n
        if len(rows) != start:
            raise ValueError(f"Unexpected netlist shape in {prefix}")
        if missing := pin_map.keys() - found_ports:
            raise ValueError(f"Ports not found in {prefix}: {missing}")

    def sdf(self, title, serial, stop, extra):
        out = [
            "ISIS SCHEMATIC DESCRIPTION FORMAT 8.0",
            "=====================================",
            f"Design:   {title}",
            "Doc. no.: CLOCK-SIM-01",
            "Revision: G",
            "Author:   <NONE>",
            "Created:  21/11/2026",
            "Modified: 21/11/2026",
            "",
        ]
        properties = {
            "SIMTYPE": "TRANSIENT", "TSTART": "0", "TSTOP": str(stop), "PARTITION": serial, **extra,
        }
        out.extend([f"*PROPERTIES,{len(properties)}", *(f"{k}={v}" for k,v in properties.items()), ""])
        out.extend([f"*MODELDEFS,{len(self.modeldefs)}",
                    *(f"{name} : {defs}" for name, defs in self.modeldefs.items()), ""])
        out.extend([f"*PARTLIST,{len(self.parts)}",
                    *(f"{part},EID={index:X}" for index, part in enumerate(self.parts, 1)), ""])
        out.append(f"*NETLIST,{len(self.nets)}")
        for net, pins in self.nets.items():
            markers = [f"{net},{self.terminal[net]}"] if net in self.terminal else []
            out.extend([f"{net},{len(pins)+len(markers)}", *markers, *pins, ""])
        out.extend(["*GATES,0", "", ""])
        return "\r\n".join(out)


def make_rc():
    s = Schematic()
    s.power_source("V1", 3.3, "VDD")
    s.resistor("R1", "3k", "VDD", "SCL")
    s.capacitor("C1", "100p", "SCL", "GND", ",IC=0")
    s.component("P1", 'VPROBE,SCL,PRIMITIVE="ANALOGUE,VPROBE",RECORD=1', **{"1":"SCL"})
    return s


def make_clock(models, program, *, cpu=True, screen=True, climate=True, probe="SCL"):
    s = Schematic()
    s.power_source("V1", 3.3, "VDD")
    s.resistor("R1", "3k", "VDD", "SCL")
    s.resistor("R2", "3k", "VDD", "SDA")
    s.resistor("R3", "4.7k", "VDD", "DHT_DATA")
    s.resistor("R4", "10k", "VDD", "BUZ_PWM")
    s.resistor("R5", "10k", "VDD", "RESET")
    s.capacitor("C1", "100n", "VDD", "GND")
    s.capacitor("C2", "10u", "VDD", "GND")
    if cpu:
        mcu_model = library_model(models, "CM3_STM32", "CM3_STM32F103C8")
        traces = {k: 0 for k in re.findall(r"(?m)^(TRACE_\w+)=", mcu_model)}
        traces.update(TRACE_INIT=1, TRACE_LOAD=1, TRACE_DBGOUT=1)
        s.add_model(mcu_model, "M_", {
            "VDD": "VDD", "VSS": "GND", "VDDA": "VDD", "VSSA": "GND", "VBAT": "VDD",
            "BOOT0": "GND", "BOOT1": "GND", "NRST": "RESET",
            "PB6": "SCL", "PB7": "SDA", "PA1": "DHT_DATA", "PA6": "BUZ_PWM",
            "PB12": "KEY_SET", "PB13": "KEY_UP", "PB14": "KEY_DOWN", "PB15": "KEY_BACK",
        }, {"PROGRAM": str(program), "CLOCK": "8MHz", "CLOCK_SCALE": 1, **traces})
    if screen:
        s.add_model(library_model(models, "DISPLAY", "OLED12864I2C"), "LCD_",
                    {"GND": "GND", "SCL": "SCL", "SDA": "SDA"},
                    {"TRACE": 0, "TRACE_CWR": 0, "TRACE_MRD": 0, "TRACE_MWR": 0})
    if climate:
        s.add_model(library_model(models, "TRXD", "DHTXX"), "DHT_",
                    {"VDD": "VDD", "GND": "GND", "DATA": "DHT_DATA"},
                    {"SETPOINT1": 42, "SETPOINT2": 27, "TRACE": 0, "VALUE": "DHT11",
                     "TSEL":"18ms","TWAIT":"30u","TRESP":"80u","TSLOT":"50u","TPDH":"70u","TPDL":"25u"})
    s.component("P1", f'VPROBE,{probe},PRIMITIVE="ANALOGUE,VPROBE",RECORD=1', **{"1":probe})
    return s


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--proteus", type=Path, default=Path("D:/Proteus 8 Professional"))
    parser.add_argument("--program", type=Path, default=ROOT/"proteus_clock.hex")
    parser.add_argument("--work", type=Path, default=WORK)
    parser.add_argument("--stop", type=float)
    parser.add_argument("--variant", choices=["rc", "main"], default="main")
    parser.add_argument("--probe", choices=["SCL","SDA","DHT_DATA","BUZ_PWM","RESET"], default="SCL")
    parser.add_argument("--write-only", action="store_true")
    args = parser.parse_args()
    models = args.proteus/"DATA/MODELS"
    work = args.work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    name = args.variant
    if name == "rc":
        sdf = make_rc()
        duration = args.stop or 2e-6
        serial = "C1000001"
    else:
        program = args.program.resolve()
        copied = work / "proteus_clock.hex"
        if program != copied:
            copy2(program, copied)
        sdf = make_clock(models, copied.name, probe=args.probe)
        duration = args.stop or .15
        serial = "C1000002"
    netlist = work / f"{name}.sdf"
    netlist.write_bytes(sdf.sdf("STM32_DUAL_CLOCK_" + name.upper(), serial, duration, {
        "TASK": "TRAN", "ANALYSIS": "TRAN", "UIC": "TRUE",
    }).encode("latin1"))
    if args.write_only:
        return
    try:
        proc = subprocess.run([str(args.proteus/"BIN/PROSPICE.EXE"), str(netlist)], cwd=work,
                              env={**os.environ, "MODELS": str(models), "RESULTS": str(work)},
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=42,
                              creationflags=subprocess.CREATE_NO_WINDOW, check=False)
    except subprocess.TimeoutExpired as exc:
        log = exc.stdout or b""
        (work / f"{name}.log").write_bytes(log)
        print(log.decode("latin1")[-2500:])
        raise
    (work / f"{name}.log").write_bytes(proc.stdout)
    print(proc.stdout.decode("latin1")[:4200])
    if proc.returncode or any(tag in proc.stdout for tag in (b"#X:", b"#F:", b"#E:")):
        raise SystemExit("Proteus reported a simulation error. See the log in " + str(work))


if __name__ == "__main__":
    main()
