# Canary 15.40

Ported from TinRulera/crystalservertin at 4a3dab860477e309316ca30d5fca622824d7d2a4, using the existing Canary winter adaptations at fbc8afc on upstream 3376109.
Use a fresh build and a backup of the Canary database. Keep Canary's own database version.
Task Board stores Elite balances, purchases and difficulty under task-board/general in player KV.
Wheel presets migrate compatible gems from active to vessels on load and save.
Daily rewards and the store share character cosmetic-tokens. The client must send currency
0 for coins or 1 for eligible cosmetic purchases. Calendar XP uses calendar-xp-percent.

Run from the root with Python 3, g++ and texlua.

```sh
python3 tests/winter1540/protocol.py
python3 tests/winter1540/messages.py
python3 tests/winter1540/map.py
for file in tests/winter1540/*.lua tests/lua/test_taskboard_module.lua tests/lua/test_daily_reward_windows.lua
do
    texlua "$file" || exit 1
done
```

These tests exercise isolated serializers and Lua fixtures. Before deployment, run both
datapacks, connect with a 15.40 client and verify login, Expert PvP, map transitions,
eight-vessel save and reconnect, paid reshape confirmation, Elite kills and claims,
daily shrine and panel claims, store balances, outfits and mount keys. An active
Elite task has its own difficulty. Changing the selection affects the next roll.

## Winter creatures

Each datapack contains 12 hunting creatures, 5 bosses, 14 encounter actors and 20 NPCs. Edit the corresponding files in both packs to keep them aligned. The Lua test uses the Unix find command to check each file individually.

Loot estimates use community observations from TibiaWiki contributors via TibiaGG (CC BY-SA 3.0), including [Giant Rat](https://tibia.gg/en/wiki/giant-rat), [Hoarder Rat](https://tibia.gg/en/wiki/hoarder-rat) and [Banner's Nemesis](https://tibia.gg/en/wiki/banners-nemesis). Percentages were converted to Canary chances out of 100000. Sub-percent rates, small boss samples, rat boss rewards and attack values require playtesting. Named drops missing from the installed catalog activate on reload once ItemType resolves their names. Encounter actors have no ordinary loot.

In the red-gullet zone, unsummoned Omega Cinderflayers, Moonbreakers and Ramparts credit the highest damage player or summon owner, falling back to the killer. Canary awards one charge per kill and scales Blood Cinders from 1 to 8 up to 250 charges, with more than 840 stamina minutes required. Ask Ash Sentry about cinders to check both balances. Ash Sentry exchanges Blood Cinders for the Omega Knight Arms Seal and four level 300 rings. Ring effects require the Red Gullet. Core interactions and party distribution require gameplay testing.

## Server item catalog

Deploy data/items/items.xml and data/items/appearances.dat together, then restart the server. The latter preserves the original catalog and adds server-only protobuf records for the additional item IDs and any missing terrain dependencies. It does not contain new client sprite frames. Use matching 15.40 client assets to display them. The Lua test resolves every named winter drop against the XML and checks the 12 Soul Core names.

IDs, weights and vendor prices are based on [TibiaGG's 15.40 index](https://tibia.gg/en/wiki/update-15-40-bc14e9) and TibiaWiki contributors (CC BY-SA 3.0). Canary calls [container 55894](https://tibia.gg/en/wiki/bag-item-55894) brown rat bag and assumes the same 12 slots and 8 oz as the Dusk and Pearl variants. Verify this assignment in game. The six pairs of boss reward items use the lower IDs for named loot and distinct names for the alternate IDs. They have no verified weight or opening scripts. Quest item registration does not implement quest actions.

## Winter map

Rebuild the server before deploying these data files. Run `python3 tests/winter1540/map.py` and `texlua tests/winter1540/map.lua` from the repository root. They check the original OTBM checksum, item registration, spawn names, coordinates, collisions, protection zones, duplicate spawns and Red Gullet floor selection. They do not simulate live pathfinding.

Map::loadMap now installs the adjacent 15.40/winter.otbm synchronously for the main otservbr.otbm, before creating Lua items or reading spawn lists. It restores the main XML paths and merges winter-monster.xml and winter-npc.xml into the regular spawn managers. Deploy all three files together. No custom map toggle is required. The overlay contains 88,139 positions. Overlap depends on the downloaded base map. The base file remains unchanged.

The 603 terrain records use server physics and lighting values from the [official launcher manifest](https://static.tibia.com/launcher/assets-current/assets.json) for appearances SHA-256 1536639b75d1eafa63414bf8a4893f904b8289cbe34329bfedcef9b862a7c5b0. No new sprite frames are included. The records cover 36 grounds, 361 movement blockers and 234 projectile blockers.

The 558 hunting positions are a custom approximation using the uploaded terrain, [Kusnier's Rattica and Greed Dimension hunt](https://www.youtube.com/watch?v=yacx7q4ic8k), [TibiaMaps markers](https://github.com/tibiamaps/tibia-map-data) and Tibia Watch hunting lists for [Onyx Massif](https://tibiawatch.com/en/respawns/b03-onyx-massif), [Darkfire Gorge](https://tibiawatch.com/en/respawns/b04-darkfire-gorge) and [Red Gullet](https://tibiawatch.com/en/respawns/b05-red-gullet). Base timers are 180 seconds for monsters and 60 for NPCs. Quest bosses and encounter actors do not respawn as regular hunting creatures.

The 25 positions for 20 NPCs use TibiaWiki contributor data via TibiaGG (CC BY-SA 3.0), including [Rogue Captain Banner](https://tibia.gg/en/wiki/rogue-captain-banner) and [Angler](https://tibia.gg/en/wiki/angler). Angler on Onyx Massif uses the adjacent boat marker at 34087,32941,7 because the listed tile is blocked. Rumourmonger uses main world pavement at 32368,32189,7. Verify travel and quest progression separately. Of the 43 teleport attributes, 39 have no destination in the supplied map.

## Official client comparison

Run `python3 tests/winter1540/messages.py /path/to/client` with the Linux 15.40.caad4a executable to check the pinned internal message registry offline. The test reads the file without launching it. It separately checks Canary dispatch and writer bytes. Internal protobuf tags alone do not establish the wire format. Verify login, initial map, stats, Wheel, gem actions, tasks and reward collection in a live integration test before claiming client compatibility. Monthly reward messages and CloseRewardWall are outside the 14 checked routes.
