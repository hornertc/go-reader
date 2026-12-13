# Offline reference data

The app builds and runs without downloading data. These tables describe species and moves. They contain no player records.

| File | Origin |
| --- | --- |
| `data/pokemon_species.csv` | [PokéAPI species table](https://github.com/PokeAPI/pokeapi/blob/master/data/v2/csv/pokemon_species.csv) for identifiers, generations and family links |
| `data/battle.json` | Species, levels and league data from [PvPoke](https://github.com/pvpoke/pvpoke/tree/master/src/data) and GO Reader’s own raid rankings |
| `data/PvPoke-LICENSE.txt` | [PvPoke license](https://github.com/pvpoke/pvpoke/blob/master/LICENSE), also embedded in the report |

The [PokéAPI license](data/PokeAPI-LICENSE.txt) and PvPoke notice are included in the offline report. The raid calculation uses [PoGo API](https://pogoapi.net/) as an input. The distributed raid results contain type and rank only. No raw move tables are bundled.

To refresh the battle snapshot, place these reference inputs in `.build/` and run `python3 battle_data.py`. Review the resulting changes before rebuilding. Source rankings and released evolutions can change.

- Download PvPoke's `gamemaster.json` as `gm.json`. Use the three files under `rankings/all/overall/rankings-{1500,2500,10000}.json` as `1500.json`, `2500.json` and `10000.json`.
- Save the [PvPoke multiplier source](https://github.com/pvpoke/pvpoke/blob/master/src/js/pokemon/Pokemon.js) as `pvpoke-levels.js`. The compiler reads its numeric level array.
- From [PoGo API v1](https://pogoapi.net/api/v1/), preserve the filenames `fast_moves.json`, `charged_moves.json` and `current_pokemon_moves.json`.

League calculations estimate stat product across IV spreads through level 50. Raid screening compares sustained same-type move cycles and assumes access to candidate moves. Neither calculation simulates a particular battle. Regional availability and release information can be incomplete. Verify time-sensitive information independently.
