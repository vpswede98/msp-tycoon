"""Shared helpers for the model scripts in tools/blender/.

Conventions (see docs/ART_DIRECTION.md):
- Units are metres. Real sizes.
- Blender axes: X = width, Y = depth (front faces -Y), Z = up. In Godot the front
  faces +Z. The origin is at the bottom centre unless a script says otherwise.
- Every hard edge gets a small bevel. Shading is smooth with weighted normals.
- Material names are shared between models. Godot replaces some of them with its own
  materials by name (see game/materials/).
- Network ports get an empty named Port_01, Port_02, ... at the mouth of the socket.
"""
import json
import math
import os
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


def srgb(hex_colour):
    """'#RRGGBB' to linear RGB, which is what Blender and glTF store."""
    h = hex_colour.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


# name: (colour, metallic, roughness, emission strength, alpha)
MATERIALS = {
    # Network gear
    "RackSteel": ("#1C232B", 0.55, 0.48, 0.0, 1.0),
    "PortShield": ("#A9A9A2", 0.9, 0.38, 0.0, 1.0),
    "PortCavity": ("#0B0B0C", 0.0, 0.9, 0.0, 1.0),
    "Gold": ("#C9A548", 1.0, 0.3, 0.0, 1.0),
    "LedOff": ("#39403A", 0.0, 0.25, 0.0, 1.0),
    "PrintLight": ("#C4C7C6", 0.0, 0.7, 0.0, 1.0),
    "PrintDark": ("#2A2A29", 0.0, 0.7, 0.0, 1.0),
    "StickerWhite": ("#E4E1D6", 0.0, 0.6, 0.0, 1.0),
    # PC, monitor, keyboard
    "CaseBeigeSteel": ("#B9B3A2", 0.0, 0.5, 0.0, 1.0),
    "CasePlastic": ("#BEB8A6", 0.0, 0.62, 0.0, 1.0),
    "CasePlasticDark": ("#8C877A", 0.0, 0.6, 0.0, 1.0),
    "BareZinc": ("#9A9C9B", 0.9, 0.42, 0.0, 1.0),
    "BlackPlastic": ("#1B1B1C", 0.0, 0.5, 0.0, 1.0),
    "ScreenBezel": ("#17181A", 0.0, 0.38, 0.0, 1.0),
    "SilverPlastic": ("#A6A9AB", 0.35, 0.4, 0.0, 1.0),
    "ScreenGlass": ("#050607", 0.0, 0.18, 0.0, 1.0),
    "ConnBlue": ("#2B4C8C", 0.0, 0.5, 0.0, 1.0),
    "ConnPurple": ("#6B4A8A", 0.0, 0.5, 0.0, 1.0),
    "ConnGreen": ("#3F8A5A", 0.0, 0.5, 0.0, 1.0),
    "ConnPink": ("#C9788F", 0.0, 0.5, 0.0, 1.0),
    "RubberBlack": ("#161616", 0.0, 0.95, 0.0, 1.0),
    # Wood and room
    "Beech": ("#B98A56", 0.0, 0.45, 0.0, 1.0),
    "Pine": ("#D2B07A", 0.0, 0.7, 0.0, 1.0),
    "Chipboard": ("#B79E73", 0.0, 0.85, 0.0, 1.0),
    "WhitePaintWood": ("#D6D2C6", 0.0, 0.55, 0.0, 1.0),
    "ScrewZinc": ("#8E9087", 0.9, 0.5, 0.0, 1.0),
    "Cardboard": ("#A47C4F", 0.0, 0.9, 0.0, 1.0),
    "BeerMat": ("#C9C2A8", 0.0, 0.9, 0.0, 1.0),
    "KopparboOrange": ("#D4641F", 0.0, 0.8, 0.0, 1.0),
    "PackingTape": ("#B08D57", 0.0, 0.35, 0.0, 1.0),
    "MaskingTape": ("#D8C79A", 0.0, 0.85, 0.0, 1.0),
    # Props
    "MugEnamel": ("#E3DCC3", 0.0, 0.22, 0.0, 1.0),
    "MugRim": ("#2F5B3C", 0.0, 0.22, 0.0, 1.0),
    "Coffee": ("#1A0E08", 0.0, 0.08, 0.0, 1.0),
    "ThermosSteel": ("#B5B7B8", 1.0, 0.34, 0.0, 1.0),
    "LampEnamel": ("#1E1E1F", 0.2, 0.3, 0.0, 1.0),
    "LampInner": ("#E6E2D6", 0.0, 0.5, 0.0, 1.0),
    "BulbGlow": ("#FFB56B", 0.0, 0.4, 6.0, 1.0),
    "OpalGlow": ("#FFE0B4", 0.0, 0.35, 1.5, 1.0),
    "TyreRubber": ("#131313", 0.0, 0.9, 0.0, 1.0),
    "RimSteel": ("#8D9094", 0.85, 0.45, 0.0, 1.0),
    "RadiatorWhite": ("#D6D3C8", 0.1, 0.4, 0.0, 1.0),
    "FixtureWhite": ("#CFCDC4", 0.0, 0.5, 0.0, 1.0),
    "TubeGlowA": ("#E6F0DC", 0.0, 0.4, 4.0, 1.0),
    "TubeGlowB": ("#DDF2D2", 0.0, 0.4, 3.4, 1.0),
    "WindowGlass": ("#9FB4C4", 0.0, 0.05, 0.0, 0.12),
    "CandleWhite": ("#E9E5DA", 0.0, 0.5, 0.0, 1.0),
    "StripWhite": ("#D8D4C6", 0.0, 0.45, 0.0, 1.0),
    "SocketDark": ("#2A2A2A", 0.0, 0.6, 0.0, 1.0),
    "RockerGlow": ("#FF6A2A", 0.0, 0.4, 1.5, 1.0),
    "ClearPlastic": ("#C9D2D6", 0.0, 0.1, 0.0, 0.35),
    "PaintTin": ("#7C8086", 0.9, 0.5, 0.0, 1.0),
    "PaintDrip": ("#C9C7BD", 0.0, 0.5, 0.0, 1.0),
    "KeyLight": ("#CFCAB9", 0.0, 0.55, 0.0, 1.0),
    "FaluRed": ("#8E2B22", 0.0, 0.7, 0.0, 1.0),
    "PadBlue": ("#2E4A66", 0.0, 0.9, 0.0, 1.0),
    "DriveFace": ("#C6C0AE", 0.0, 0.5, 0.0, 1.0),
    # Stage (a): fibre box, new Tallnet gear, the shop's boxes, papers
    "TallnetPlastic": ("#1E252C", 0.0, 0.46, 0.0, 1.0),
    "RackSteelNew": ("#1C232B", 0.55, 0.42, 0.0, 1.0),
    "FibreGrey": ("#B3B4AD", 0.0, 0.55, 0.0, 1.0),
    "FibreGreyDark": ("#8B8D88", 0.0, 0.6, 0.0, 1.0),
    "ConduitWhite": ("#D9D7CC", 0.0, 0.5, 0.0, 1.0),
    "FibreYellow": ("#D2A91E", 0.0, 0.45, 0.0, 1.0),
    "Putty": ("#8F8E88", 0.0, 0.9, 0.0, 1.0),
    "StadsnatGreen": ("#245B52", 0.0, 0.6, 0.0, 1.0),
    "AdapterGrey": ("#3A3B3D", 0.0, 0.5, 0.0, 1.0),
    "ShopTape": ("#D9D2BC", 0.0, 0.3, 0.0, 1.0),
    "CardboardDark": ("#6F5234", 0.0, 0.95, 0.0, 1.0),
    "Paper": ("#EFE8D6", 0.0, 0.85, 0.0, 1.0),
    "CopyPaper": ("#E4DFD0", 0.0, 0.85, 0.0, 1.0),
    "PaperGloss": ("#E9E6DC", 0.0, 0.42, 0.0, 1.0),
    "PaperShade": ("#CFC7B2", 0.0, 0.85, 0.0, 1.0),
    "PaperEdge": ("#DDD5C0", 0.0, 0.9, 0.0, 1.0),
    "CoffeeStain": ("#B79C74", 0.0, 0.6, 0.0, 1.0),
    "BookBlack": ("#23211F", 0.0, 0.8, 0.0, 1.0),
    "BookCloth": ("#6E2A22", 0.0, 0.9, 0.0, 1.0),
    "BookClothWorn": ("#9A6A58", 0.0, 0.95, 0.0, 1.0),
    "Greyboard": ("#8E8778", 0.0, 0.95, 0.0, 1.0),
    "PenWhite": ("#DCD8CC", 0.0, 0.3, 0.0, 1.0),
    "CalendarCard": ("#D9D4C4", 0.0, 0.8, 0.0, 1.0),
    "CalendarBlue": ("#2B3F55", 0.0, 0.7, 0.0, 1.0),
    "PrintRed": ("#A8392B", 0.0, 0.7, 0.0, 1.0),
    # Stage (b): the server and how it got here, the extension lead, Micke's laptop, papers
    "ServerShell": ("#A19D8F", 0.15, 0.5, 0.0, 1.0),
    "ServerBezel": ("#ABA797", 0.0, 0.6, 0.0, 1.0),
    "ServerCage": ("#2B2D2F", 0.0, 0.55, 0.0, 1.0),
    "ServerBlank": ("#3A3C3E", 0.0, 0.6, 0.0, 1.0),
    "ServerTouch": ("#7D3F2C", 0.0, 0.5, 0.0, 1.0),
    "BlanketGrey": ("#8F9091", 0.0, 0.97, 0.0, 1.0),
    "BlanketSeam": ("#55585E", 0.0, 0.95, 0.0, 1.0),
    "StrapThread": ("#4A2C1A", 0.0, 0.85, 0.0, 1.0),
    "StrapWeb": ("#8A5530", 0.0, 0.8, 0.0, 1.0),
    "LampTube": ("#E6F0DC", 0.0, 0.4, 1.0, 1.0),
    "CordWhite": ("#CFCBBE", 0.0, 0.5, 0.0, 1.0),
    "CordBrown": ("#3C1D10", 0.0, 0.62, 0.0, 1.0),
    "LaptopLid": ("#2C3034", 0.25, 0.42, 0.0, 1.0),
    "LaptopDeck": ("#4A4C4E", 0.1, 0.5, 0.0, 1.0),
    "TeamYellow": ("#B8952F", 0.0, 0.45, 0.0, 1.0),
    "TeamRed": ("#8F3327", 0.0, 0.45, 0.0, 1.0),
    "TeamBlue": ("#2F4C6B", 0.0, 0.45, 0.0, 1.0),
    "CrateRed": ("#74392E", 0.0, 0.6, 0.0, 1.0),
    "CrateBlue": ("#3A4E5E", 0.0, 0.6, 0.0, 1.0),
    "Newsprint": ("#CFCABB", 0.0, 0.95, 0.0, 1.0),
    "NewsInk": ("#3B3A38", 0.0, 0.9, 0.0, 1.0),
    "NewsGrey": ("#8E8A80", 0.0, 0.9, 0.0, 1.0),
    "PenBlue": ("#27324F", 0.0, 0.6, 0.0, 1.0),
    "FormGreen": ("#3E6652", 0.0, 0.8, 0.0, 1.0),
    "CarbonYellow": ("#D6C992", 0.0, 0.85, 0.0, 1.0),
    "CarbonPink": ("#CDA79B", 0.0, 0.85, 0.0, 1.0),
    "LcdDeskGreen": ("#2A4A3E", 0.0, 0.3, 0.5, 1.0),
    "LcdGrey": ("#B9B8B0", 0.0, 0.3, 0.7, 1.0),
    "LcdTitle": ("#3A5F95", 0.0, 0.3, 0.7, 1.0),
    "LcdBlack": ("#0A0C0C", 0.0, 0.3, 0.2, 1.0),
    "LcdText": ("#D5DAD2", 0.0, 0.3, 1.0, 1.0),
    # Stage (c): the wall shelf, the shop's parcels, Ingegerd's letter
    "KraftPaper": ("#B18C5C", 0.0, 0.8, 0.0, 1.0),
    "WallPlug": ("#7D7F80", 0.0, 0.7, 0.0, 1.0),
    "WallHole": ("#4B4843", 0.0, 0.95, 0.0, 1.0),
    "StampSky": ("#7C94A6", 0.0, 0.6, 0.0, 1.0),
    "StampRust": ("#A05A3A", 0.0, 0.6, 0.0, 1.0),
    # Chapter 2: Kvarnbackens Tandvård, the network gear (make_clinic_gear.py)
    "TallnetOld": ("#20272E", 0.0, 0.52, 0.0, 1.0),
    "KvittaGrey": ("#A9ABA6", 0.0, 0.5, 0.0, 1.0),
    "KvittaDark": ("#3B4042", 0.0, 0.55, 0.0, 1.0),
    "KvittaLcd": ("#8E9C78", 0.0, 0.25, 0.25, 1.0),
    "KeyStop": ("#9C3A2E", 0.0, 0.5, 0.0, 1.0),
    "KeyBack": ("#C2A347", 0.0, 0.5, 0.0, 1.0),
    "KeyOk": ("#4C7A4E", 0.0, 0.5, 0.0, 1.0),
    "PanelBlack": ("#26282A", 0.3, 0.55, 0.0, 1.0),
    "CableOldGrey": ("#A5A399", 0.0, 0.6, 0.0, 1.0),
    "SocketIvory": ("#D3CDBA", 0.0, 0.45, 0.0, 1.0),
    "TrunkWhite": ("#D6D3C7", 0.0, 0.5, 0.0, 1.0),
    "LabelTape": ("#2B2E33", 0.0, 0.35, 0.0, 1.0),
    "ScuffGrey": ("#6B6963", 0.0, 0.8, 0.0, 1.0),
    "CorvaneWhite": ("#CDCDC6", 0.0, 0.5, 0.0, 1.0),
    "CorvaneBlue": ("#2F5560", 0.0, 0.45, 0.0, 1.0),
    "WarnYellow": ("#C9A63C", 0.0, 0.5, 0.0, 1.0),
    # Chapter 2: the clinic's rooms and what is in them (make_clinic.py)
    "TrimWhite": ("#D9D6CA", 0.0, 0.42, 0.0, 1.0),
    "VinylCove": ("#A3ABA6", 0.0, 0.45, 0.0, 1.0),
    "BeechWorn": ("#B5976F", 0.0, 0.42, 0.0, 1.0),
    "BeechPale": ("#D3BC95", 0.0, 0.62, 0.0, 1.0),
    "PlugBeech": ("#A57F50", 0.0, 0.5, 0.0, 1.0),
    "GuardGrey": ("#9C9D97", 0.0, 0.45, 0.0, 1.0),
    "WindowPaint": ("#D8D6CC", 0.0, 0.4, 0.0, 1.0),
    "Limestone": ("#8E8C82", 0.0, 0.55, 0.0, 1.0),
    "PaneInner": ("#B8C4C6", 0.0, 0.05, 0.0, 0.06),
    "PaneFrosted": ("#C9D3D0", 0.0, 0.5, 0.25, 0.92),
    "SlatWhite": ("#D9D8D0", 0.0, 0.5, 0.0, 1.0),
    "HandleAlu": ("#A9AAA6", 0.75, 0.36, 0.0, 1.0),
    "RadiatorEnamel": ("#D6D3C6", 0.0, 0.35, 0.0, 1.0),
    "DoorOak": ("#A0835C", 0.0, 0.45, 0.0, 1.0),
    "DoorPaint": ("#D8D5C9", 0.0, 0.42, 0.0, 1.0),
    "KickSteel": ("#9FA09C", 0.8, 0.42, 0.0, 1.0),
    "KickGrey": ("#A9A89F", 0.0, 0.5, 0.0, 1.0),
    "PlateBrown": ("#5B4030", 0.0, 0.4, 0.0, 1.0),
    "PineOld": ("#B4905C", 0.0, 0.75, 0.0, 1.0),
    "BagWhite": ("#CFCDC6", 0.0, 0.4, 0.0, 1.0),
    "BagYellowish": ("#B7A878", 0.0, 0.4, 0.0, 1.0),
    "PaperOld": ("#DCD0B0", 0.0, 0.85, 0.0, 1.0),
    "TapeOld": ("#C2A565", 0.0, 0.35, 0.0, 1.0),
    "DeskLaminate": ("#B9BFB4", 0.0, 0.4, 0.0, 1.0),
    "DeskLaminateNew": ("#BFC4BB", 0.0, 0.36, 0.0, 1.0),
    "DeskTop": ("#CFCCC0", 0.0, 0.45, 0.0, 1.0),
    "PlinthDark": ("#4B4B47", 0.0, 0.6, 0.0, 1.0),
    "DustGrey": ("#8D8981", 0.0, 0.98, 0.0, 1.0),
    "PhoneGrey": ("#A3A5A3", 0.0, 0.5, 0.0, 1.0),
    "PhoneDark": ("#4A4D4F", 0.0, 0.55, 0.0, 1.0),
    "TraySmoke": ("#5C5A55", 0.0, 0.25, 0.0, 1.0),
    "MugStone": ("#B9AE97", 0.0, 0.35, 0.0, 1.0),
    "CardMint": ("#A9C2B4", 0.0, 0.8, 0.0, 1.0),
    "BookOil": ("#2A2C2F", 0.0, 0.45, 0.0, 1.0),
    "NotePaper": ("#E6E0CC", 0.0, 0.85, 0.0, 1.0),
    "PencilRed": ("#9A3B2C", 0.0, 0.4, 0.0, 1.0),
    "SignBrown": ("#7A4A2C", 0.0, 0.62, 0.0, 1.0),
    "SignNew": ("#8F6040", 0.0, 0.5, 0.0, 1.0),
    "CabinetSteel": ("#9EA294", 0.0, 0.42, 0.0, 1.0),
    "WaterRing": ("#8C8E80", 0.0, 0.6, 0.0, 1.0),
    "PotTerra": ("#A0603F", 0.0, 0.8, 0.0, 1.0),
    "PotSoil": ("#3A2C20", 0.0, 0.95, 0.0, 1.0),
    "LeafGreen": ("#5D7F45", 0.0, 0.5, 0.0, 1.0),
    "LeafDark": ("#3F6138", 0.0, 0.5, 0.0, 1.0),
    "LeafPale": ("#B9C495", 0.0, 0.55, 0.0, 1.0),
    "LeafDry": ("#A58A55", 0.0, 0.8, 0.0, 1.0),
    "ChairBlue": ("#46566A", 0.0, 0.92, 0.0, 1.0),
    "CrochetRust": ("#A05A3A", 0.0, 0.95, 0.0, 1.0),
    "CrochetCream": ("#D3C7A6", 0.0, 0.95, 0.0, 1.0),
    "MakerCream": ("#CDC3A8", 0.0, 0.4, 0.0, 1.0),
    "MakerBrown": ("#4A3426", 0.0, 0.45, 0.0, 1.0),
    "PotGlass": ("#A9B4B2", 0.0, 0.06, 0.0, 0.22),
    "TrayBirch": ("#C9A878", 0.0, 0.4, 0.0, 1.0),
    "SugarBlue": ("#4C6A8A", 0.0, 0.7, 0.0, 1.0),
    "WoolBrown": ("#6E4C34", 0.0, 0.95, 0.0, 1.0),
    "WoolBrownWorn": ("#7A583F", 0.0, 0.95, 0.0, 1.0),
    "WoolBrownDark": ("#4A3222", 0.0, 0.95, 0.0, 1.0),
    "TubeGrey": ("#8B8E90", 0.5, 0.4, 0.0, 1.0),
    "ClothBlueGrey": ("#5F6F7A", 0.0, 0.92, 0.0, 1.0),
    "ClothStain": ("#4A5359", 0.0, 0.92, 0.0, 1.0),
    "PetrolDeep": ("#2C4A56", 0.0, 0.7, 0.0, 1.0),
    "FriendSkinPrint": ("#C79A80", 0.0, 0.5, 0.0, 1.0),
    "TankOak": ("#7F6347", 0.0, 0.4, 0.0, 1.0),
    "TankPane": ("#A9C9C2", 0.0, 0.04, 0.0, 0.07),
    "TankBack": ("#2B5560", 0.0, 0.8, 0.0, 1.0),
    "WaterTop": ("#BFDCD6", 0.0, 0.05, 0.0, 0.35),
    "TankGlow": ("#E9F6F2", 0.0, 0.4, 0.75, 1.0),
    "Gravel": ("#A48F6C", 0.0, 0.9, 0.0, 1.0),
    "GravelLight": ("#C7B897", 0.0, 0.85, 0.0, 1.0),
    "GravelDark": ("#6D6353", 0.0, 0.9, 0.0, 1.0),
    "StoneGrey": ("#6C6F6B", 0.0, 0.85, 0.0, 1.0),
    "StoneWarm": ("#8D7560", 0.0, 0.85, 0.0, 1.0),
    "RootBrown": ("#54392A", 0.0, 0.85, 0.0, 1.0),
    "WaterGrass": ("#5E8A3E", 0.0, 0.5, 0.0, 1.0),
    "WaterGrassDark": ("#3D6637", 0.0, 0.5, 0.0, 1.0),
    "FoodYellow": ("#B99A3E", 0.0, 0.45, 0.0, 1.0),
    "NetGreen": ("#4F7A62", 0.0, 0.8, 0.0, 0.75),
    "FishBlue": ("#3E7E96", 0.2, 0.3, 0.0, 1.0),
    "FishSilver": ("#B9BFBC", 0.4, 0.3, 0.0, 1.0),
    "FishRed": ("#B5402E", 0.0, 0.4, 0.0, 1.0),
    "FishGold": ("#B08A48", 0.2, 0.35, 0.0, 1.0),
    "FishGoldPale": ("#CDB98A", 0.2, 0.35, 0.0, 1.0),
    "FishBrown": ("#5A4A38", 0.0, 0.5, 0.0, 1.0),
    "FishFin": ("#B9B49A", 0.0, 0.4, 0.0, 0.7),
    "MittenRed": ("#8E3A30", 0.0, 0.97, 0.0, 1.0),
    "MatRib": ("#45474A", 0.0, 0.97, 0.0, 1.0),
    "DrawingPaper": ("#D9D5C2", 0.0, 0.8, 0.0, 1.0),
    "PetalRed": ("#B24334", 0.0, 0.7, 0.0, 1.0),
    "BirdGrey": ("#8B8F8C", 0.0, 0.6, 0.0, 1.0),
    "CoverBlue": ("#6F9DB8", 0.0, 0.45, 0.0, 1.0),
    "ShelfOld": ("#B7AD96", 0.0, 0.6, 0.0, 1.0),
    "RustRing": ("#7A5236", 0.0, 0.85, 0.0, 1.0),
    "BucketRed": ("#8A3F34", 0.0, 0.5, 0.0, 1.0),
    "DirtyWater": ("#4C4A40", 0.0, 0.1, 0.0, 1.0),
    "MopGrey": ("#8A867B", 0.0, 0.97, 0.0, 1.0),
    "MopLight": ("#A8A395", 0.0, 0.97, 0.0, 1.0),
    "ClothBlueRag": ("#6F8494", 0.0, 0.95, 0.0, 1.0),
    "VacGreen": ("#4F6457", 0.0, 0.45, 0.0, 1.0),
    "CardboardDamp": ("#8E7049", 0.0, 0.92, 0.0, 1.0),
    "BottleGreen": ("#4E7A58", 0.0, 0.35, 0.0, 1.0),
    "BottleWhite": ("#CFCFC8", 0.0, 0.4, 0.0, 1.0),
    "FixtureYellowed": ("#CFC6AA", 0.0, 0.5, 0.0, 1.0),
    "CupboardGlow": ("#E6F0DC", 0.0, 0.4, 3.4, 1.0),
    "OpalWarm": ("#FFE8C8", 0.0, 0.3, 1.7, 1.0),
    "OpalCold": ("#E4EDF4", 0.0, 0.35, 1.8, 1.0),
    "CeilingMark": ("#E3E1D8", 0.0, 0.9, 0.0, 1.0),
    "FlySpeck": ("#6A5338", 0.0, 0.9, 0.0, 1.0),
    "CabinetWhite": ("#D6D6CE", 0.0, 0.38, 0.0, 1.0),
    "TopGrey": ("#9CA5A2", 0.0, 0.4, 0.0, 1.0),
    "SinkSteel": ("#A9ACAB", 0.85, 0.34, 0.0, 1.0),
    "SinkShade": ("#5C605F", 0.8, 0.4, 0.0, 1.0),
    "Chrome": ("#BDBFBF", 0.95, 0.16, 0.0, 1.0),
    "GloveBoxA": ("#B9C6CC", 0.0, 0.6, 0.0, 1.0),
    "GloveBoxB": ("#C6CFC0", 0.0, 0.6, 0.0, 1.0),
    "GloveWhite": ("#D9D2C0", 0.0, 0.7, 0.0, 1.0),
    "Plaster": ("#D8D0BC", 0.0, 0.95, 0.0, 1.0),
    "UnitWhite": ("#D2D1C7", 0.0, 0.34, 0.0, 1.0),
    "ChairHide": ("#5E7A78", 0.0, 0.42, 0.0, 1.0),
    "ChairHideDark": ("#445B59", 0.0, 0.5, 0.0, 1.0),
    "FootPlastic": ("#C9D2D2", 0.0, 0.12, 0.0, 0.25),
    "HoseGrey": ("#9A9D9A", 0.0, 0.5, 0.0, 1.0),
    "SpitGlass": ("#B5CBC6", 0.0, 0.08, 0.0, 0.6),
    "CupPlastic": ("#DADAD4", 0.0, 0.35, 0.0, 1.0),
    "LampFacet": ("#E9EAE2", 0.3, 0.12, 0.0, 1.0),
    "ConePlastic": ("#B9B8AC", 0.0, 0.4, 0.0, 1.0),
    "ApronGreen": ("#5B6A56", 0.0, 0.5, 0.0, 1.0),
    "ApronDark": ("#3E4A3C", 0.0, 0.6, 0.0, 1.0),
    "ChartWhite": ("#DEDBCB", 0.0, 0.8, 0.0, 1.0),
    "ChartShallow": ("#B7CDD3", 0.0, 0.8, 0.0, 1.0),
    "ChartShoal": ("#93B4C0", 0.0, 0.8, 0.0, 1.0),
    "ChartLand": ("#D2BC7C", 0.0, 0.8, 0.0, 1.0),
    "ChartInk": ("#5A5E60", 0.0, 0.8, 0.0, 1.0),
    "ChartMagenta": ("#9C4A5C", 0.0, 0.8, 0.0, 1.0),
    "UmbrellaBlack": ("#24262A", 0.0, 0.8, 0.0, 1.0),
    "ExtinguisherRed": ("#9A2A20", 0.0, 0.32, 0.0, 1.0),
    "BrassPin": ("#B79A54", 0.8, 0.35, 0.0, 1.0),
    # Chapter 2: the premises, a hairdresser's until this spring (make_office.py)
    "ShopTeak": ("#6E4327", 0.0, 0.42, 0.0, 1.0),
    "ShopTeakBare": ("#94795C", 0.0, 0.8, 0.0, 1.0),
    "SalonTrim": ("#CFC5B0", 0.0, 0.4, 0.0, 1.0),
    "ShopPane": ("#A9B6B4", 0.0, 0.05, 0.0, 0.08),
    "GlueFilm": ("#BDB5A0", 0.0, 0.8, 0.0, 0.20),
    "BrownPaper": ("#A67C4E", 0.0, 0.8, 0.0, 1.0),
    "MirrorBack": ("#77563A", 0.0, 0.8, 0.0, 1.0),
    "MirrorGilt": ("#A98C58", 0.35, 0.45, 0.0, 1.0),
    "MirrorGiltWorn": ("#CDBF9F", 0.0, 0.6, 0.0, 1.0),
    "MirrorEdge": ("#8FA39C", 0.2, 0.12, 0.0, 1.0),
    "TowelRose": ("#B08A82", 0.0, 0.97, 0.0, 1.0),
    "TowelSand": ("#BFB08F", 0.0, 0.97, 0.0, 1.0),
    "TowelTeal": ("#5C7976", 0.0, 0.97, 0.0, 1.0),
    "BasinRose": ("#BC9A8C", 0.0, 0.16, 0.0, 1.0),
    "TileCream": ("#CEC2A8", 0.0, 0.2, 0.0, 1.0),
    "TileNew": ("#D8D3C6", 0.0, 0.18, 0.0, 1.0),
    "Grout": ("#8F8672", 0.0, 0.95, 0.0, 1.0),
    "LimeScale": ("#D6CFC0", 0.0, 0.8, 0.0, 1.0),
    "HoodCream": ("#CDC2A6", 0.0, 0.34, 0.0, 1.0),
    "HoodSmoke": ("#4A3B31", 0.0, 0.12, 0.0, 0.62),
    "HoodMesh": ("#5F5B52", 0.6, 0.5, 0.0, 1.0),
    "VinylRust": ("#7C4634", 0.0, 0.4, 0.0, 1.0),
    "VinylRustWorn": ("#96664F", 0.0, 0.6, 0.0, 1.0),
    "VinylBlack": ("#26231F", 0.0, 0.42, 0.0, 1.0),
    "VinylBlackWorn": ("#45403A", 0.0, 0.65, 0.0, 1.0),
    "SilverTape": ("#8D8F8E", 0.3, 0.42, 0.0, 1.0),
    "CounterSalmon": ("#B98E78", 0.0, 0.4, 0.0, 1.0),
    "CounterTop": ("#CFC3AA", 0.0, 0.36, 0.0, 1.0),
    "CounterGhost": ("#DED6C4", 0.0, 0.3, 0.0, 1.0),
    "CounterGrime": ("#9A8B70", 0.0, 0.75, 0.0, 1.0),
    "EdgeTeal": ("#44625F", 0.0, 0.45, 0.0, 1.0),
    "HookBrass": ("#A9874A", 0.85, 0.36, 0.0, 1.0),
    "EnamelWhite": ("#D9D3C2", 0.0, 0.25, 0.0, 1.0),
    "CapeCloth": ("#3D403B", 0.0, 0.55, 0.0, 1.0),
    "CapeTrim": ("#8C8279", 0.0, 0.7, 0.0, 1.0),
    "FeltBoard": ("#2A2A28", 0.0, 0.95, 0.0, 1.0),
    "LetterWhite": ("#D6D1C2", 0.0, 0.5, 0.0, 1.0),
    "CombBlue": ("#5A7F96", 0.0, 0.1, 0.0, 0.55),
    "CombBlack": ("#1D1C1B", 0.0, 0.4, 0.0, 1.0),
    "ShelfGlass": ("#9DB5AC", 0.0, 0.06, 0.0, 0.3),
    "CurlerPink": ("#B77F86", 0.0, 0.6, 0.0, 1.0),
    "CurlerGreen": ("#7C9A7C", 0.0, 0.6, 0.0, 1.0),
    "CurlerYellow": ("#C2A868", 0.0, 0.6, 0.0, 1.0),
    "ShampooGreen": ("#7F8F5C", 0.0, 0.4, 0.0, 1.0),
    "ShampooAmber": ("#8A5A2C", 0.0, 0.3, 0.0, 1.0),
    "HairGrey": ("#7E7871", 0.0, 0.95, 0.0, 1.0),
    "HairBrown": ("#4A3526", 0.0, 0.95, 0.0, 1.0),
    "BristleTan": ("#A98A5C", 0.0, 0.95, 0.0, 1.0),
    "OpalLit": ("#FFE2BC", 0.0, 0.3, 2.2, 1.0),
    "OpalDead": ("#B9B2A2", 0.0, 0.28, 0.0, 1.0),
    "DoorBlue": ("#8FA0A0", 0.0, 0.42, 0.0, 1.0),
    "DoorBlueUnder": ("#C4B795", 0.0, 0.6, 0.0, 1.0),
    "CoilBlue": ("#3A5F86", 0.0, 0.5, 0.0, 1.0),
    "CoilGrey": ("#8C8E8C", 0.0, 0.5, 0.0, 1.0),
    "PlasterPatch": ("#C6BDA9", 0.0, 0.95, 0.0, 1.0),
    # Chapter 2, stage (c): Marja-Leena's bag, the candle, the note (make_marja.py, make_care_night_things.py)
    "BagWeave": ("#5B6B78", 0.0, 0.5, 0.0, 1.0),
    "BagWeavePale": ("#B9B4A4", 0.0, 0.5, 0.0, 1.0),
    "BagWeaveRed": ("#8A443B", 0.0, 0.5, 0.0, 1.0),
    "BagInside": ("#3A4148", 0.0, 0.8, 0.0, 1.0),
    "ThermosRed": ("#7C332B", 0.0, 0.35, 0.0, 1.0),
    "CandleLid": ("#A88F55", 0.8, 0.4, 0.0, 1.0),
    "CandleShell": ("#E4DFD2", 0.0, 0.3, 0.0, 0.62),
    "CandleFlame": ("#FFB45E", 0.0, 0.5, 5.0, 1.0),
    "NoteSquares": ("#B7BFC0", 0.0, 0.85, 0.0, 1.0),
    # The churchyard (make_churchyard.py)
    "GraveBlack": ("#2B2C2E", 0.0, 0.35, 0.0, 1.0),
    "GraveIron": ("#26272A", 0.6, 0.6, 0.0, 1.0),
    "GraveGranite": ("#7B7974", 0.0, 0.8, 0.0, 1.0),
    "GraveWarm": ("#7D7168", 0.0, 0.8, 0.0, 1.0),
    "GraveGilt": ("#9C8146", 0.7, 0.45, 0.0, 1.0),
    "GraveRust": ("#5E3D2C", 0.1, 0.85, 0.0, 1.0),
    "GraveSnow": ("#C3CFDB", 0.0, 0.9, 0.0, 1.0),
    # Chapter 2, stage (c3): the Bergfors G240 and the start lamp (make_care_c3_things.py)
    "G240Shell": ("#8B8E8D", 0.2, 0.48, 0.0, 1.0),
    "G240Bezel": ("#3B3F42", 0.0, 0.55, 0.0, 1.0),
    "G240Door": ("#4A4F52", 0.0, 0.5, 0.0, 1.0),
    "G240Film": ("#BCD3DF", 0.0, 0.12, 0.0, 0.30),
    "TrackPaint": ("#3F4643", 0.1, 0.62, 0.0, 1.0),
    "TrackRust": ("#5B3322", 0.1, 0.92, 0.0, 1.0),
    "TrackRustMid": ("#683C28", 0.1, 0.92, 0.0, 1.0),
    "TrackRustPale": ("#7D4A30", 0.1, 0.88, 0.0, 1.0),
    "TrackTin": ("#8F9391", 0.6, 0.5, 0.0, 1.0),
    "TrackMud": ("#5F4E3B", 0.0, 0.97, 0.0, 1.0),
    "TrackMudDry": ("#8B7759", 0.0, 0.97, 0.0, 1.0),
    "RelayGrey": ("#9DA09C", 0.0, 0.55, 0.0, 1.0),
    "StartRedGlass": ("#66150F", 0.0, 0.1, 0.0, 1.0),
    "StartGreenGlass": ("#174C31", 0.0, 0.1, 0.0, 1.0),
    "StartRedRim": ("#B0120A", 0.0, 0.2, 0.7, 1.0),
    "StartRedLit": ("#DC1A0C", 0.0, 0.2, 1.4, 1.0),
    "StartRedCore": ("#FF4A20", 0.0, 0.2, 2.4, 1.0),
    "StartGreenRim": ("#07702E", 0.0, 0.2, 0.7, 1.0),
    "StartGreenLit": ("#0E9C3E", 0.0, 0.2, 1.3, 1.0),
    "StartGreenCore": ("#4FE07A", 0.0, 0.2, 1.9, 1.0),
}


# How finely the curves of printed letters are cut. A script with much small print lowers it.
TEXT_STEPS = 12


def _material(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    colour, metallic, roughness, emission, alpha = MATERIALS[name]
    rgb = srgb(colour)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
    return mat


def _matrix(loc, rot):
    return Matrix.Translation(Vector(loc)) @ Euler(tuple(math.radians(a) for a in rot), "XYZ").to_matrix().to_4x4()


class Part:
    """One mesh object. Primitives are merged into a single mesh."""

    def __init__(self, model, name, weighted=True):
        self.model = model
        self.name = name
        self.weighted = weighted
        self.bm = bmesh.new()
        self.bm.loops.layers.uv.new("UVMap")
        self.mats = []
        self.xform = Matrix.Identity(4)

    def _mat_index(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def _merge(self, tmp, mat, loc, rot):
        index = self._mat_index(mat)
        for face in tmp.faces:
            face.material_index = index
            face.smooth = True
        bmesh.ops.transform(tmp, matrix=self.xform @ _matrix(loc, rot), verts=tmp.verts)
        mesh = bpy.data.meshes.new("tmp")
        tmp.to_mesh(mesh)
        tmp.free()
        self.bm.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)

    def box(self, size, loc, mat, rot=(0, 0, 0), bevel=0.0015, segs=1):
        """A box centred on loc. UVs are in metres with U along the longest side."""
        size = Vector(size)
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        geom = bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.scale(tmp, vec=size, verts=geom["verts"])
        if bevel > 0.0:
            limit = min(size) * 0.45
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=min(bevel, limit), offset_type="OFFSET",
                            segments=segs, profile=0.5, affect="EDGES")
        longest = max(range(3), key=lambda i: size[i])
        offset = Vector((self.model.rng.random() * 3.0, self.model.rng.random() * 3.0))
        for face in tmp.faces:
            n = face.normal
            axis = max(range(3), key=lambda i: abs(n[i]))
            others = [i for i in range(3) if i != axis]
            if longest in others:
                u_axis = longest
                v_axis = others[0] if others[1] == longest else others[1]
            else:
                u_axis, v_axis = sorted(others, key=lambda i: -size[i])
            for loop in face.loops:
                co = loop.vert.co
                loop[uv].uv = (co[u_axis] + offset.x, co[v_axis] + offset.y)
        self._merge(tmp, mat, loc, rot)
        return self

    def cavity(self, size, loc, mat, rot=(0, 0, 0)):
        """A box open at the front (-Y) with the faces turned inward. For sockets."""
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        geom = bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.scale(tmp, vec=Vector(size), verts=geom["verts"])
        tmp.faces.ensure_lookup_table()
        front = [f for f in tmp.faces if f.normal.y < -0.9]
        bmesh.ops.delete(tmp, geom=front, context="FACES_ONLY")
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
        self._merge(tmp, mat, loc, rot)
        return self

    def lathe(self, profile, mat, loc=(0, 0, 0), rot=(0, 0, 0), segs=24, scale=(1, 1, 1), side="out"):
        """Turn a list of (radius, z) points around Z. Start and end at radius 0 to close it.

        side says which way the faces look: "out" or "in" (from the axis), "up" or "down".
        """
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        rings = []
        for r, z in profile:
            if r <= 1e-7:
                rings.append([tmp.verts.new((0.0, 0.0, z))])
            else:
                rings.append([tmp.verts.new((r * math.cos(2 * math.pi * j / segs),
                                             r * math.sin(2 * math.pi * j / segs), z))
                              for j in range(segs)])
        for a, b in zip(rings[:-1], rings[1:]):
            for j in range(segs):
                k = (j + 1) % segs
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    tmp.faces.new((a[0], b[k], b[j]))
                elif len(b) == 1:
                    tmp.faces.new((a[j], a[k], b[0]))
                else:
                    tmp.faces.new((a[j], a[k], b[k], b[j]))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        score = 0.0
        for face in tmp.faces:
            c = face.calc_center_median()
            ref = Vector((0, 0, 1)) if side in ("up", "down") else Vector((c.x, c.y, 0)).normalized()
            score += face.calc_area() * face.normal.dot(ref)
        if (score < 0.0) != (side in ("in", "down")):
            bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
        for face in tmp.faces:
            for loop in face.loops:
                co = loop.vert.co
                radius = math.hypot(co.x, co.y)
                loop[uv].uv = (math.atan2(co.y, co.x) * max(radius, 0.01), co.z + radius)
        bmesh.ops.scale(tmp, vec=Vector(scale), verts=tmp.verts)
        self._merge(tmp, mat, loc, rot)
        return self

    def quad(self, width, height, loc, mat, rot=(0, 0, 0)):
        """A flat rectangle facing the front (-Y) with UVs from 0 to 1. For screens and labels."""
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        corners = ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))
        verts = [tmp.verts.new((x * width, 0.0, z * height)) for x, z in corners]
        face = tmp.faces.new(verts)
        for loop, (x, z) in zip(face.loops, corners):
            loop[uv].uv = (x + 0.5, z + 0.5)
        self._merge(tmp, mat, loc, rot)
        return self

    def cyl(self, radius, height, loc, mat, rot=(0, 0, 0), segs=16, bevel=0.0):
        """A cylinder standing on loc (its base centre), along local Z."""
        b = min(bevel, radius * 0.45, height * 0.45)
        if b > 0.0:
            profile = [(0, 0), (radius - b, 0), (radius, b), (radius, height - b), (radius - b, height), (0, height)]
        else:
            profile = [(0, 0), (radius, 0), (radius, height), (0, height)]
        return self.lathe(profile, mat, loc, rot, segs)

    def tube(self, points, radius, mat, segs=8, step=0.008, smooth=True, lead="", ends=("", "")):
        """A round tube through a list of points, closed at both ends. For leads, conduit and fibre.

        With smooth, the path is a Catmull-Rom curve through the points, as cables are in the game.
        Something that carries current or a signal gets a name with `lead`: its way is written into the model, where
        tests/cable_clear.gd follows it. `ends` says what holds each end. An empty one has to be at a marker of a socket or a hole.
        """
        pts = [Vector(p) for p in points]
        if smooth and len(pts) > 2:
            path = []
            count = len(pts)
            for i in range(count - 1):
                p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, count - 1)]
                pieces = max(2, math.ceil((p2 - p1).length / step))
                for j in range(pieces):
                    t = j / pieces
                    path.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                       + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
            path.append(pts[-1])
        else:
            path = pts
        if lead:
            self.model.leads.append({"name": lead, "radius": radius, "ends": list(ends), "part": self.name,
                                     "path": [[round(c, 5) for c in self.xform @ p] for p in path]})
        tmp = bmesh.new()
        tmp.loops.layers.uv.new("UVMap")
        prev = (path[1] - path[0]).normalized()
        normal = prev.orthogonal().normalized()
        rings = []
        for i, point in enumerate(path):
            if i == 0:
                tangent = prev
            elif i == len(path) - 1:
                tangent = (path[i] - path[i - 1]).normalized()
            else:
                tangent = (path[i + 1] - path[i - 1]).normalized()
            axis = prev.cross(tangent)
            if axis.length > 1e-8:
                normal = Matrix.Rotation(prev.angle(tangent), 3, axis.normalized()) @ normal
            normal = (normal - tangent * normal.dot(tangent)).normalized()
            binormal = tangent.cross(normal)
            rings.append([tmp.verts.new(point + radius * (math.cos(2 * math.pi * j / segs) * normal
                                                          + math.sin(2 * math.pi * j / segs) * binormal))
                          for j in range(segs)])
            prev = tangent
        for a, b in zip(rings[:-1], rings[1:]):
            for j in range(segs):
                k = (j + 1) % segs
                tmp.faces.new((a[j], a[k], b[k], b[j]))
        tmp.faces.new(list(reversed(rings[0])))
        tmp.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        self._merge(tmp, mat, (0, 0, 0), (0, 0, 0))
        return self

    def poly(self, corners, mat, loc=(0, 0, 0), rot=(0, 0, 0)):
        """One flat face through a list of points, seen from the side they run anticlockwise on."""
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        face = tmp.faces.new([tmp.verts.new(c) for c in corners])
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
        self._merge(tmp, mat, loc, rot)
        return self

    def paper(self, width, height, loc, mat, rot=(0, 0, 0), bend=0.05):
        """A label stuck on something round. It faces the front (-Y), and `bend` is the radius of what it is stuck on."""
        n = max(4, math.ceil(width / bend / 0.14))
        for i in range(n):
            (ax, ay), (bx, by) = [(bend * math.sin(a), bend - bend * math.cos(a)) for a in ((-0.5 + (i + k) / n) * width / bend for k in (0, 1))]
            self.poly([(ax, ay, -height / 2), (bx, by, -height / 2), (bx, by, height / 2), (ax, ay, height / 2)], mat, loc, rot)
        return self

    def text(self, body, size, loc, mat, rot=(0, 0, 0), align="CENTER", bold=False, bend=0.0):
        """Printed text. By default it faces the front (-Y) and reads left to right along X. It is flat, unless `bend` says
        which radius it is printed round: on a tin, flat words stand out in the air at both ends."""
        curve = bpy.data.curves.new("text", "FONT")
        curve.body = body
        curve.size = size
        curve.resolution_u = TEXT_STEPS
        curve.align_x = align
        curve.align_y = "CENTER"
        if bold:
            curve.offset = size * 0.012
        obj = bpy.data.objects.new("text", curve)
        bpy.context.scene.collection.objects.link(obj)
        bpy.context.view_layer.update()
        depsgraph = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
        tmp = bmesh.new()
        tmp.from_mesh(mesh)
        if not tmp.loops.layers.uv:
            tmp.loops.layers.uv.new("UVMap")
        bpy.data.meshes.remove(mesh)
        bpy.data.objects.remove(obj)
        bpy.data.curves.remove(curve)
        bmesh.ops.transform(tmp, matrix=Euler((math.radians(90), 0, 0), "XYZ").to_matrix().to_4x4(), verts=tmp.verts)
        if bend:
            half = max(abs(v.co.x) for v in tmp.verts)
            cut = -half + bend * 0.07
            while cut < half:
                bmesh.ops.bisect_plane(tmp, geom=tmp.verts[:] + tmp.edges[:] + tmp.faces[:], plane_co=(cut, 0, 0), plane_no=(1, 0, 0))
                cut += bend * 0.07
            for v in tmp.verts:
                a = v.co.x / bend
                v.co = Vector((bend * math.sin(a), v.co.y + bend - bend * math.cos(a), v.co.z))
        self._merge(tmp, mat, loc, rot)
        return self

    def build(self, parent):
        mesh = bpy.data.meshes.new(self.name)
        for edge in self.bm.edges:
            if len(edge.link_faces) == 2 and edge.calc_face_angle(0.0) > math.radians(50):
                edge.smooth = False
        self.bm.to_mesh(mesh)
        self.bm.free()
        for name in self.mats:
            mesh.materials.append(_material(name))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if parent is not None:
            obj.parent = parent
        if self.weighted:
            mod = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
            mod.keep_sharp = True
            mod.weight = 60
        return obj


class Model:
    """A model made of one root part and optional child parts and markers."""

    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name = name
        self.rng = random.Random(name)
        self.parts = []
        self.markers = []
        self.leads = []
        self.root = self.part(name)

    def part(self, name, weighted=True):
        part = Part(self, name, weighted)
        self.parts.append(part)
        return part

    def marker(self, name, loc, rot=(0, 0, 0), xform=None):
        if xform is not None:
            loc = tuple(xform @ Vector(loc))
            rot = tuple(math.degrees(a) for a in (xform.to_3x3() @ _matrix((0, 0, 0), rot).to_3x3()).to_euler("XYZ"))
        self.markers.append((name, loc, rot))

    def export(self, path):
        root_obj = self.parts[0].build(None)
        if self.leads:
            root_obj["leads"] = json.dumps(self.leads, separators=(",", ":"))
        tris = 0
        for part in self.parts[1:]:
            part.build(root_obj)
        for name, loc, rot in self.markers:
            empty = bpy.data.objects.new(name, None)
            empty.empty_display_size = 0.005
            empty.parent = root_obj
            empty.location = loc
            empty.rotation_euler = tuple(math.radians(a) for a in rot)
            bpy.context.scene.collection.objects.link(empty)
        os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_extras=bool(self.leads))
        for obj in bpy.data.objects:
            if obj.type == "MESH":
                obj.data.calc_loop_triangles()
                tris += len(obj.data.loop_triangles)
        print("MODEL_EXPORT_OK name=%s tris=%d objects=%d markers=%d path=%s"
              % (self.name, tris, len(self.parts), len(self.markers), path))


def sheet(part, w, h, lift, mat, nx=6, ny=8, back=True):
    """A sheet in the part's frame, facing -Y. lift(u, v) is how far it stands off, in metres."""
    for face_up in ((True, False) if back else (True,)):
        tmp = bmesh.new()
        uv = tmp.loops.layers.uv.new("UVMap")
        rows = []
        for j in range(ny + 1):
            row = []
            for i in range(nx + 1):
                u, v = i / nx, j / ny
                y = -lift(u, v) + (0.0 if face_up else 0.00012)
                row.append((tmp.verts.new(((u - 0.5) * w, y, (v - 0.5) * h)), u, v))
            rows.append(row)
        for j in range(ny):
            for i in range(nx):
                quad = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
                if not face_up:
                    quad.reverse()
                face = tmp.faces.new([q[0] for q in quad])
                for loop, q in zip(face.loops, quad):
                    loop[uv].uv = (q[1], q[2])
        part._merge(tmp, mat, (0, 0, 0), (0, 0, 0))


def out_dir(argv):
    """The output folder: the argument after '--', or assets/models next to tools/."""
    if "--" in argv and len(argv) > argv.index("--") + 1:
        return argv[argv.index("--") + 1]
    here = os.path.dirname(os.path.abspath(__file__))
    return os.path.normpath(os.path.join(here, "..", "..", "assets", "models"))


def drilled(model, part, at, axis, radius=0.0085, deep=0.011):
    """A hole somebody drilled through a board, seen from both sides, with the marker that tests/cable_follow.gd knows it by.

    `at` is the middle of the board, `axis` x or y or z, `deep` half its thickness."""
    side = "xyz".index(axis)
    turn = {"x": (0, 90, 0), "y": (90, 0, 0), "z": (0, 0, 0)}[axis]
    for s in (-1, 1):
        spot = list(at)
        spot[side] += s * (deep + 0.0002)
        part.cyl(radius, 0.0006, tuple(spot), "PortCavity", rot=turn, segs=18)
    way = {"x": (0, 0, 90), "y": (0, 0, 180), "z": (-90, 0, 0)}[axis]
    model.marker("Bore_%03d_%03d_%d" % (round(radius * 10000), round((deep + 0.004) * 10000), len(model.markers)), tuple(at), rot=way)


def rj45_socket(model, part, index, x, z, front_y, tab_up, lamp_z=None):
    """One RJ45 socket set into a front panel at (x, z), facing -Y.

    The opening is 11.7 mm wide, with the latch notch on the tab side. The link light (left)
    and the activity light (right) sit in the panel above the opening, where a plug with its
    boot does not hide them from somebody who stands over it. `lamp_z` puts them elsewhere.
    Adds parts Led_NN and Act_NN, a marker Port_NN at the mouth and Tab_NN on the latch side.
    """
    width, height, depth = 0.0117, 0.0105, 0.014
    notch_w, notch_h = 0.0062, 0.0021
    part.cavity((width, depth, height), (x, front_y + depth / 2, z), "PortCavity")
    sign = 1.0 if tab_up else -1.0
    corner_w = (width - notch_w) / 2
    corner_z = z + sign * (height / 2 - notch_h / 2)
    # Gold contacts on the side away from the tab.
    part.box((0.0088, 0.008, 0.0006), (x, front_y + 0.006, z - sign * (height / 2 - 0.0012)), "Gold", bevel=0.0)
    if lamp_z is None:
        lamp_z = z + height / 2 + 0.0020
    for prefix, side in (("Led", -1.0), ("Act", 1.0)):
        part.box((corner_w, 0.003, notch_h), (x + side * (width / 2 - corner_w / 2), front_y + 0.0016, corner_z),
                 "BlackPlastic", bevel=0.0)
        led = model.part("%s_%02d" % (prefix, index), weighted=False)
        led.xform = part.xform
        led.box((0.0044, 0.002, 0.0022), (x + side * 0.0036, front_y - 0.0004, lamp_z), "LedOff", bevel=0.0003)
    model.marker("Port_%02d" % index, (x, front_y, z - sign * notch_h / 2), xform=part.xform)
    model.marker("Tab_%02d" % index, (x, front_y, corner_z), xform=part.xform)
    return width, height


def socket_frame(part, x_centres, z_centres, front_y, mat, x_min, x_max, z_min, z_max, depth=0.012):
    """Fill the front panel around a grid of RJ45 openings with solid strips."""
    width, height = 0.0117, 0.0105
    y = front_y + depth / 2
    xs = sorted(x_centres)
    zs = sorted(z_centres)
    # Horizontal strips: below, between rows, above.
    edges_z = [z_min] + [v for z in zs for v in (z - height / 2, z + height / 2)] + [z_max]
    for i in range(0, len(edges_z), 2):
        lo, hi = edges_z[i], edges_z[i + 1]
        if hi - lo > 1e-5:
            part.box((x_max - x_min, depth, hi - lo), ((x_min + x_max) / 2, y, (lo + hi) / 2), mat, bevel=0.0)
    # Vertical strips between openings, for each row.
    edges_x = [x_min] + [v for x in xs for v in (x - width / 2, x + width / 2)] + [x_max]
    for z in zs:
        for i in range(0, len(edges_x), 2):
            lo, hi = edges_x[i], edges_x[i + 1]
            if hi - lo > 1e-5:
                part.box((hi - lo, depth, height), ((lo + hi) / 2, y, z), mat, bevel=0.0)
