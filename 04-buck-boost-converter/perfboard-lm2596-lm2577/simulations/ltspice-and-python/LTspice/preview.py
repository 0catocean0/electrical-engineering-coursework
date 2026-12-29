"""Render report-ready previews from the editable schematic geometry."""
import re
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Arc, Circle, Polygon, Rectangle

HERE = Path(__file__).resolve().parent
WIRE, INK = "#235770", "#142C3A"


def render(path):
    fig, ax = plt.subplots(figsize=(13, 5.4))
    ax.set(xlim=(0, 1420), ylim=(605, 22), aspect="equal")
    ax.axis("off")
    parts, ends = [], {}
    for line in path.read_text().splitlines():
        t = line.split()
        if t[0] == "WIRE":
            x1, y1, x2, y2 = map(int, t[1:])
            ax.plot([x1,x2],[y1,y2], color=WIRE, lw=1.4)
            for p in ((x1,y1),(x2,y2)):
                ends[p] = ends.get(p, 0) + 1
        elif t[0] == "FLAG":
            x,y = map(int,t[1:3])
            if t[3] == "0":
                for off,w in [(0,12),(5,8),(10,4)]:
                    ax.plot([x-w,x+w],[y+off,y+off],color=WIRE,lw=1.15)
            else:
                ax.text(x,y-10,t[3],color=WIRE,weight="bold",size=10,ha="center",va="bottom")
        elif t[0] == "SYMBOL":
            parts.append([t[1],*map(int,t[2:4]),t[4],{}])
        elif t[0] == "SYMATTR":
            parts[-1][-1][t[1]] = " ".join(t[2:])
    for sym,x,y,rot,a in parts:
        if sym.startswith("LM"):
            ax.add_patch(Rectangle((x-112,y-64),224,128,ec=INK,fc="#F0F6F8",lw=1.4))
            ax.text(x,y,sym,color=INK,weight="bold",size=12,ha="center",va="center")
            ax.text(x-38 if sym.startswith("LM2577") else x,y-74,
                    a["InstName"],color=INK,size=9,ha="center",va="bottom")
            text=(HERE/(sym+".asy")).read_text()
            for px,py,side,label in re.findall(r"PIN (-?\d+) (-?\d+) (\w+) \d+\s+PINATTR PinName (\w+)",text):
                px,py=int(px),int(py)
                h={"LEFT":"left","RIGHT":"right"}.get(side,"center")
                ax.text(x+px+{"LEFT":8,"RIGHT":-8}.get(side,0),y+py+{"TOP":15,"BOTTOM":-12}.get(side,0),
                        label.replace("_"," ",1),color=INK,ha=h,va="center",size=8.1)
            continue
        def xy(u,v):
            m={"R0":(u,v),"R180":(-u,-v),"R270":(v,-u)}[rot]
            return x+m[0],y+m[1]
        def pathline(points):
            axy=[xy(*point) for point in points]
            ax.plot(*zip(*axy),color=INK,lw=1.35)
        if sym=="res":
            pathline([(16,16),(16,30),(6,38),(26,47),(6,56),(26,65),(6,74),(16,82),(16,96)])
        elif sym=="ind":
            for u in (26,46,66,86):
                ax.add_patch(Arc(xy(16,u),20,24,theta1=180,theta2=360,color=INK,lw=1.4))
        elif sym=="cap":
            pathline([(16,0),(16,28)]); pathline([(16,36),(16,64)])
            pathline([(0,28),(32,28)]); pathline([(0,36),(32,36)])
        elif sym=="diode":
            pathline([(16,0),(16,20)]); pathline([(16,44),(16,64)])
            ax.add_patch(Polygon([xy(2,20),xy(30,20),xy(16,44)],fill=False,ec=INK,lw=1.35))
            pathline([(1,44),(31,44)])
        else:
            pathline([(0,16),(0,27)]); pathline([(0,85),(0,96)])
            ax.add_patch(Circle(xy(0,56),29,fill=False,ec=INK,lw=1.35))
            for off,sign in ((45,"+"),(67,"−")):
                ax.text(*xy(0,off),sign,color=INK,size=10,ha="center",va="center")
        horizontal=rot=="R270"
        at=(xy(16,48 if sym=="diode" else 56) if horizontal else
            (x+(31 if sym=="voltage" else 49),y+42))
        label=a["InstName"].replace("VIN_SRC","V1").replace("RFB_","R")
        values={"470u":"470 µF","220u":"220 µH","100n":"100 nF","2.7n":"2.7 nF","1u":"1 µF",
                "24":"24 V","8":"8 Ω","14":"14 Ω","1k":"1 kΩ","2k":"2 kΩ","SB560_DEMO":"SB560 (model)",
                "12.008k":"12.008 kΩ","21.764k":"21.764 kΩ"}
        val=values[a["Value"]]
        if sym=="diode" and not horizontal:
            at=(x+12,y-34)
        if a["InstName"] == "RFB_HI" and path.name.startswith("Buck"):
            at=(x-84,y+42)
        if a["InstName"] == "CFF":
            at=(x-2,y+12)
        ax.text(at[0],at[1]-(23 if horizontal else 0),f"{label}  {val}" if horizontal else f"{label}\n{val}",
                size=9,color=INK,ha="center" if horizontal else "right" if a["InstName"]=="CFF" else "left",va="center")
    for (x,y),n in ends.items():
        if n>=3:
            ax.add_patch(Circle((x,y),4.1,fc=WIRE,ec="none"))
    title="Buck   24 V → 16 V" if path.name.startswith("Buck") else "Boost   24 V → 28 V"
    fig.text(.05,.94,title,weight="bold",size=19,color=INK)
    fig.text(.05,.035,"Rev C  |  LTspice schematic preview  |  Educational behavioral model",
             size=10,color=WIRE)
    fig.subplots_adjust(left=.035,right=.985,top=.91,bottom=.10)
    fig.savefig(path.with_suffix(".png"),dpi=170,facecolor="white")
    plt.close(fig)


for schematic in sorted(HERE.glob("*.asc")):
    render(schematic)
