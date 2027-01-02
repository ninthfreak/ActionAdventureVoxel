#!/usr/bin/env python3
"""Lets Claude Desktop see and change the map of the running game.

    python3 tools/map_mcp.py --setup     adds this to Claude Desktop, once

Claude Desktop then starts it by itself and talks to it over stdin and stdout (MCP, the
Model Context Protocol). It passes each call on to the game (scripts/map_link.gd), which
does the work. Plain Python 3.8 or newer, nothing to install.
"""
import json
import os
import shutil
import socket
import sys

PORT = int(os.environ.get("VOXEL_MAP_PORT", "47810"))   # PORT in scripts/map_link.gd
NEW = "2026-07-28"                                    # no handshake, each request says its version
OLD = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]   # those that begin with "initialize"

INSTRUCTIONS = """\
You are helping a person edit the map of their voxel game, live, while it runs.

Coordinates: a block is 1 meter, named [x, y, z] in whole numbers. x grows to the east, z to
the south, y up. The town's ground is y -1, so what stands on it starts at y 0. The player is
1.7 m tall; a storey is 4 blocks; doors are 1 wide and 2 tall. Under the ground is solid stone
down to y -128, for mines and caves. Look at them with picture from above and hide_above, or
read_blocks: from anywhere else the ground is in the way.

Marks are how you and the person point at places. They put down a numbered marker block with
the Marker tool (Build mode, Tab); "at mark 2" means what list_marks says. To check a place, use put_mark (and show_place) and ask.
To let them see something up close, move_player stands their character there.
If they name a place you cannot find for sure, ask them to mark it. Their marker stands in an
empty cell, against what it points at: what goes "at" it goes in that cell. A mark on a block means that block.

Before changing something, look: picture, read_heights, read_blocks. After a change, take a
picture and check it. Put everything that belongs together in one edit_map, with a short name:
it is then one step to undo. The map is not saved until the person presses Ctrl+S in the game.

People: the map's game file also holds the archetypes (kinds of person), the policies they are
made of, and the facts (region, city, job). Character Maker, the editor, changes and saves the
same ones. Begin with list_people. Changes to them wait until save_people, which puts them
together with what the editor saved. Save only when the person asks for it.
"""


def schema(required=(), **properties):
    return {"type": "object", "properties": properties, "required": list(required)}


def say(kind, text, **more):
    return dict({"type": kind, "description": text}, **more)


def spot(text):
    return say("array", text + ", as [x, y, z]", items={"type": "integer"}, minItems=3, maxItems=3)


def column(text):
    return say("array", text + ", as [x, z]", items={"type": "integer"}, minItems=2, maxItems=2)


STEPS = """\
Change the map: a list of steps, done in order, each seeing what the ones before it did. All of
it is one step to undo; if any step is wrong, nothing changes and you are told why.

A block is given by "material" (a name from list_blocks, or "air" to take blocks away), "shape"
(default "cube") and, for shapes that have a direction, "rises": north, east, south or west, the
way a ramp or stairs-4 goes up ("rot", 0 to 23, for any other turning; read_blocks shows it).

{"do": "box", "from": [x,y,z], "to": [x,y,z], material...}  both corners included.
    "part": "all" (default), "walls" (the four sides only) or "shell" (floor and ceiling too).
    "only": "any" (default), "air" (leave what is there) or "blocks" (leave the air).
{"do": "cells", "at": [[x,y,z], ...], material...}
{"do": "wall", "from": [x,y,z], "to": [x,y,z], "height": 3, material...}  a straight line, slanted
    too. "on_ground": true follows the ground instead of from's y (fences, town walls).
{"do": "cylinder", "center": [x,y,z], "radius": 4, "height": 6, "hollow": false, material...}
    center is the middle of the lowest layer.
{"do": "replace", "from": [x,y,z], "to": [x,y,z], "old_material": ..., "old_shape": ..., "material":
    ..., "shape": ...}  leave out old_ ones to match any, and new ones to keep them.
{"do": "copy", "from": [x,y,z], "to": [x,y,z], "to_corner": [x,y,z], "turn": 0}  to_corner is where the
    copy's lowest x, y and z go. turn: quarter turns to the left, 0 to 3. "with_air": true
    copies air as well.
{"do": "ground", "from": [x,z], "to": [x,z], "y": -1, "material": "grass", "under": "dirt"}  level ground
    with its top block at y. Clears EVERYTHING above it, and fills below. Instead of to and y,
    "heights": rows of numbers, a row for each z from from's, a number for each x.
{"do": "hill", "center": [x,z], "radius": 12, "height": 5}  a round hill, or a hollow if height is below
    0. Clears what stands on it, buildings too.
{"do": "house", "corner": [x,y,z], "size_x": 9, "size_z": 7, "floors": 2, "door": "south", "walls":
    "brick", "roof": "pitched"}  a house like the town's, with floors, stairs, windows. corner is its
    lowest x and z, and y is the first block above the ground. walls: brick, brick-yellow,
    brick-gray, stone-block, concrete-block, steel-corrugated (always flat). roof: pitched or
    flat. Level the ground first. More than one floor needs 8 along the door's side and 6 deep.
{"do": "tunnel", "path": [[x,y,z], ...], "width": 3, "height": 3, "supports": 5}  digs a way underground.
    The points are where the feet are, in the middle of the way. From one to the next it goes
    straight north, south, east or west (put a point at every corner), and makes stairs where
    y changes: 1 down needs 1 along, plus some level way at both points. "supports": a wooden
    frame every so many blocks (0: none). "floor": a material for the floor. To branch off an
    older tunnel, begin the path at a point in its middle, at the same y.
{"do": "cave", "center": [x,y,z], "size": [30,12,24]}  an uneven hollow. center is the middle of its floor.
{"do": "object", "object": "telephone", "at": [x,y,z], "faces": "south"}  stands something that is not a
    block, on the block under it; list_blocks names them and their sizes. at is the middle of
    its floor. All its cells have to be air. What list_blocks says goes "on" the floor, a wall or the
    ceiling (torches and lamps, which light what is near them) takes that too:
    {"do": "object", "object": "torch", "at": [x,y,z], "on": "wall", "faces": "east"}. On a wall it
    faces away from it, and at is the air cell in front of the wall: head height is 1 above the
    floor's air. "palette": one of its colors, as list_blocks says them. A "table" is one block of table: put several side by side, of one palette, and they are one long table. A torch lights some 5 meters, a kerosene lamp 3. Whatever is put in an object's cells later, air too, takes it away: to remove
    one, "cells" with "material": "air" on one of them. An engine can be built from a code too, which list_blocks
    explains; "runs": true has an engine that stands by itself turn over, and with it what its shaft is joined to: a belt
    wheel or a driveshaft in the next block, straight on from the shaft's end, and by belts other wheels. A wheel or
    driveshaft that faces north or south goes east and west, and the other way round. In a wall, use the
    driveshaft-wall, which fills its block. A gearbox joins
    driveshafts on all four of its sides: a corner, a tee or a crossing.
{"do": "belt", "between": [[x,y,z], [x,y,z]]}  a rubber belt between two belt wheels (list_blocks says which
    objects have one). The smaller one turns faster. Their axles point the same way and they are in line, so a wheel
    that faces south or north joins one farther north, south, up or down, at any slant; at most 8
    blocks from middle to middle, nothing between, and one belt to a wheel. {"do": "belt", "remove":
    [x,y,z]} takes off the belt of the wheel there.
{"do": "sign", "at": [x,y,z], "size": "small", "icons": ["arrow", "", "cross"]}  sets what a sweep board shows, all of
    the sign that the "sweep-board" object there is part of. small: two rows, two to a block, listed along
    the whole top row from the left as one reads it, then the bottom row; large: one to a block. "" is
    blank. list_blocks names the icons. The carriage sweeps the change in. With "loop" in place of icons
    it changes by itself: [{"seconds": 60, "icons": [...]}, ...], one after another and over again, each
    10 to 3600 seconds, 64 at most. That is only for the look of it: nothing in the game is behind it.
{"do": "trees", "at": [[x,z], ...], "kind": "oak"}  oak or birch, on the ground there.
"""

POLICY = """\
Make a policy, or change one. Only the parts given change, and in people only the aspects given (null
takes one out). It is checked first: if anything is wrong, nothing changes and you are told why. A
policy is shared: a change is in every archetype that has it. Read one with get_policy first.

name: whom it is for and what it does.
target: whom it is for, {} for everybody. {"facts": {"job": ["miner", "guard"]}, "when": {"body_type":
    {"from": 51}}}: all of it must hold, and a list is any of them. "when" sees only what is settled
    before what the policy sets (list_people, about values, is in that order).
people: {aspect: [[choice, how common], ...]}, or {"from", "to"} for a number.
    How common: 1 rare, 2 less, 4 usual, 8 more, 16 most.
kit: the whole list of slots: {"slot": "hat", "at": "worn", "choices": [[pieces, how common], ...]}. pieces:
    [{"item": id, "palettes": [names]}] or [{"outfit": name}], all put on together; [] is nothing. at:
    worn, right_hand, left_hand, left_hip, right_hip or back. Slots of one name compete.
palettes, versions: names. What is worn comes in one of them where it has it: a division's color.
mix: {"job": [["miner", 4]]}: how common a fact is among those the game gives none.
limits: [{"aspect", "not": [choices]}] never; with "times" 0.1 rare, 0.33 uncommon, 0.67 less common;
    {"aspect", "only": [choices]}; {"items": [ids]}. All that are in force count.
Of the policies in force that set one thing, the one nearest the top of the archetype's list wins.
"""

TOOLS = [
    ("map_info", "The open map: its name and extent, where the player is, and the marks. Start here.", schema()),
    ("list_blocks", "The names of all block shapes, materials and objects.", schema()),
    ("picture", "A picture of the map as it is now, marks included. The best way to check a place or your work.",
     schema(["at"], at=spot("What is in the middle"),
            **{"from": say("string", "Where it is seen from: above is a plan, the others look down at a slant",
                           enum=["above", "south", "east", "north", "west"], default="south")},
            across=say("number", "How many blocks fit across the picture, 4 to 200", default=30),
            hide_above=say("integer", "Leave out all blocks above this y, to look inside a building"))),
    ("read_heights", "How high the ground is over an area, and what is on top. Over 64 across, every few blocks.",
     schema(["from", "to"], **{"from": column("One corner"), "to": column("The opposite corner")})),
    ("read_blocks", "Every block in a box, layer by layer from the top. At most 30000 blocks.",
     schema(["from", "to"], **{"from": spot("One corner"), "to": spot("The opposite corner")})),
    ("edit_map", STEPS,
     schema(["name", "steps"], name=say("string", "What this does, in a few words; shown in the game's Undo"),
            steps=say("array", "The steps", items={"type": "object"}, minItems=1))),
    ("undo_edit", "Take back your last edit_map. Refused if the person changed the map since.", schema()),
    ("list_marks", "All marks on the map, the person's and yours.", schema()),
    ("put_mark", "Mark a block, to ask the person whether it is the right one or to show them something.",
     schema(["at"], at=spot("The block"), name=say("string", "A short label, shown in the game"))),
    ("remove_mark", "Take away marks: your own once they have served, the person's only when they ask for it. There is no undo.",
     schema(["numbers"], numbers=say("array", "The marks' numbers", items={"type": "integer"}, minItems=1),
            person_asked=say("boolean", "The person asked for their own marks among these to go"))),
    ("show_place", "Move the person's view in the game to a place. It switches the game to God mode.",
     schema(["at"], at=spot("The place"))),
    ("move_player", "Stand the person's character somewhere, when they ask for it or to let them look at something up "
     "close. In God mode the game goes to Explore. Refused where nobody can stand.",
     schema(["at"], at=spot("The air cell the feet go in, on top of a floor"),
            look_at=spot("What to face. Left out: the way it faces now"))),
    ("list_people", "The archetypes, policies and facts of the open map's game file; or what a policy can set.",
     schema(about=say("string", "people: what there is. values: each aspect of a person and what it can be. items: clothes, "
                      "held items and outfits, with their palettes", enum=["people", "values", "items"], default="people"))),
    ("get_policy", "One policy in full, and the archetypes it is in.", schema(["id"], id=say("string", "Its id"))),
    ("set_policy", POLICY,
     schema(["values"], id=say("string", "The policy to change. Leave out to make one"),
            values=say("object", "The parts to set"),
            link_to=say("string", "An archetype's id: put it at the top of its list, if it is not in it"))),
    ("set_archetype", "Make or change an archetype: its name, and which policies it has.",
     schema(id=say("string", "The archetype to change. Leave out to make one"), name=say("string", "Its name"),
            policies=say("array", 'The whole list, the one that wins first: ids, or {"policy": id, "off": true}'))),
    ("set_facts", "Set the kinds of fact and their values, given whole. Keep those there are. A kind stands after the one it is in.",
     schema(["facts"], facts=say("array", '[{"id": "city", "name": "City", "in": "region", "values": [{"id": "coco", "name": '
                                 '"Coco", "in": "red_land", "common": 4}]}]', items={"type": "object"}),
            anyway=say("boolean", "Take out what maps use. Only once the person was told and said yes"))),
    ("delete_people", "Delete a policy (out of every archetype) or an archetype (its policies stay).",
     schema(["what", "id"], what=say("string", "Which", enum=["policy", "archetype"]), id=say("string", "Its id"),
            anyway=say("boolean", "Though maps use it. Only once the person was told and said yes"))),
    ("roll_people", "Roll people of an archetype and count what comes up, and which policies said so. Changes nothing.",
     schema(["id"], id=say("string", "The archetype"), count=say("integer", "How many, 1 to 500", default=100),
            number=say("integer", "The first one's number; a number is always the same person", default=1),
            facts=say("object", 'What is known of them, such as {"job": "miner"}'))),
    ("save_people", "Save the policies, archetypes and facts in the game file, with what the editor saved since. Only when the "
     "person asks. If both changed one thing, nothing is saved and you are told: ask the person, never choose yourself.",
     schema(answers=say("object", 'What the person chose, for each mark told: {mark: "mine" or "file"}'))),
    ("drop_people_changes", "Forget all changes to policies, archetypes and facts that are not saved.", schema()),
]
READS = {"map_info", "list_blocks", "picture", "read_heights", "read_blocks", "list_marks", "list_people", "get_policy", "roll_people"}
DESTROYS = {"edit_map", "delete_people", "save_people", "drop_people_changes"}


def tool_list():
    return [{"name": name, "description": text, "inputSchema": shape,
             "annotations": {"readOnlyHint": name in READS, "destructiveHint": name in DESTROYS, "openWorldHint": False}}
            for name, text, shape in TOOLS]


def ask_game(tool, args):
    """The game's answer, and whether it went well."""
    try:
        with socket.create_connection(("127.0.0.1", PORT), timeout=5) as link:
            link.settimeout(120)
            link.sendall(json.dumps({"tool": tool, "args": args}).encode() + b"\n")
            with link.makefile("rb") as answers:
                line = answers.readline()
        if not line:
            raise OSError("no answer")
        return json.loads(line)
    except (ConnectionRefusedError, socket.timeout) as why:
        if isinstance(why, ConnectionRefusedError):
            return {"ok": False, "text": "The game is not running. Ask the person to start it (from Godot, not an exported game), then try again."}
        return {"ok": False, "text": "The game did not answer in time. It may be busy, or its window hidden. "
                                     "If this was an edit, look at the map before trying again."}
    except (OSError, ValueError) as why:
        return {"ok": False, "text": "Lost the game while asking (%s). If this was an edit, look at the map before trying again." % why}


def call(params):
    name, args = params.get("name"), params.get("arguments") or {}
    if name not in [tool[0] for tool in TOOLS]:
        return None
    answer = ask_game(name, args)
    content = [{"type": "text", "text": answer.get("text", "")}]
    if answer.get("image"):
        content.append({"type": "image", "data": answer["image"], "mimeType": "image/jpeg"})
    return {"resultType": "complete", "content": content, "isError": not answer.get("ok")}


def answer_to(message):
    """The result of a request, or the (code, message, data) of an error."""
    method, params = message.get("method"), message.get("params") or {}
    about = {"capabilities": {"tools": {}}, "instructions": INSTRUCTIONS}
    me = {"name": "voxel-map", "version": "1.0.0"}
    fresh = {"resultType": "complete", "ttlMs": 0, "cacheScope": "private"}   # what NEW wants; older ones skip it
    if method == "initialize":
        wanted = params.get("protocolVersion")
        return dict(about, protocolVersion=wanted if wanted in OLD else OLD[0], serverInfo=me)
    version = (params.get("_meta") or {}).get("io.modelcontextprotocol/protocolVersion")
    if version and version != NEW and version not in OLD:
        return -32022, "Unsupported protocol version", {"supported": [NEW], "requested": version}
    if method == "server/discover":
        return dict(about, supportedVersions=[NEW], _meta={"io.modelcontextprotocol/serverInfo": me}, **fresh)
    if method == "ping":
        return {}
    if method == "tools/list":
        return dict(fresh, tools=tool_list())
    if method == "tools/call":
        return call(params) or (-32602, "Unknown tool: %s" % params.get("name"), None)
    return -32601, "Method not found", None


def serve():
    for line in sys.stdin.buffer:
        if not line.strip():
            continue
        out = {"jsonrpc": "2.0", "id": None}
        try:
            message = json.loads(line)
        except ValueError:
            out["error"] = {"code": -32700, "message": "Parse error"}
        else:
            if not isinstance(message, dict) or "id" not in message or "method" not in message:
                continue                              # a notification: nothing to say
            out["id"] = message["id"]
            result = answer_to(message)
            if isinstance(result, tuple):
                out["error"] = {"code": result[0], "message": result[1]}
                if result[2]:
                    out["error"]["data"] = result[2]
            else:
                out["result"] = result
        sys.stdout.buffer.write(json.dumps(out).encode() + b"\n")
        sys.stdout.buffer.flush()


def setup():
    """Add this to Claude Desktop's list of servers, keeping what is there."""
    if sys.platform == "darwin":
        folder = os.path.expanduser("~/Library/Application Support/Claude")
    elif os.name == "nt":
        folder = os.path.join(os.environ["APPDATA"], "Claude")
    else:
        folder = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "Claude")
    path = os.path.join(folder, "claude_desktop_config.json")
    config = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as file:
            text = file.read()
        try:
            config = json.loads(text) if text.strip() else {}
            config.setdefault("mcpServers", {})["voxel-map"] = None
        except (ValueError, AttributeError, TypeError):
            sys.exit("Nothing was changed: %s is not in order. Mend it first." % path)
        shutil.copyfile(path, path + ".before-voxel-map")
    elif not os.path.isdir(folder):
        print("Note: there is no %s yet. Is Claude Desktop installed, and was it started once?" % folder)
    os.makedirs(folder, exist_ok=True)
    config.setdefault("mcpServers", {})["voxel-map"] = {"command": sys.executable, "args": [os.path.abspath(__file__)]}
    with open(path, "w", encoding="utf-8") as file:
        json.dump(config, file, indent=2)
    print("Added voxel-map to %s\nNow quit Claude Desktop completely and start it again." % path)


if __name__ == "__main__":
    setup() if "--setup" in sys.argv[1:] else serve()
