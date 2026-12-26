"""Check the supplied Winter OTBM and server item coverage without a game database."""
import re
import struct
import xml.etree.ElementTree as ET
from hashlib import sha256
from pathlib import Path


def fields(data):
    # The Appearance envelope and its flags use varints and length-delimited fields.
    it = iter(data)

    def number(first):
        value = first & 127
        for shift in range(7, 71, 7):
            if first < 128:
                return value
            first = next(it)
            value |= (first & 127) << shift
        raise ValueError("Invalid varint")

    for first in it:
        key, wire = divmod(number(first), 8)
        if wire == 0:
            yield key, number(next(it))
        elif wire == 2:
            yield key, bytes(next(it) for _ in range(number(next(it))))
        else:
            raise ValueError(f"Unexpected protobuf wire type {wire}")


def catalog():
    objects = {}
    looks = set()
    for kind, body in fields(Path("data/items/appearances.dat").read_bytes()):
        if kind == 2:
            looks.add(dict(fields(body))[1])
        if kind != 1:
            continue
        obj = dict(fields(body))
        if 3 in obj:
            assert obj[1] not in objects, obj[1]
            objects[obj[1]] = dict(fields(obj[3]))
    assert {1985, 1986, 1987, 2026, 2027, 2029, 2030, 1988, 1989, 1990, 1992, 1993, 1994, 1995, 1997, 1998, 1999, 2000, 2001} <= looks
    return objects


data = Path("data-otservbr-global/world/15.40/winter.otbm").read_bytes()
assert sha256(data).hexdigest() == "611261302792a3b274662374d7e539717ae079741f03621b78dc6a845a2016b7"
objects = catalog()
tiles, items = set(), set()
stacks, protected = {}, set()
for match in re.finditer(rb"\xfe((?:[^\xfd-\xff]|\xfd.)*)", data[4:], re.S):
    node = re.sub(rb"\xfd(.)", rb"\1", match[1], flags=re.S)
    if node[0] == 4:
        x, y, z = struct.unpack_from("<HHB", node, 1)
    elif node[0] == 5:
        pos = x + node[1], y + node[2], z
        assert pos not in tiles and z < 16, pos
        tiles.add(pos)
        stacks[pos] = []
        attrs = node[3:]
        if attrs[:1] == b"\x03":
            if attrs[1] & 1:
                protected.add(pos)
            attrs = attrs[5:]
        if attrs:
            assert attrs[0] == 9 and len(attrs) == 3
            ground = int.from_bytes(attrs[1:], "little")
            assert 1 in objects[ground], (pos, ground)
            items.add(ground)
            stacks[pos].append(ground)
    elif node[0] == 6:
        item = struct.unpack_from("<H", node, 1)[0]
        items.add(item)
        stacks[pos].append(item)
    else:
        assert node[0] in (0, 2, 12, 15), node[0]
assert len(tiles) == 88139 and len(items) == 2618
assert not items.difference(objects), sorted(items.difference(objects))
print(f"OK: {len(tiles)} distinct tiles, {len(items)} registered item IDs, original OTBM checksum")

winter = [objects[i] for i in items if i > 54751]
assert len(winter) == 603
assert [sum(bool(flags.get(key)) for flags in winter) for key in (1, 13, 15)] == [36, 361, 234]

world = Path("data-otservbr-global/world")
occupied = set()


def positions(file, kind):
    root = ET.parse(file).getroot()
    assert root.tag == kind + "s"
    for group in root:
        x, y, z = (int(group.get("center" + axis)) for axis in "xyz")
        for entry in group.findall(kind):
            yield entry, (x + int(entry.get("x", 0)), y + int(entry.get("y", 0)), z)


for kind in ("npc", "monster"):
    occupied.update(pos for _, pos in positions(world / f"otservbr-{kind}.xml", kind))

# Rumourmonger stands on the main world's cobbled pavement outside the overlay.
pavement = (32368, 32189, 7)
assert pavement not in tiles
stacks[pavement] = [870]
for kind, count, pattern in [
    ("npc", 25, r'internalNpcName = "([^"]+)"'),
    ("monster", 558, r'Game.createMonsterType\("([^"]+)"'),
]:
    directory = Path("data-otservbr-global") / kind / "winter_update_2026"
    names = {re.search(pattern, file.read_text()).group(1) for file in directory.glob("*.lua")}
    entries = list(positions(world / f"15.40/winter-{kind}.xml", kind))
    assert len(entries) == count and {e.get("name") for e, _ in entries} == names
    for entry, pos in entries:
        assert pos not in occupied, pos
        occupied.add(pos)
        assert int(entry.get("spawntime")) == (180 if kind == "monster" else 60)
        assert pos in tiles or (pos == pavement and entry.get("name") == "Rumourmonger")
        stack = stacks[pos]
        assert stack and 1 in objects[stack[0]], pos
        assert all(not objects[i].get(13) and not objects[i].get(16) for i in stack), pos
        if kind == "monster":
            assert pos not in protected and len(stack) == 1, pos
    print(f"OK: {count} {kind} positions, {len(names)} definitions")
