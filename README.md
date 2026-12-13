# GO Reader

Review a Pokémon GO collection on your Mac. GO Reader reads appraisal screenshots or the iPhone Mirroring window and builds a local report grouped by National Pokédex number. Select **Family** to compare evolutions across regions.

**Recommendations only.** You navigate the game. GO Reader has no transfer, trade, favorite or other game controls. It does not ask for game credentials.

## Try the demo

With Python 3 installed, run this command from the project directory.

```sh
python3 build_review.py demo.html examples/demo.csv
```

Open `demo.html` in a browser. The 14 sample entries are fictional. No phone, capture permission or network connection is needed.

| Try this | What to look for |
| --- | --- |
| Search for Bulbasaur and click Family | Two perfect Venusaur explain why the ordinary Bulbasaur copies are candidates. |
| Filter by Mirror review | A Meowth is set aside for a possible mirror trade. |
| Search for Caterpie | Shiny copies are allocated across the evolution line. |
| Filter by Needs verification | A costume design needs confirmation. |

## Build the Mac app

Use an Apple silicon Mac with macOS 14 or later, Swift command line tools and Python 3. For live capture you also need a working iPhone Mirroring session. Screenshot import works independently.

```sh
./build.sh
```

Open **GO Reader.app** in a writable folder. This is a locally signed development build. Rebuilding may require macOS to ask for capture permission again.

1. Start with **Import screenshot** and a full, portrait appraisal. Check the name, CP, favorite star and each IV. Blank fields mean the reader could not establish a value.
2. For live capture, open the appraisal in iPhone Mirroring. Click **Start live scan** and select only the mirroring window if prompted. Pause before leaving the game. Automatic recording is optional.
3. Enter known moves and relevant tags. Batch tags persist between copies until changed. Confirm verified entries, then use **Save to session**. Export the CSV before quitting.
4. While paused, open **Family review**. It uses saved entries when available, otherwise the current raw log. Add disjoint batches from the same snapshot. Verify raw copies and mark duplicate captures as repeats.
5. Finish loading all regions before comparing families. Check candidate explanations in the game. Save the full review CSV to keep edits. The candidate export covers all regions regardless of display filters.

## Tune your collection rules

In **Collection preferences & Lucky Pokédex**, set a minimum IV total out of 45, the number of special trade spares, regional availability, mirror watchlist and raid or league checks. Save and reload preferences separately from inventory. Lists start empty and the app does not request your location.

- Every perfect, zero and favorite stays protected. For ordinary duplicates the starting cutoff is 41/45. Perfect final evolutions can supersede the cutoff. Battle estimates are screening hints.
- Special variants reserve a copy for each reachable stage and two eligible extras by default. Confirm forms, exact designs and trade eligibility. Use **Tradable** for checked copies. **Trade** and **Remote Trade** exclude preselected copies from review. **Traded** records a past trade.
- For region-specific forms, mark only the individual copy **Local**. The home species list applies across forms. Use **Regional** to explicitly protect an exception.
- Lucky Pokédex mode matches visible text against the species list. Only matched Dex numbers from this mode are written to reports. Confirm matches before recording them as registered or missing. Leave complete mode off for a partial list.

## Privacy and limitations

Analysis runs locally. The app writes enabled captures and generated reports under `Inventory/` beside the app. A report can contain private OCR text even if its tables look empty. Screenshots may include locations and nicknames. Files in a synced folder may be copied by the operating system or sync service. Keep personal reports, logs, screenshots and preferences out of issues and pull requests.

Scanning depends on screen layout, language and image quality. Names, CP, favorites and bars can be misread. Tags, event designs and actual moves require confirmation. Missing entries, stale battle data or an incomplete evolution line can change a recommendation. The app does not perform unattended navigation.

## Development

See [contributing](CONTRIBUTING.md), [reference data](DATA.md) and [the roadmap](ROADMAP.md). This is an unofficial fan project with no affiliation to the game publishers. Pokémon names and trademarks belong to their respective owners.

## License

GO Reader's original code is available under the [MIT License](LICENSE). See [reference data and notices](DATA.md) for the separate upstream credits and terms.
