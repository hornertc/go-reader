# Contributing

A good first change is a small reproducible example where a recommendation is surprising. Use fictional names, CP, IVs and tags in a minimal fixture. Include expected and actual behavior, macOS version, input mode and whether the input is verified. Avoid real screenshots, user identifiers and exported reports.

## Run the checks

From the project directory with Node.js and Python 3, run the offline review checks.

```sh
mkdir -p .build
python3 build_review.py .build/check.html
node cleanup_tests.js .build/check.html
```

On an Apple silicon Mac, run `./test.sh` for synthetic image, Apple Vision, CSV and review checks. Then run `./build.sh` and try the [fictional demo](examples/demo.csv). Explain any tests you could not run.

## Where changes belong

- `Capture.swift`, `Reader.swift`, `Grid.swift` and `Appraisals.swift` handle the window, text and IV bars.
- `App.swift` and `FamilyReview.swift` provide session controls and the report bridge.
- `criteria.py` and `build_review.py` assemble the reference tables and offline page.
- `cleanup.js` makes decisions over the complete input. Display filters in `cleanup_ui.js` must never change those decisions.
- `Tests.swift` and `cleanup_tests.js` contain synthetic regression cases.

Keep new features local and read-only. Treat incomplete readings conservatively. Add tests for protected copies, unknown inputs and the new behavior. Inspect the staged diff before sharing. Never attach real inventory, captured screens, preferences, compiled apps, signing keys or personal paths.
