# Container loot

Opening a loot container adds its contents to Supplies in one interaction. The lid and the reward are saved together. A short, non-interactive receipt shows the item, quantity and rarity on the HUD. Gold goes straight into the wallet. Draughts are used from Supplies. Weapons stay in the pack until equipped, and the starter sword or staff remains available.

## Item catalog

Weapon rewards fit the current calling. Fighters receive swords and Mages receive staves. One weapon is equipped at a time.

| Rarity | Reward | Effect | Artwork |
| --- | --- | --- | --- |
| Common | Gold | Every cache has a purse. A gold roll adds 3 gold to it. | Quaternius coin pile |
| Common | Healing draught | Existing draught. Restores up to 1½ hearts, half of starting health. | Red Quaternius bottle |
| Uncommon | Might draught | +10% weapon damage, rounded to the nearest point, for 15 seconds of active play. | Amber Quaternius flask |
| Uncommon | Stone draught | Absorbs a quarter-heart per hit for 15 seconds. A damaging hit still costs at least a quarter-heart. | Blue-gray Quaternius flask |
| Rare | Waysteel Sword / Staff | +2 heavy damage, −1 quick damage. Worth equipping if you regularly spend Focus or Mana on heavy attacks. | Steel KayKit sword / staff |
| Epic | Emberbound Sword / Staff | +1 quick damage, +2 fire damage on heavy attacks. Heavy strikes and charged bolts have ember-coloured cues. | Ember KayKit sword / staff |
| Ultra-rare | Stormbound Sword / Staff | +10% weapon damage plus 2 lightning damage on heavy attacks. Heavy strikes and charged bolts have storm-coloured cues. | Storm KayKit sword / staff |

Might and Stone share one active slot. You can drink a healing draught while either is active. Loot stops adding healing draughts at five in the pack and each stat draught at two. An excess draught pays 3 gold. Repeated Waysteel, Emberbound and Stormbound finds pay 7, 10 and 15 gold respectively. The receipt shows the conversion. Shop and quest healing rewards retain their existing quantities.

Stormbound adds about 10–17% per hit to starting weapon damage, depending on the attack. It uses the existing hit ranges, resource costs and recovery times. Early healing remains useful as your maximum health grows, while its fixed size limits how much a single draught can erase. Baseline kit, training, shops and quest supplies provide the regular progression path.

## Drop tables

Each unopened container rolls a small purse and one reward. The rarity percentages below apply to that reward roll. Common rolls give a healing draught 65% of the time and extra gold otherwise. Uncommon is evenly split between Might and Stone. The three upper tiers each have one weapon per calling.

| Profile | Starting locations | Gold purse | Common | Uncommon | Rare | Epic | Ultra-rare |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Settlement | Dunridge travellers’ supply box | 2–4 | 80% | 18% | 2% | 0% | 0% |
| Wilderness | Flint Kiln cache | 3–5 | 69% | 25% | 5% | 0.8% | 0.2% |
| Dungeon | Stone-circle ossuary caches and abandoned mine pay chests | 4–7 | 54% | 32% | 11% | 2.5% | 0.5% |
| Fort | Nessa’s and the Court’s supply chests | 5–8 | 42% | 36% | 17% | 4% | 1% |

The world seed and stable container ID determine the reward. The container keeps its result if the save fails and you retry. Earlier saves retain their opened flags. Story evidence, quest bundles and recovered death-cache gold follow their own rules.

At 0.5%, about 22% of players would see an ultra-rare in 50 independent dungeon openings. These are starting values. Tune with actual chest counts, healing use, shop purchases, and fights-to-defeat for both callings. Watch for repeated gold conversions crowding out new finds once a player has most of the weapons.

## Handheld presentation and art

The receipt uses the existing dark green HUD surface, an icon at 44 game UI pixels and a written rarity with a supporting colour. A standout weapon appears above the purse. The receipt stays up for 4.5 seconds of unpaused play and requires no dismissal. Supplies uses the existing controller and keyboard navigation. A Weapons page appears after the first weapon find and keeps equipment descriptions out of the main Supplies list.

The 128 × 128 transparent thumbnails are orthographic renders. Quaternius supplied the coin and distinct bottle silhouettes. Kay Lousberg supplied the sword and staff models already used by the player. The renders share lighting and framing, with muted palette variants and stronger highlights for enchanted gear. The travellers’ supply box uses wooden bands and a handle. It opens the same way as the iron-banded chests and shares their collision dimensions. [Icon sources and licences](assets/loot/PROVENANCE.md)

## Research

- *Diablo Immortal* gives Legendary and Set pickups enhanced toasts. Embervale uses the same idea of making a standout find visible after it has been collected, with a compact receipt for every container. [Blizzard update](https://news.blizzard.com/en-us/article/24246210/put-a-stop-to-the-taking)
- *Fortnite Mobile* defaults to automatic opening. Embervale keeps the deliberate open action and credits every reward immediately. [Epic support](https://www.epicgames.com/help/c-34254770/c-33726977/fortnite-a25168091)
- *Diablo IV* reduced drop volume and simplified affixes in Loot Reborn. That informed the single reward roll and fixed, short item descriptions. [Blizzard design notes](https://news.blizzard.com/en-us/article/24077223/galvanize-your-legend-in-season-4-loot-reborn)
- *Minecraft Dungeons* puts its more exotic Gilded gear behind distinct Ancient Hunts. Embervale weights the stronger finds toward optional delves and forts. [Mojang developer blog](https://www.minecraft.net/en-us/article/dungeons-dev-blog---adjusting-endgame)
