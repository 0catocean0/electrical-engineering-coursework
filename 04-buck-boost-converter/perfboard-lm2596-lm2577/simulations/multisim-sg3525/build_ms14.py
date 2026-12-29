"""Build the editable SG3525A dual-output Multisim schematics from the SPICE deck."""
from copy import deepcopy
from pathlib import Path
import os
import re
import sys
from xml.etree import ElementTree as ET

OUT = Path(__file__).resolve().parent
FORGE = OUT.parents[1] / '.multisim-forge-work'
sys.path.insert(0, str(FORGE))
from multisimforge import builder, parts, xmlio

lib = parts.Library(FORGE / 'parts-cache')
deck = (OUT / 'SG3525_BBM.cir').read_text(encoding='ascii')
timed = bool(os.environ.get('SG_TIMED'))
models = dict(re.findall(r'(?ims)^\.SUBCKT (\w+) ([^\n]+\n.*?)^\.ENDS\s*$', deck))

def set_model(part, name, body, label=None):
    part.set('Name', name)
    items = part.find('Items')
    comp = items.find('Item/CiComponent')
    comp.attrib.pop('Model', None)
    for item in list(items):
        if item.get('Class') == 'CiModel':
            items.remove(item)
    order = body.splitlines()[0].split()
    internal = name + '_%p'
    template = f'x%p {" ".join("%t" + n for n in order)} {internal}\n.SUBCKT {internal} ' + body.strip() + '\n.ENDS\n'
    if name == 'SG3525_BUCK':
        template += '.OPTIONS METHOD=GEAR RELTOL=0.003\n'
    template = template.replace('\n', '\r\n')
    next(comp.iter('CiaSpiceTmpltExprt')).set('String', xmlio.asc(template))
    coll1, coll2 = [e.find('strings') for e in comp.iter('CiaCollString')][:2]
    for n in (1, 3):
        coll1[n].set('Value', xmlio.asc((label or name) if n == 1 else name))
    coll2[5].set('Value', xmlio.asc(template))
    sym = items.find('Item/CIITSymbolComp')
    sym.set('DBComponentName', xmlio.asc(label or name))
    val = sym.find('Objects/Item/CIITSymTextCompValue')
    val.set('Output', xmlio.asc(label or name))
    return sym

def rectangle(name, left, right, label):
    """Build a rectangular analog component with real numbered pins."""
    part = lib.load('74LS191N')
    items = part.find('Items')
    comp = items.find('Item/CiComponent')
    analog = lib.load('OPAMP_5T_VIRTUAL').find('Items/Item/CiPort/Attributes')
    sym = set_model(part, name, models[name], label)
    objects = sym.find('Objects')
    old_pins = [e for e in objects if e.get('Class') == 'CIITPinSymbolComp']
    prototype_l = next(e for e in old_pins if xmlio.unasc(e[0].get('PinName')) == 'A')
    prototype_r = next(e for e in old_pins if xmlio.unasc(e[0].get('PinName')) == 'QA')
    for entry in old_pins:
        objects.remove(entry)
    for entry in part.findall('HiddenPin'):
        part.remove(entry)

    ports = [e for e in items if e.get('Class') == 'CiPort']
    pin_defs = [(p, n, side, y) for side, pins in [('l', left), ('r', right)]
                for y, (n, p) in enumerate(pins)]
    order = models[name].splitlines()[0].split()
    bottom = 45 + 36 * (max(len(left), len(right)) - 1) + 36
    for rect in (objects.find('Item/CIITSymbolBorderRect'), objects.find('Item/CODRectComp')):
        rect.set('pt1X','153')
        rect.set('pt1Y',str(bottom))
    for n, (port_name, number, side, row) in enumerate(pin_defs):
        port_item = ports[n]
        port = port_item[0]
        port.attrib.pop('Model', None)
        port.set('LocalName', xmlio.asc(port_name))
        port.remove(port.find('Attributes'))
        port.insert(0, deepcopy(analog))
        port.find('Attributes/Item[6]/CiaCollString/strings/Item[7]').set('Value', xmlio.asc(str(number)))
        sym_pin = deepcopy(prototype_l if side == 'l' else prototype_r)
        pin = sym_pin[0]
        y = 63 + row*36
        x, edge, textx, numx = (27,45,51,27) if side == 'l' else (171,153,144,157)
        sym_pin.set('ID', str(1900000000+100*n))
        pin.set('PortID', port_item.get('CiID'))
        pin.set('PinName', xmlio.asc(port_name))
        pin.set('PinNumber', xmlio.asc(str(number)))
        pin.set('OriginalPinNamePositionInSEX',str(textx))
        pin.set('OriginalPinNamePositionInSEY',str(y))
        pin.set('ShowNumber','1')
        pin.set('ShowNumberUser','1')
        pin.set('ShowName','1')
        pin.set('ShowNameUser','1')
        pin.set('PinType','')
        for j, subentry in enumerate(pin.find('Objects'), start=1):
            subentry.set('ID', str(1900000000+100*n+j))
            sub = subentry[0]
            if sub.tag == 'CIITPinConnectorComp':
                sub.set('ptCenterX',str(x))
                sub.set('ptCenterY',str(y))
                sub.find('ConnectList').clear()
            elif sub.tag == 'CIITPinSymTextCompName':
                sub.set('Output',xmlio.asc(port_name))
                sub.set('Transformer-M20',str(textx))
                sub.set('Transformer-M21',str(y))
            elif sub.tag == 'CIITPinSymTextCompNumber':
                sub.set('Output',xmlio.asc(str(number)))
                sub.set('Transformer-M20',str(numx))
                sub.set('Transformer-M21',str(y-9))
            elif sub.tag == 'CODLineComp':
                for key,value in [('pt0X',edge),('pt0Y',y),('pt1X',x),('pt1Y',y)]:
                    sub.set(key,str(value))
        objects.append(sym_pin)
    comp_ports = comp.find('Ports')
    for p in ports[len(pin_defs):]:
        items.remove(p)
        hit = comp_ports.find(f"Item[@CiID='{p.get('CiID')}']")
        if hit is not None:
            comp_ports.remove(hit)
    assert set(order) == {p[0] for p in pin_defs}
    return part

left = [(15,'VIN'),(13,'VC'),(10,'SD'),(3,'SYNC'),(5,'CT'),(7,'DIS'),(6,'RT'),(8,'SS')]
right = [(11,'A'),(14,'B'),(4,'OSC'),(12,'GND'),(9,'COMP'),(16,'VREF'),(2,'NI'),(1,'INV')]
local_parts = {}
if timed:
    selector = deck.split('VSEL1',1)[1].split('.SUBCKT SS56_EQ',1)[0]
    models['BBM_SELECTOR'] = 'V16 V28 VOUT\nVSEL1' + selector
    local_parts['BBM_SELECTOR'] = rectangle(
        'BBM_SELECTOR', [(1,'V16'),(2,'V28')], [(3,'VOUT')], 'BBM 200 us'
    )
for name in ('SG3525_BUCK','SG3525_BOOST'):
    local_parts[name] = rectangle(name, left, right, 'SG3525A')
local_parts['GATE_OR'] = rectangle('GATE_OR',[(1,'A'),(2,'B')],[(3,'G'),(4,'SRC')],'PWM OR / DRIVER')
for name, carrier, label in [('SS56_EQ','SB560','Schottky 60 V'),('NMOS_EQ','IRFD110','N-MOSFET')]:
    p = lib.load(carrier)
    set_model(p,name,models[name],label)
    local_parts[name] = p
# Overlay only this task's models, leaving the existing project component cache untouched.
load = lib.load
lib.load = lambda name: deepcopy(local_parts[name]) if name in local_parts else load(name)
for name, part in local_parts.items():
    lib._lower[name.lower()] = name
    lib.index[name] = parts.describe(part)

lines = []
for line in deck.splitlines()[1:]:
    if line.startswith('VSEL1'):
        break
    if line and not line.startswith('*'):
        lines.append(line.replace('NCOSC1','nc_osc1').replace('NCOSC2','nc_osc2'))

# Only the public output goes through the selector. Both feedback loops stay local.
lines.extend([
    'XJ1 V16 VOUT V28 SPDT',
    'RLOAD VOUT 0 14',
    'XSC1 VOUT V28 0 nc_trig_plus 0 nc_trig_minus OSCILLOSCOPE',
])

layout = {
    'V1': [126,414],
    'CIN1': [225,207,90], 'XU1': [486,351],
    'RD1': [351,396,90], 'RT1': [234,468,90],
    'CT1': [234,378,90], 'CSS1': [351,531,90],
    'RC1': [648,369], 'CC1': [747,414,90],
    'R1': [1224,378,90], 'R2': [1224,531,90],
    'XDRV1': [738,243], 'XQ1': [900,153,270], 'XD1': [990,234,270],
    'L1': [1071,135], 'RL1': [1170,135], 'RE1': [1305,216,90],
    'C1': [1305,315,90], 'RB1': [1413,252,90],
    'XJ1': [1539,414], 'RLOAD': [1629,504,90], 'XSC1': [1719,252],
}
for ref, pos in {
    'CIN2': [225,207,90], 'XU2': [486,351],
    'RD2': [351,396,90], 'RT2': [234,468,90],
    'CT2': [234,378,90], 'CSS2': [351,531,90],
    'RC2': [648,369], 'CC2': [747,414,90],
    'R3': [1224,378,90], 'R4': [1224,531,90],
    'XDRV2': [738,243], 'XQ2': [990,243], 'XD2': [1080,135],
    'L2': [810,135], 'RL2': [909,135], 'RE2': [1305,216,90],
    'C2': [1305,315,90], 'RB2': [1413,252,90],
}.items():
    layout[ref] = [pos[0],pos[1]+576,*pos[2:]]

# Explicit orthogonal routes preserve clear channels between the two power stages.
wires = {
    'vin24': [
        [[864,135],[324,135],[225,135],[90,135],[90,360],[90,711],[225,711],[324,711],[792,711]],
        [[126,387],[126,360],[90,360]],
        [[225,189],[225,135]], [[225,765],[225,711]],
        [[414,225],[324,225],[324,135]], [[414,261],[324,261],[324,225]],
        [[414,801],[324,801],[324,711]], [[414,837],[324,837],[324,801]],
    ],
    'g16': [[[810,225],[864,225],[864,180],[909,180],[909,162]]],
    'sw16': [[[936,135],[954,135],[990,135],[1044,135]],[[990,135],[990,207]],[[810,261],[954,261],[954,135]]],
    'lr16': [[[1089,135],[1152,135]]],
    'v16': [[[1197,135],[1224,135],[1305,135],[1413,135],[1476,135],[1476,396],[1512,396]],
            [[1224,135],[1224,360]],[[1305,135],[1305,198]],[[1413,135],[1413,234]]],
    'cp16': [[[1305,243],[1305,297]]],
    'g28': [[[810,801],[909,801],[909,828],[972,828]]],
    'sw28': [[[927,711],[999,711],[1053,711]],[[999,711],[999,783]]],
    'lr28': [[[837,711],[882,711]]],
    'v28': [[[1107,711],[1224,711],[1305,711],[1413,711],[1476,711],[1476,423],[1512,423]],
            [[1224,711],[1224,936]],[[1305,711],[1305,774]],[[1413,711],[1413,810]],
            [[1476,549],[1512,549],[1512,639],[1764,639],[1764,306],[1710,306],[1710,270]]],
    'cp28': [[[1305,819],[1305,873]]],
    'vout': [[[1575,423],[1629,423],[1674,423],[1674,270]],[[1629,423],[1629,486]]],
}
for branch, dy in ((16,0),(28,576)):
    routes = {
        'ct': [[[414,369],[351,369],[234,369],[234,351]],[[351,369],[351,378]]],
        'dis': [[[351,423],[378,423],[378,405],[414,405]]],
        'rt': [[[414,441],[234,441],[234,450]]],
        'ss': [[[414,477],[351,477],[351,513]]],
        'oa': [[[558,225],[666,225]]],
        'ob': [[[558,261],[666,261]]],
        'comp': [[[558,369],[630,369]]],
        'ref': [[[558,405],[603,405],[603,441],[558,441]]],
        'fb': [[[558,477],[1224,477]],[[1224,405],[1224,477],[1224,504]]],
        'ccp': [[[675,369],[747,369],[747,387]]],
    }
    # The timing capacitor sits below its CT branch.
    routes['ct'] = [[[414,369],[351,369],[351,378]],[[351,369],[297,369],[297,333],[234,333],[234,351]]]
    for net, paths in routes.items():
        wires[f'{net}{branch}'] = [[[x,y+dy] for x,y in path] for path in paths]

grounds = [
    [[126,441],[126,504]], [[1629,531],[1629,585]],
    [[1683,270],[1683,288],[1701,288],[1719,288],[1719,270]],
    [[1701,288],[1701,351]],
    [[990,261],[990,306]],
    [[999,855],[999,900]],
    [[810,837],[837,837],[837,882]],
]
ground_places = [[126,504],[1629,585],[1701,351],[990,306],[999,900],[837,882]]
for offset in (0,576):
    g = [
        [[225,234],[225,270]],
        [[414,297],[378,297],[378,333],[414,333]],[[378,333],[378,342]],
        [[558,333],[603,333],[603,342]],
        [[234,396],[234,414]],[[234,495],[234,522]],[[351,558],[351,594]],
        [[747,432],[747,441]],[[1224,549],[1224,594]],[[1305,342],[1305,378]],[[1413,279],[1413,324]],
    ]
    grounds.extend([[[x,y+offset] for x,y in path] for path in g])
    ground_places.extend([[x,y+offset] for x,y in [
        [225,270],[378,342],[603,342],[234,414],[234,522],[351,594],[747,441],[1224,594],[1305,378],[1413,324]
    ]])
# Give the two oscilloscope inputs independent ground connections.
grounds[2] = [[1683,270],[1683,288],[1692,288],[1692,333]]
grounds[3] = [[1719,270],[1719,288],[1728,288],[1728,306]]
ground_places[2] = [1692,333]
ground_places.append([1728,306])
wires['v28'][-1] = [[1476,549],[1512,549],[1512,639],[1764,639],[1764,351],[1710,351],[1710,270]]
wires['0'] = grounds
layout['GND'] = ground_places

if timed:
    lines = [line for line in lines if not line.startswith('RLOAD ')]
    lines = [line.replace('XJ1 V16 VOUT V28 SPDT','XJ1 V16 V28 VOUT BBM_SELECTOR') for line in lines]
    layout['XJ1'] = [1575,414]
    layout.pop('RLOAD')
    layout['GND'].remove([1629,585])
    grounds.remove([[1629,531],[1629,585]])
    wires['v16'][0][-1] = [1503,396]
    wires['v28'][0][-2:] = [[1476,432],[1503,432]]
    wires['vout'] = [[[1647,396],[1674,396],[1674,270]]]

spec = {
    'netlist': '\n'.join(lines),
    'output': str(OUT / ('SG3525_BuckBoost_BBM.ms14' if timed else 'SG3525_BuckBoost.ms14')),
    'layout': layout,
    'wires': wires,
    'net_names': False,
    'colors': {'vin24':'red','v16':'blue','v28':'green','vout':'magenta','0':'black','fb16':'orange','fb28':'orange'},
    'wire_width': 2,
    'sim_time': '160ms' if timed else '1s',
    'instruments': {'XSC1': {'timebase':'20ms','a_scale':'10V','b_scale':'10V','trigger':'none','show':False}},
}

# Keep the labels on the editable Multisim drawing.
finish = builder.Builder.finish
def style(self, *args, **kwargs):
    finish(self,*args,**kwargs)
    for pref in self.diagram.findall('CircPrefs/CIITCircuitPrefs/Settings/Element'):
        if xmlio.unasc(pref.get('Key','')) == 'Grid ON':
            pref.find('Item').set('Value','&ASC0')

    def symbol_label(ref, kind, label, x, y, align=0):
        sym = next(item[0] for item in self.objects
                   if item[0].tag == 'CIITSymbolComp' and
                   item[0].find('Objects/Item/CIITSymTextCompName') is not None and
                   xmlio.unasc(item[0].find('Objects/Item/CIITSymTextCompName').get('Output','')) == ref)
        node = sym.find(f'Objects/Item/CIITSymTextComp{kind}')
        a,b,c,d,tx,ty = (float(sym.get('Transformer-M'+key, default)) for key,default in
                         [('00','1'),('01','0'),('10','0'),('11','1'),('20','0'),('21','0')])
        node.set('Output',xmlio.asc(label))
        node.set('Transformer-M20',f'{a*(x-tx)+b*(y-ty):g}')
        node.set('Transformer-M21',f'{c*(x-tx)+d*(y-ty):g}')
        node.set('HorizontalAlign',str(align))

    for n,dy in ((1,0),(2,576)):
        symbol_label(f'U{n}','Name',f'U{n}',486,191+dy,1)
        symbol_label(f'U{n}','Value','SG3525A',486,508+dy,1)
        symbol_label(f'DRV{n}','Value','PWM OR / DRIVER',738,290+dy,1)
        symbol_label(f'RD{n}','Name',f'RD{n}',337,390+dy,2)
        symbol_label(f'RD{n}','Value','100 Ohm',337,407+dy,2)
    symbol_label('Q1','Name','Q1',900,95,1)
    symbol_label('Q1','Value','N-MOSFET',900,112,1)

    text_sample = next(self.root.iter('CODTextComp'))
    def annotate(label, x, y, size, color=0, bold=False):
        item_id = str(1999000000 + len(self.objects))
        entry = ET.SubElement(self.objects,'Item',{'ID':item_id,'Class':'CODTextComp'})
        el = deepcopy(text_sample)
        el.set('Output',xmlio.asc(label))
        el.set('Font-Height',str(-size))
        el.set('Font-Weight','700' if bold else '400')
        el.set('FgColor',str(color))
        el.set('PenColor',str(color))
        el.set('Transformer-M20',str(x))
        el.set('Transformer-M21',str(y))
        el.set('KeepCurrentFont','1')
        entry.append(el)
        self.refs.append(ET.Element('Item',{'ID':item_id,'Class':'CODTextComp'}))

    annotate('SG3525A  |  24 V dual-output DC converter',89,47,28,0x302521,True)
    annotate('BUCK  /  16 V',486,96,20,0xA34F22,True)
    annotate('BOOST  /  28 V',486,668,20,0x493918,True)
    annotate('OUTPUT SELECTOR',1520,139,19,0x302521,True)
    if timed:
        annotate('Automatic BBM / 200 us',1520,162,13)
        symbol_label('J1','Value','BBM 200 us',1575,466,1)
        annotate('8 ohm on V16 / 14 ohm on V28',1512,502,13)
    else:
        annotate('SPACE toggles J1',1520,162,13)
    annotate('V16',1440,104,13,0xA34F22,True)
    annotate('V28',1440,680,13,0x493918,True)
    annotate('VOUT',1631 if timed else 1592,371 if timed else 395,13,0x860873,True)

builder.Builder.finish = style

if os.environ.get('SG_PRINT_PINS'):
    def dump_pins(self,*args,**kwargs):
        for net, entries in self.connections.items():
            print(net, [(e['refdes'], round(e['x']), round(e['y']), e['direction']) for e in entries])
        raise SystemExit
    builder.Builder.wire_all = dump_pins

result = builder.build(spec, lib)
print(result['ms14'], len(result['placements']), result['warnings'])
