"""Check Canary packet routing. Optionally compare the official Linux message registry offline."""
import re
import subprocess
import sys
import tempfile
from hashlib import sha256
from pathlib import Path

protocol = Path("src/server/network/protocol/protocolgame.cpp").read_text()
wheel = Path("src/creatures/players/components/wheel/player_wheel.cpp").read_text()
# Internal protobuf tag, Canary wire byte, handler. Keep these namespaces separate.
incoming = {
    "RequestSkillWheel": (0x60, 0x61, "parseOpenWheel"),
    "ApplySkillWheel": (0x61, 0x62, "parseSaveWheel"),
    "GemAtelier": (0xE6, 0xE7, "parseWheelGemAction"),
    "Taskboard": (0x5E, 0x5F, "parseBountyTaskAction"),
    "OpenRewardWall": (0xD7, 0xD8, "parseOpenDailyReward"),
    "DailyRewardHistory": (0xD8, 0xD9, "parseOpenDailyRewardHistory"),
    "CollectDailyReward": (0xD9, 0xDA, "parseSelectDailyReward"),
}
outgoing = {
    "SkillWheel": (0x5E, 0x5F, "sendOpenWheelWindow"),
    "GemAtelierGemResponse": (0xC4, 0xC5, "sendGemAtelierGemRevealed"),
    "Taskboard": (0x5A, 0x5B, "sendBountyTaskData"),
    "OpenRewardWall": (0xE1, 0xE2, "sendOpenRewardWall"),
    "DailyRewardBasic": (0xE3, 0xE4, "sendDailyRewardBasic"),
    "DailyRewardHistory": (0xE4, 0xE5, "sendDailyRewardHistory"),
    "DailyRewardCollectionState": (0xDD, 0xDE, "sendDailyRewardCollectionState"),
}


def function(source, name):
    start = source.index("::" + name + "(")
    return source[source.rindex("void ", 0, start):source.index("\n}", start)+2]


daily = Path("data/modules/scripts/daily_reward/daily_reward.lua").read_text()
tasks = Path("data/modules/scripts/taskboard/settings.lua").read_text()
modules = Path("data/modules/modules.xml").read_text()
for name, (_, wire, handler) in incoming.items():
    if name == "Taskboard" or "Reward" in name:
        assert f'byte="{wire}"' in modules
        assert f"0x{wire:02X}" in (tasks if name == "Taskboard" else daily)
    else:
        assert re.search(rf"case 0x{wire:02X}:\s*{handler}\(msg\)", protocol), handler
for name, (_, wire, writer) in outgoing.items():
    if name == "Taskboard" or "Reward" in name:
        assert f"0x{wire:02X}" in (tasks if name == "Taskboard" else daily)
    else:
        body = function(wheel if name == "SkillWheel" else protocol, writer)
        assert f".addByte(0x{wire:02X});" in body, writer
print("OK: 7 incoming and 7 outgoing Canary routes")

if len(sys.argv) > 1:
    # Pinned ELF build. Match protobuf name pointers to default instances and
    # then to the corresponding tag/instance pairs. No executable is launched.
    data = Path(sys.argv[1]).read_bytes()
    assert sha256(data).hexdigest() == "6b213f66f2754b1656e82e1147922942a8f35159b168f96ac4db2e6f6e764938"
    for side, routes in [("client", incoming), ("server", outgoing)]:
        for name, (tag, _, _) in routes.items():
            label = f"tibia.protobuf.protocol.Game{side}Message{name}".encode() + b"\0"
            address = data.index(label)
            descriptor = data.index(address.to_bytes(8, "little"), 0x31E8A40, 0x342B550)
            instance = data[descriptor+8:descriptor+16]
            assert tag.to_bytes(8, "little") + instance in data[0x3200000:0x3210000], name
    print("OK: 14 official 15.40.caad4a internal message tags")
