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
| Wyrm dirt mound and tunnel trail | wherever a wyrm burrows | 32×16 art px tile pieces, a few frames | drawn in code (`WyrmDirt`) in the ground's colour | FX-17-1 |
| Earth Golem rubble (asleep) | Silent Shaft, the Golem's Chamber | 152×112, SE / NE | the first frame of its spawn animation | BO-05-1 |
| Earth Golem Patience (stone-still) | Silent Shaft | a still pose or overlay, SE / NE | the idle animation (it is stunned), "Patience" over it | BO-05-2 |
| Earth Golem earth wall | Silent Shaft | tile pieces like Earth Wall | the raised tiles themselves | FX-17-2 |
| Bedrun edge strips (red sandstone cliff, low / mid / high / carved ridges, road ends) | the north borders of the Road to Deepcut and Deepcut | 128×128 canvas, 4 tiles along the border, front-left (L) and front-right (R), relief 2–6 levels, like CL-05 and CL-06 | the Heartland rock pieces recoloured red (`assets/edges/bedrun/*_red.png`) | CL-08-1 to CL-08-10 |
| Bedrun scree props (red stones) | the ends of Bedrun edge runs | 32×32, one tile | CL-05-10 recoloured red | CL-08-11 |
| Backstory panels, one set per element (Bedrun mines, Tidereach tide-towns, Ashkara forges, Vael steppe) | the opening of a Multiplayer character (`OpeningScreen`) | 4 still panels per element, about 520×300 (pixel art at 2×, so 260×150) | shapes in the element's colours drawn in code, "[placeholder panel]" | ST-01-1 to ST-01-16 |
| Journey montage loops (walking by day, a campfire, walking at dusk, a campfire under stars, a wagon ride) | the opening, after the backstory | 5 short loops, about 640×360 at 2×, the hero facing SE | sky, hills and a campfire drawn in code with the hero's own sprite | ST-02-1 to ST-02-5 |
