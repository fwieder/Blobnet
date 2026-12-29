# Rules for working on this project

The structure is described in `README.md`.

- **Two versions, always.** Every change to the rules goes into the Godot project and into `web/blobnet.html`, with the same numbers.
- **Two languages, always.** Every visible text exists in English and German, English is the default.
- **`web/blobnet.html` is also the Claude artifact.** Keep both identical, everything that only the installable app needs belongs in `web/app.*`.
- **Saved games.** When rules change, old saves must still load or be converted.
- **Git.** Commit after every finished step, stay on `main`. Commit messages in English. Frederik does the pushing and starts the releases.
- `tests/test_regeln.gd` must pass before a commit.
