# Extending Napkin

Most new features are a row of data, not new code. This guide goes from the cheapest change to
the most involved one. Run `blood test --engine vm src/` (or plain `blood test src/` on a Mac)
after each change, and add a line to `src/calc/sheet_tests.blood` for anything new.

## How a line becomes an answer

Each line goes through four steps, all in `src/calc/`:

1. `lex.blood` splits the line into tokens (numbers, words, operators, currency symbols) and
   decides whether it is a heading, divider, comment, or normal line.
2. `classify` in `eval.blood` reads the words against the vocabulary, longest phrase first, and
   turns them into terms (values, units, operators, functions). It also records on each token
   what it was read as, which the editor uses to color it. Words it does not know become
   commentary.
3. The Pratt parser in `eval.blood` evaluates the terms. A line may hold several expressions; the
   last one that evaluates is the answer.
4. `sheet.blood` runs the lines top to bottom with a `Scope` (variables, `prev`, the current
   block for `sum` and `average`), and `format.blood` turns the value into the answer text.

## Add a word, unit, or currency

Add a row in `Vocab.standard()` in `src/calc/vocab.blood`:

```blood
v.unit("ly", "ly, light year, light years", .Length, 9460730472580800.0)
v.words("grand", .Scale(1000.0))
v.currency("₩", "krw, won")
```

When an abbreviation means different units in different places, register the alternate
reading: `v.reads_as("m", "min")` makes `m` mean minutes beside a time (`4h 54m`, `1m 30s`).

The first argument of `unit` is the symbol answers print; the second lists every spelling,
including multi-word ones. A unit's factor converts it to its dimension's base unit (metre,
kilogram, second, byte, kelvin, litre, square metre, radian). Phrases match case-insensitively
unless they start with `=`, as in `=K` (kelvin) versus `k` (thousand).

Time zones are rows too: `v.zone("Lisbon", "lisbon", "Europe/Lisbon")` follows the Mac's time
zone database, and `v.fixed_zone("NZST", "nzst", 12.0)` is a fixed offset in hours.

## Add a function

Add a variant to `Func`, a `v.words(...)` row for its names, and one arm in `apply_func`, all in
`vocab.blood`.

## Add new syntax

For a construct the parser does not know yet, such as dates or `x per hour` rates:

1. Add a `Meaning` variant in `vocab.blood` and register its words.
2. Map it to a `Term` in `match_words` (`eval.blood`), and give it a token `Kind` in `term_kind`
   so the editor colors it.
3. Teach the parser about the term: `parse_prefix` for something that starts an expression,
   `binding` and `parse_expr` for an infix operator, `postfix` for something that follows a
   number.

A new dimension (say, speed) needs a `Dim` variant and its units; conversion and arithmetic in
`value.blood` work on any dimension.

## Hooks for animation

The UI is built so that motion can be added without touching the parser:

- Every line has a stable id in `Buffer.line_ids` (`src/edit/buffer.blood`). Ids survive edits,
  inserts above, and undo, and the view keys each row and answer by it (`l$id`, `v$id`), so an
  answer that appears, changes, or disappears animates with its own line.
- Answers use styles with `fade_enter`, `fade_exit`, and `animate` (`Styles` in
  `src/view.blood`), so they already fade in and out. A drawer that opens under a line would be a
  child of the same keyed row.
- Each token carries the `Kind` it was read as (`Variable`, `Unit`, `Keyword`, `Function`, `Text`,
  ...), and token runs are keyed by column with `animate: true`, so a word that turns from
  commentary into a recognized unit changes color smoothly. A stronger effect, such as a brief
  highlight when a token is first recognized, can compare a line's token kinds with the previous
  `results` in `App.recalculate`.
- `LineResult` (`sheet.blood`) holds the value, the answer text, and whether the line assigned a
  variable, which is the state a drawer or a "copied" flash would read.
