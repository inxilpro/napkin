Napkin is a Blood package (`package.blood`, source in `src/`) that builds a macOS notepad calculator with `pkg/ui`.
Run `blood guide` for syntax, `blood guide std` for stdlib signatures, and `blood guide list` for all topics.
Run `blood pkg fetch` on a fresh checkout, `blood check` after edits, and `blood test src/` for the tests
(`--engine vm` on Linux, where native tests lack clang). `scripts/build-app.sh` builds `build/Napkin.app` (needs a Mac).

Layout:
- `src/calc/` (`napkin.calc`): the calculator engine, with no UI. Lexer, vocabulary, values, Pratt parser, formatting, and the sheet evaluator. New words and units are rows in `Vocab.standard()`; see `Documentation/EXTENDING.md`.
- `src/edit/` (`napkin.edit`): the text buffer, selection, undo, movement, and stable line ids.
- `src/app.blood`, `src/view.blood`, `src/main.blood`: app state and messages, drawing, and the run loop.
- `mac/native_mac.m`: clipboard and Sparkle, exposed to Blood as `extern service Native`.

Releases and Sparkle updates: `Documentation/RELEASING.md`. Do not copy code from SoulverCore; it is a reference only.
