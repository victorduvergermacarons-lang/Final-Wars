# Missing art

Placeholders in the game today, and the art that would replace them. Each row: what
it is, where it is used, its size and facings, and a suggested art code for the art
bot. Creatures face along the grid diagonals: draw SE and NE; SW and NW are mirrored.

| What | Where it is used | Size and facings | Placeholder now | Suggested code |
|------|------------------|------------------|-----------------|----------------|
| Salamander Hound death, back views (NE, NW) | Deepcut, the Road (hound deaths) | 48×48, NE (NW mirrored), 9 frames like AN-05-1 | the SE / SW death | AN-05-4 |
| Hollowed Wyrm look (grey, cracked hide) | Silent Shaft (Hollowed Wyrms, Brood-Mother, Wyrmlings) | 112×104 cells, the Gold Sandworm's animations (idle, bite, hit, death, burrow, emerge), 8 rows | the sandworm recoloured grey in the game (no cracks) | AN-11-1 |
| Hollowed Wyrmling (a smaller wyrm) | Silent Shaft (the Brood-Mother's brood, the Golem's adds) | about 64×60 cells, same animations | the full-size Hollowed Wyrm | AN-11-2 |
| Hollow Brood-Mother (a bigger, older wyrm) | Silent Shaft, the Brood Hollow | about 140×130 cells, same animations plus a summon | the Hollowed Wyrm | BO-04-1 |
| Wyrm dirt mound and tunnel trail (how a wyrm moves: only underground since 2026-12-09) | wherever a wyrm burrows | 32×16 art px tile pieces, a few frames | drawn in code (`WyrmDirt`) in the ground's colour; no underground-movement art exists yet (FX-17-1 on art-drafts is fire) | FX-17-1 |
| Earth Golem rubble (asleep) | Silent Shaft, the Golem's Chamber | 152×112, SE / NE | the first frame of its spawn animation | BO-05-1 |
| Earth Golem Patience (stone-still) | Silent Shaft | a still pose or overlay, SE / NE | the idle animation (it is stunned), "Patience" over it | BO-05-2 |
| Earth Golem earth wall | Silent Shaft | tile pieces like Earth Wall | the raised tiles themselves | FX-17-2 |
| Bedrun edge strips (red sandstone cliff, low / mid / high / carved ridges, road ends) | the north borders of the Road to Deepcut and Deepcut | 128×128 canvas, 4 tiles along the border, front-left (L) and front-right (R), relief 2–6 levels, like CL-05 and CL-06 | the Heartland rock pieces recoloured red (`assets/edges/bedrun/*_red.png`) | CL-08-1 to CL-08-10 |
| Bedrun scree props (red stones) | the ends of Bedrun edge runs | 32×32, one tile | CL-05-10 recoloured red | CL-08-11 |
| Backstory panels, one set per element (Bedrun mines, Tidereach tide-towns, Ashkara forges, Vael steppe) | the opening of a Multiplayer character (`OpeningScreen`) | 4 still panels per element, about 520×300 (pixel art at 2×, so 260×150) | shapes in the element's colours drawn in code, "[placeholder panel]" | ST-01-1 to ST-01-16 |
| Journey montage loops (walking by day, a campfire, walking at dusk, a campfire under stars, a wagon ride) | the opening, after the backstory | 5 short loops, about 640×360 at 2×, the hero facing SE | sky, hills and a campfire drawn in code with the hero's own sprite | ST-02-1 to ST-02-5 |
| **Tidereach (Act II)** | | | | |
| Moon Jaguar run cycle that reaches the ground (the drawn run is a lope in place) | every moon jaguar (Canopy Walk, the estuary, the lagoon, the Moon Tide) | 48×48, SE / NE, 9 frames | EN-05-1's "running-fast" played at 12 fps | EN-05-2 |
| Glowfen Spitter death and burrowing down | Glowfen Ponds, the Drowned Dig | 64×64, SE / NE | its rise from a hole, played backwards (death and burrow) | AN-02-9 |
| Mire Slime: a bigger body, the death split | River Lowlands, Black-water Run, Glowfen Ponds, the Drowned Dig | 64×64 cells, 8 facings, a split-apart death | the New Creatures dark-outline slime (8 facings since 2026-12-09), it fades on death | AN-02-10 |
| Giant Hornet: right-hand views drawn | Canopy Walk, Glowfen Ponds, River Lowlands | 32×32, SE / NE, idle, sting, death | AN-07-19 to AN-07-24 (2026-12-09), the left-hand views mirrored | — |
| Crown Harpy | the estuary, the lagoon, the Cleared Lands | 48×48, SE / NE, fly, talons, dive, death | a red diamond | AN-02-11 |
| Jaguar Order warrior and moonseer (people) | Canopy Walk, the lagoon, the Cleared Lands, the Moon Tide | the hero's 48×48 sheets: idle, run, a curved-blade swing, a cast, death | the hero's sprite recoloured night-blue and silver | EN-05-3, EN-05-4 |
| Sunburnt Tidecaller (a Sunstone-boosted waterbender) | the Cleared Lands | the hero's 48×48 sheets: idle, run, cast, death | the hero's sprite recoloured rust and gold | EN-05-5 |
| The Riverwyrm: animations | the Drowned Dig, the Mother's Pool | 96×96 (or larger), SE / NE: idle coil, bite, surge, dive under, rise, death | the BO-03-1 still, mirrored for the right-hand facings | BO-03-2 to BO-03-7 |
| Healer Frog and Ark Turtle: back views redrawn | Glowfen Ponds, Ark Landing | as drawn (32×32, 64×64) | the drawn NE rows (fine), SW / NW mirrored | — |
| Tidereach edge strips (jungle bank, mangrove roots, stilt-hut cliff, waterfall) | the north borders of the nine Tidereach wild maps and villages | 128×128 canvas, 4 tiles, L and R, like CL-05 / CL-06 | the Heartland canopy, ivy and mixed pieces | CL-09-1 to CL-09-10 |
| White river water (where the rivers meet at Lunhaven) | Lunhaven, the Lowlands, Weaverfall, the lagoon, the estuary | 32×32 block tiles, 4 ripple frames | the blue river tiles recoloured pale grey-blue | TR-01-9 |
| Lunhaven's people (Sela, the Council, Pell, the trader), Weaverfall's, Ark Landing's | the Tidereach towns | 48×48 people, SE / NE, idle | coloured shapes in the Tidereach (sea-green) or Guild colours | NP-03-1 to NP-03-12 |
| Guild pump objects (as people to use) | Weaverfall | the TR-08-9 pump sprite is drawn beside them | a wooden block beside the pump | — |
| **Dark outline (2026-12-09)** | | | | |
| Dark-outline versions of the other creatures | Wolf, Iron Wolf, Boar, Swamp Alligator, Salamander Hound, Sunscale Drake, Stag, Moon Jaguar, Glowfen Spitter, Riverwyrm, Giant Hornet and its nest | as their sheets today, with the dark outline the user's "New Creatures and Hero" set adds | their sheets without the outline (Old Grizzlehide, the Earth Golem, the wyrms and the slimes have it) | — |
| Creatures with no art at all | Bandit Brute, Crown Harpy, Fen Skirmisher, Goblin Shaman, Training Dummy | — | coloured shapes | — |
| **Props and people** | | | | |
| A big Vael ger (2×2 or 3×3) for Tsaga's own tent | Windsteppe, Tsaga's Camp | the WO-04-2 big ger is cut (`assets/props/vael/ger_big.png`, 3×3) but not placed: every ger keeps its one-tile footprint | the small WO-04-2 gers | — |
| Guild grain wagon: back views (NE, NW) and rolling | Road to Deepcut (quest 1-04) | 64×64, NE (NW mirrored), a few frames | the OP-01-6 still, mirrored when it drives right or up; it doesn't roll (the OP-01-6 rolling drafts aren't approved) | OP-01-6+pose |
| **Icons** | | | | |
| Leg items | Acolyte's Leggings, Emberstitch Trousers, Riverweave Breeches, Quarryman's Trousers, Breezecloth Leggings | 36×36 item icons | their name (the bought sheets have no trousers) | — |
| Sword, Bow and Hammer abilities | every weapon ability | 33×33 ability icons | their name | — |
