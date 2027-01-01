"""Write the Godot materials in game/materials/ from the colours in tools/blender/kit.py.

Run from the project root:  python tools/godot/make_materials.py

A model material with the same name as a file here is replaced by that file when the
model is imported (see tools/godot/model_post_import.gd). Colours live in one place,
kit.MATERIALS, so Blender and Godot cannot drift apart.
"""
import ast
import os
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
KIT = os.path.join(ROOT, "tools", "blender", "kit.py")
OUT = os.path.join(ROOT, "game", "materials")

source = open(KIT, encoding="utf-8").read()
table = ast.literal_eval(re.search(r"MATERIALS = (\{.*?\n\})", source, re.S).group(1))


# Materials that single model scripts add for themselves. Same colours as in those scripts.
table.update({
    "FriendFleece": ("#673F36", 0.0, 0.95, 0.0, 1.0),
    "FriendJeansWorn": ("#5C6A7C", 0.0, 0.9, 0.0, 1.0),
    "FriendBootScuff": ("#5A4C3E", 0.0, 0.85, 0.0, 1.0),
    "LaminateGrey": ("#B4B1A2", 0.0, 0.35, 0.0, 1.0),
    "DoorSteel": ("#A9ADAA", 0.6, 0.5, 0.0, 1.0),
    "DoorBoards": ("#B0A896", 0.0, 0.8, 0.0, 1.0),
    "DoorBoardNew": ("#BFA67C", 0.0, 0.75, 0.0, 1.0),
    "DoorBoardsDark": ("#9A9180", 0.0, 0.85, 0.0, 1.0),
    "DoorFrame": ("#8C938C", 0.15, 0.55, 0.0, 1.0),
    "DoorZinc": ("#8B8F8E", 0.7, 0.5, 0.0, 1.0),
    "PineVarnished": ("#B88A4C", 0.0, 0.4, 0.0, 1.0),
    "SparkWood": ("#A8763E", 0.0, 0.45, 0.0, 1.0),
    "Hardboard": ("#6B4A2E", 0.0, 0.75, 0.0, 1.0),
    "CaseGreyBeige": ("#8F8A7C", 0.0, 0.62, 0.0, 1.0),
    "PineDark": ("#B28E5A", 0.0, 0.75, 0.0, 1.0),
    # Jocke's generator and the torch (tools/blender/make_generator.py)
    "GenGreen": ("#475443", 0.0, 0.45, 0.0, 1.0),
    "GenFrame": ("#232524", 0.2, 0.5, 0.0, 1.0),
    "GenCast": ("#7D7F7B", 0.6, 0.55, 0.0, 1.0),
    "GenRust": ("#573524", 0.1, 0.9, 0.0, 1.0),
    "TorchRed": ("#8E2B22", 0.0, 0.42, 0.0, 1.0),
    # The plug of the old printer lead (tools/blender/make_lead_plugs.py)
    "PrinterLeadBeige": ("#A59E8B", 0.0, 0.6, 0.0, 1.0),
    # Jocke (tools/blender/make_friend.py)
    "FriendSkin": ("#C9967A", 0.0, 0.62, 0.0, 1.0),
    "FriendBeard": ("#5A4230", 0.0, 0.92, 0.0, 1.0),
    "FriendHat": ("#23272E", 0.0, 0.95, 0.0, 1.0),
    "FriendHatFold": ("#2D323A", 0.0, 0.95, 0.0, 1.0),
    "FriendJacket": ("#2F4638", 0.0, 0.9, 0.0, 1.0),
    "FriendJacketTrim": ("#1F2E26", 0.0, 0.85, 0.0, 1.0),
    "FriendJeans": ("#3C4A60", 0.0, 0.86, 0.0, 1.0),
    "FriendBoot": ("#3A2C20", 0.0, 0.7, 0.0, 1.0),
})


def colour(hex_colour):
    h = hex_colour.lstrip("#")
    return "Color(%.4f, %.4f, %.4f, 1)" % tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


# name: extra shader parameters for surface.gdshader
SURFACE = {
    "FriendFleece": {"dust": 0.0, "speckle": 0.3, "rough_var": 0.1, "grain_depth": 0.00022, "grain_scale": 800.0},
    "FriendJeansWorn": {"dust": 0.0, "speckle": 0.3, "rough_var": 0.12, "grain_depth": 0.00012, "grain_scale": 1400.0},
    "FriendBootScuff": {"dust": 0.15, "rough_var": 0.3},
    "RackSteel": {"rough_var": 0.10, "dust": 0.45},
    "CaseBeigeSteel": {"rough_var": 0.10, "dust": 0.40},
    "CasePlastic": {"grain_depth": 0.00006, "dust": 0.40},
    "CasePlasticDark": {"grain_depth": 0.00006, "dust": 0.30},
    "KeyLight": {"grain_depth": 0.00005, "dust": 0.15, "rough_var": 0.25},
    "DriveFace": {"grain_depth": 0.00005, "dust": 0.2},
    "BlackPlastic": {"grain_depth": 0.00006, "dust": 0.5},
    "ScreenBezel": {"grain_depth": 0.00004, "dust": 0.5},
    "SilverPlastic": {"dust": 0.3},
    "Chipboard": {"speckle": 0.55, "dust": 0.5, "rough_var": 0.05},
    "Cardboard": {"speckle": 0.22, "dust": 0.45, "rough_var": 0.08},
    "WhitePaintWood": {"rough_var": 0.2, "dust": 0.5},
    "StripWhite": {"dust": 0.4},
    "RadiatorWhite": {"dust": 0.5, "rough_var": 0.15},
    "FixtureWhite": {"dust": 0.2},
    "LampEnamel": {"dust": 0.45, "rough_var": 0.2},
    "TyreRubber": {"dust": 0.5, "rough_var": 0.1, "grain_depth": 0.0001, "grain_scale": 300.0},
    "RubberBlack": {"dust": 0.3},
    "KopparboOrange": {"speckle": 0.12, "dust": 0.4, "rough_var": 0.08},
    "FaluRed": {"dust": 0.4, "rough_var": 0.15},
    "PadBlue": {"speckle": 0.25, "dust": 0.25},
    "BareZinc": {"dust": 0.2, "rough_var": 0.3},
    "MaskingTape": {"speckle": 0.12, "dust": 0.0},
    "PaintTin": {"dust": 0.5, "rough_var": 0.3},
    "LaminateGrey": {"speckle": 0.10, "dust": 0.35, "rough_var": 0.25},
    "DoorSteel": {"dust": 0.2, "rough_var": 0.3},
    "DoorFrame": {"dust": 0.45, "rough_var": 0.15},
    "DoorZinc": {"dust": 0.3, "rough_var": 0.2},
    "Hardboard": {"speckle": 0.3, "dust": 0.2, "rough_var": 0.1},
    "CaseGreyBeige": {"grain_depth": 0.00006, "dust": 0.40},
    # Cloth and skin: woven speckle and uneven sheen, and no dust on a living person.
    "FriendSkin": {"dust": 0.0, "rough_var": 0.2},
    "FriendBeard": {"dust": 0.0, "speckle": 0.35, "grain_depth": 0.0002, "grain_scale": 900.0},
    "FriendHat": {"dust": 0.0, "speckle": 0.3, "grain_depth": 0.00025, "grain_scale": 700.0},
    "FriendHatFold": {"dust": 0.0, "speckle": 0.3, "grain_depth": 0.00025, "grain_scale": 700.0},
    "FriendJacket": {"dust": 0.0, "speckle": 0.22, "rough_var": 0.1, "grain_depth": 0.00018, "grain_scale": 1100.0},
    "FriendJacketTrim": {"dust": 0.0, "speckle": 0.15, "grain_depth": 0.00015, "grain_scale": 1100.0},
    "FriendJeans": {"dust": 0.0, "speckle": 0.3, "rough_var": 0.12, "grain_depth": 0.00012, "grain_scale": 1400.0},
    "FriendBoot": {"dust": 0.15, "rough_var": 0.3},
    # Stage (a). The new gear has not stood in the garage long enough to gather dust.
    "TallnetPlastic": {"grain_depth": 0.00005, "dust": 0.12, "rough_var": 0.12},
    "RackSteelNew": {"rough_var": 0.08, "dust": 0.10},
    "FibreGrey": {"grain_depth": 0.00005, "dust": 0.10},
    "FibreGreyDark": {"grain_depth": 0.00005, "dust": 0.15},
    "ConduitWhite": {"dust": 0.15, "rough_var": 0.15},
    # Stage (b). The server stood in a cleaning cupboard for years. Micke's things live in a van.
    "ServerShell": {"rough_var": 0.12, "dust": 0.45},
    "ServerBezel": {"grain_depth": 0.00006, "dust": 0.35},
    "ServerCage": {"grain_depth": 0.00005, "dust": 0.35},
    "ServerBlank": {"grain_depth": 0.00005, "dust": 0.35},
    "BlanketGrey": {"speckle": 0.45, "dust": 0.15, "rough_var": 0.05, "grain_depth": 0.00018, "grain_scale": 700.0},
    "BlanketSeam": {"speckle": 0.4, "dust": 0.1, "grain_depth": 0.0002, "grain_scale": 700.0},
    "StrapWeb": {"speckle": 0.3, "dust": 0.1, "grain_depth": 0.00015, "grain_scale": 900.0},
    "LaptopLid": {"rough_var": 0.22, "dust": 0.25},
    "LaptopDeck": {"rough_var": 0.25, "dust": 0.2},
    "CrateRed": {"grain_depth": 0.00006, "dust": 0.55, "rough_var": 0.2},
    "CrateBlue": {"grain_depth": 0.00006, "dust": 0.55, "rough_var": 0.2},
    "Newsprint": {"speckle": 0.10, "dust": 0.0},
    # The generator has stood in a shed and been wiped down twice a year.
    "GenGreen": {"rough_var": 0.28, "dust": 0.35},
    "GenFrame": {"rough_var": 0.25, "dust": 0.45},
    "GenCast": {"grain_depth": 0.0001, "grain_scale": 500.0, "dust": 0.35, "rough_var": 0.15},
    "GenRust": {"speckle": 0.45, "rough_var": 0.1, "grain_depth": 0.0002, "grain_scale": 600.0, "dust": 0.1},
    "TorchRed": {"rough_var": 0.2, "dust": 0.25},
    "PrinterLeadBeige": {"grain_depth": 0.00005, "dust": 0.35},
    # A bare steel flask only mirrors a dark room. This one is hammer-paint green.
    "ThermosSteel": {"albedo": "#3F5F4D", "metallic": 0.35, "roughness": 0.36, "dust": 0.3, "rough_var": 0.25},
    # The clinic. Patients' side: wiped, so next to no dust. The cupboard and under the desk: a lot of it.
    "TrimWhite": {"dust": 0.10, "rough_var": 0.18},
    "WindowPaint": {"dust": 0.15, "rough_var": 0.18},
    "DoorPaint": {"dust": 0.05, "rough_var": 0.2},
    "RadiatorEnamel": {"dust": 0.25, "rough_var": 0.15},
    "Limestone": {"speckle": 0.35, "dust": 0.12, "rough_var": 0.2},
    "DeskLaminate": {"speckle": 0.07, "dust": 0.03, "rough_var": 0.22},
    "DeskLaminateNew": {"speckle": 0.07, "dust": 0.03, "rough_var": 0.15},
    "DeskTop": {"speckle": 0.08, "dust": 0.05, "rough_var": 0.28},
    "CabinetWhite": {"dust": 0.04, "rough_var": 0.15},
    "TopGrey": {"speckle": 0.30, "dust": 0.03, "rough_var": 0.25},
    "CabinetSteel": {"dust": 0.15, "rough_var": 0.12},
    "UnitWhite": {"dust": 0.05, "rough_var": 0.12, "grain_depth": 0.00003},
    "ChairHide": {"dust": 0.0, "rough_var": 0.3, "grain_depth": 0.00006, "grain_scale": 420.0},
    "SinkSteel": {"dust": 0.02, "rough_var": 0.25},
    "HandleAlu": {"dust": 0.05, "rough_var": 0.25},
    "KickSteel": {"dust": 0.02, "rough_var": 0.08},
    "PhoneGrey": {"grain_depth": 0.00005, "dust": 0.12},
    "PhoneDark": {"grain_depth": 0.00005, "dust": 0.2},
    "ApronGreen": {"dust": 0.08, "rough_var": 0.3},
    "WoolBrown": {"speckle": 0.55, "dust": 0.05, "rough_var": 0.05, "grain_depth": 0.00025, "grain_scale": 620.0},
    "WoolBrownWorn": {"speckle": 0.45, "dust": 0.12, "rough_var": 0.08, "grain_depth": 0.0002, "grain_scale": 620.0},
    "WoolBrownDark": {"speckle": 0.4, "dust": 0.05, "grain_depth": 0.0002, "grain_scale": 620.0},
    "ClothBlueGrey": {"speckle": 0.40, "dust": 0.05, "grain_depth": 0.00018, "grain_scale": 900.0},
    "ChairBlue": {"speckle": 0.40, "dust": 0.08, "grain_depth": 0.00018, "grain_scale": 900.0},
    "CrochetRust": {"speckle": 0.5, "dust": 0.0, "grain_depth": 0.0009, "grain_scale": 210.0},
    "CrochetCream": {"speckle": 0.4, "dust": 0.0, "grain_depth": 0.0009, "grain_scale": 210.0},
    "MittenRed": {"speckle": 0.5, "dust": 0.05, "grain_depth": 0.0007, "grain_scale": 260.0},
    "MatRib": {"speckle": 0.6, "dust": 0.25, "grain_depth": 0.0006, "grain_scale": 420.0},
    "PotTerra": {"speckle": 0.25, "dust": 0.2, "rough_var": 0.15},
    "MopGrey": {"speckle": 0.5, "dust": 0.2, "grain_depth": 0.0004, "grain_scale": 500.0},
    "BucketRed": {"grain_depth": 0.00006, "dust": 0.45, "rough_var": 0.25},
    "VacGreen": {"grain_depth": 0.00005, "dust": 0.45, "rough_var": 0.25},
    "ShelfOld": {"speckle": 0.12, "dust": 0.85, "rough_var": 0.2},
    "CardboardDamp": {"speckle": 0.25, "dust": 0.75, "rough_var": 0.08},
    "FixtureYellowed": {"dust": 0.3, "rough_var": 0.15},
    "TrunkWhite": {"dust": 0.45},
    "Plaster": {"speckle": 0.12, "dust": 0.05, "grain_depth": 0.0002, "grain_scale": 500.0},
    "StoneGrey": {"speckle": 0.4, "dust": 0.0, "grain_depth": 0.0012, "grain_scale": 120.0},
    "RootBrown": {"speckle": 0.4, "dust": 0.0, "grain_depth": 0.0012, "grain_scale": 160.0},
    # The premises. Vinyl goes matt where people sit, and what is under it comes through.
    "VinylRust": {"dust": 0.10, "rough_var": 0.35, "speckle": 0.05, "grain_depth": 0.00007, "grain_scale": 420.0},
    "VinylRustWorn": {"dust": 0.10, "rough_var": 0.3, "grain_depth": 0.00005, "grain_scale": 420.0},
    "VinylBlack": {"dust": 0.22, "rough_var": 0.38, "grain_depth": 0.00007, "grain_scale": 420.0},
    "VinylBlackWorn": {"dust": 0.15, "rough_var": 0.35, "speckle": 0.12, "grain_depth": 0.00005, "grain_scale": 420.0},
    "SalonTrim": {"dust": 0.35, "rough_var": 0.2},
    "MirrorBack": {"speckle": 0.35, "dust": 0.25, "rough_var": 0.1},
    "MirrorGilt": {"dust": 0.45, "rough_var": 0.3},
    "TowelRose": {"speckle": 0.35, "dust": 0.1, "grain_depth": 0.0006, "grain_scale": 520.0},
    "TowelSand": {"speckle": 0.35, "dust": 0.1, "grain_depth": 0.0006, "grain_scale": 520.0},
    "TowelTeal": {"speckle": 0.35, "dust": 0.1, "grain_depth": 0.0006, "grain_scale": 520.0},
    "BasinRose": {"dust": 0.15, "rough_var": 0.25},
    "TileCream": {"dust": 0.12, "rough_var": 0.2},
    "TileNew": {"dust": 0.08, "rough_var": 0.15},
    "HoodCream": {"grain_depth": 0.00004, "dust": 0.45, "rough_var": 0.2},
    "CounterSalmon": {"speckle": 0.08, "dust": 0.15, "rough_var": 0.28},
    "CounterTop": {"speckle": 0.10, "dust": 0.18, "rough_var": 0.3},
    "CounterGhost": {"speckle": 0.10, "dust": 0.10, "rough_var": 0.15},
    "EdgeTeal": {"dust": 0.10, "rough_var": 0.3},
    "HookBrass": {"dust": 0.2, "rough_var": 0.35},
    "CapeCloth": {"dust": 0.05, "rough_var": 0.2, "grain_depth": 0.00008, "grain_scale": 1100.0},
    "FeltBoard": {"speckle": 0.4, "dust": 0.3, "grain_depth": 0.0002, "grain_scale": 900.0},
    "ShampooGreen": {"dust": 0.35, "rough_var": 0.2},
    "ShampooAmber": {"dust": 0.35, "rough_var": 0.2},
    "BristleTan": {"speckle": 0.4, "dust": 0.2},
    "DoorBlue": {"speckle": 0.06, "dust": 0.25, "rough_var": 0.35},
    "DoorBlueUnder": {"speckle": 0.2, "dust": 0.15, "rough_var": 0.1},
}
# name: parameters for wood.gdshader
WOOD = {
    # The hairdresser's front was varnished every fifth year, until it was not.
    "ShopTeak": {"grain": "#3E2415", "varnish": 0.35},
    "ShopTeakBare": {"grain": "#6E5539", "varnish": 0.1},
    # The clinic's beech has been waxed since 1984. The door is oak veneer.
    "BeechWorn": {"grain": "#8A6A45", "varnish": 0.7},
    "BeechPale": {"grain": "#B2946A"},
    "DoorOak": {"grain": "#553920", "varnish": 0.8},
    "PineOld": {"grain": "#86663A", "knots": 0.6},
    "TankOak": {"grain": "#452F1E", "varnish": 0.6},
    "TrayBirch": {"grain": "#A07F50", "varnish": 1.0},
    "Beech": {"grain": "#8A5E33", "stave_width": 0.04, "varnish": 1.0},
    "Pine": {"grain": "#A9793F", "knots": 0.8},
    "PineVarnished": {"grain": "#8E6431", "varnish": 1.0},
    "SparkWood": {"grain": "#7F5527", "varnish": 0.6},
    # The garage door has had one side in the cold since 1978.
    "DoorBoards": {"grain": "#756C5C", "knots": 0.9},
    "DoorBoardsDark": {"grain": "#61594B", "knots": 0.7},
    "DoorBoardNew": {"grain": "#8A6C42", "knots": 0.5},
    "PineDark": {"grain": "#8A6A3C", "knots": 0.5},
}


def fmt(value):
    if isinstance(value, str):
        return colour(value)
    return repr(float(value))


def write(name, shader, params):
    lines = ['[gd_resource type="ShaderMaterial" load_steps=2 format=3]', "",
             '[ext_resource type="Shader" path="res://game/materials/shaders/%s.gdshader" id="1"]' % shader, "",
             "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")']
    for key, value in params.items():
        lines.append("shader_parameter/%s = %s" % (key, fmt(value)))
    with open(os.path.join(OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


for name, extra in SURFACE.items():
    hex_colour, metallic, roughness, _emission, _alpha = table[name]
    params = {"albedo": hex_colour, "roughness": roughness, "metallic": metallic}
    params.update(extra)
    write(name, "surface", params)
for name, extra in WOOD.items():
    hex_colour, _metallic, roughness, _emission, _alpha = table[name]
    params = {"base": hex_colour, "roughness": roughness}
    params.update(extra)
    write(name, "wood", params)
write("FloorConcrete", "floor_concrete", {})
write("WallBlock", "wall_block", {})
write("WindowGlass", "window_glass", {})
# What is outside carries its colours in the corners of the model (tools/blender/outside_kit.py).
write("Outside", "outside", {})
write("OutsideLit", "outside_lit", {})
write("DriveAsphalt", "drive_asphalt", {})
# The clinic: painted glass-fibre weave, lino with the way people walk, and one cupboard nobody painted.
write("ClinicWall", "clinic_wall", {})
write("ClinicWallTreat", "clinic_wall", {"paint": "#D3D7D2", "wear": 0.35, "gloss": 1.0})
write("CupboardWall", "clinic_wall", {"paint": "#B9B2A2", "wear": 0.5, "shabby": 1.0})
write("ClinicCeiling", "wall_block", {"blocks": 0.0, "paint": "#DAD8CF", "patch_size": 0.0})
write("ClinicFloor", "clinic_floor", {})
write("ClinicFloorTreat", "clinic_floor", {"base": "#9BA5A1", "vein": "#7F8A87", "treatment": 1.0})
write("CupboardFloor", "clinic_floor", {"base": "#77705F", "vein": "#5C5648", "shabby": 1.0})
write("PaneInner", "clinic_glass", {"tint": "#AEBBBD", "clear": 0.03, "shine": 0.10})
write("TankPane", "clinic_glass", {"tint": "#9DBDB6", "clear": 0.03, "shine": 0.08, "smears": 0.03})
write("PotGlass", "clinic_glass", {"tint": "#8E9A98", "clear": 0.10, "shine": 0.35, "smears": 0.10})
write("CeilingBoard", "wall_block", {"blocks": 0.0, "paint": "#BDBBB0"})
# The premises: wallpaper from 1991 that remembers four mirrors, lino that remembers who stood at them, and brown paper.
write("SalonWall", "salon_wall", {})
write("SalonFloor", "salon_floor", {})
write("SalonCeiling", "wall_block", {"blocks": 0.0, "paint": "#CFC8B6", "patch_size": 0.0})
write("BrownPaper", "brown_paper", {})
write("ShopPane", "clinic_glass", {"tint": "#A9B6B4", "clear": 0.035, "shine": 0.10, "smears": 0.07})
# Flat panes in front of her eyes: as ordinary glass a ceiling lamp fills them, and she has two white holes there.
write("BirgittaLens", "clinic_glass", {"tint": "#B9CBD6", "clear": 0.14, "shine": 0.25, "smears": 0.0})
write("ShelfGlass", "clinic_glass", {"tint": "#8FB3A6", "clear": 0.16, "shine": 0.30, "smears": 0.10})
# The roof in January. One sky for all of them: game/places/roof_room.gd sets the hour, and nothing of it is written here.
for name in ("RoofTown", "RoofWindows", "RoofSmoke", "RoofNear", "RoofSnow", "RoofTorch", "RoofRope", "RoofSkaters"):
    write(name, "roof_" + name[4:].lower(), {})
# The race track. Its light, its wind and how wet it is are set by game/places/track_room.gd.
for name in ("TrackGround", "TrackDitch", "TrackWood", "TrackTyre", "TrackWater"):
    write(name, "track_" + name[5:].lower(), {})
write("TrackPosts", "outside", {"haze_most": 0.0})
write("TrackHut", "track_hut", {})
write("TrackHutDoor", "track_hut", {})
write("TrackPane", "clinic_glass", {"tint": "#A9B4B0", "clear": 0.06, "shine": 0.14, "smears": 0.16})
# Sippbacken: yellow weave from 1996 with a strip of anemones under the ceiling, green lino that is polished every day, and the old concrete.
write("SippWall", "sippbacken_wall", {"paint": "#E4DCC2", "lower": "#CFC193", "mark": "#57503F", "wash": 1.0, "border": 2.225})
write("SippWallHall", "sippbacken_wall", {"paint": "#E4DCC2", "lower": "#CFC193", "mark": "#57503F", "wash": 1.0, "border": 2.325, "wear": 0.8})
write("SippWallPlain", "sippbacken_wall", {"paint": "#DDD3B6", "mark": "#5F584A", "wear": 0.45})
write("SippWallDay", "sippbacken_wall", {"paint": "#DAD3BA", "mark": "#5F584A", "wear": 0.6, "border": 2.325})
write("SippWallKitchen", "sippbacken_wall", {"paint": "#DCD7C4", "mark": "#6A5F48", "wear": 0.5})
write("SippWallRoom", "sippbacken_wall", {"paint": "#CFCDB8", "mark": "#5F584A", "wear": 0.4})
write("SippConcrete", "sippbacken_wall", {"paint": "#D6D0BD", "mark": "#57503F", "wear": 0.5, "concrete": 1.0})
write("SippWallLift", "sippbacken_wall", {"paint": "#B7B2A2", "mark": "#4B473D", "wear": 0.7, "shabby": 1.0})
write("SippConcreteBare", "sippbacken_wall", {"paint": "#A29E92", "mark": "#4B473D", "wear": 0.5, "concrete": 1.0, "shabby": 1.0})
write("SippFloor", "sippbacken_floor", {"base": "#71796A", "vein": "#4F584C"})
write("SippFloorKitchen", "sippbacken_floor", {"base": "#8E8570", "vein": "#6A614E", "kitchen": 1.0})
write("SippFloorLift", "sippbacken_floor", {"base": "#6B6A62", "vein": "#4F4D46", "shabby": 1.0})
write("SippCeiling", "wall_block", {"blocks": 0.0, "paint": "#DAD5C6", "patch_size": 0.0})
# Barometerboden: stained boards under a paper from the forties, a floor worn along one man's way, and one material for all that stands there.
write("BaroWall", "barometerboden_wall", {})
write("BaroCeiling", "barometerboden_wall", {"boards": 1.0, "paper": "#CDC1A0"})
write("BaroFloor", "barometerboden_floor", {})
write("BaroClean", "barometerboden_floor", {"clean": 1.0})
write("BaroThings", "barometerboden_things", {})
write("BaroDial", "barometerboden_dial", {})
write("BaroPane", "clinic_glass", {"tint": "#A9B3AE", "clear": 0.030, "shine": 0.10, "smears": 0.04})
write("BaroDialPane", "clinic_glass", {"tint": "#C6CCC4", "clear": 0.022, "shine": 0.16, "smears": 0.0})
# The race day: one material for all that was driven or carried there, the cloth of the tent, the sheet in the horse box and its picture.
write("RaceThings", "race_things", {})
write("RaceCanvas", "race_canvas", {})
write("RaceSheet", "race_sheet", {})
write("RacePane", "clinic_glass", {"tint": "#8FA0A2", "clear": 0.10, "shine": 0.34, "smears": 0.14})
print("MATERIALS_OK", len(SURFACE) + len(WOOD) + 56)
