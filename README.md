# Blobnet

A calm network-building game: draw lines from the core to resources, build production chains and grow the core.
In English and German. Work in progress.

**Play on a phone:** open https://fwieder.github.io/Blobnet/ in Safari (iPhone, iPad) or Chrome (Android) and add it to the Home Screen.
It then starts like an app, works offline and saves by itself.

**Play on a computer:** download the latest version under [Releases](https://github.com/fwieder/Blobnet/releases) (Windows, Mac, Linux),
or open the project in Godot 4.8 and press F5.

An optional tutorial explains the basics, then there are seven big maps up to core level 10. Finishing all seven unlocks the next difficulty. “The world” is an extra map without difficulties: solid rock all around, and you dig your way out.

## Controls on a computer

- Drag from a blob to a cell: build a line; on empty cells you choose what to build
- Building, inserting and moving: drag the part into place, then confirm
- Click: select a blob or line, its window appears on the right
- Move the map: drag empty space, WASD, arrow keys or two fingers; zoom: mouse wheel or pinch
- U upgrade, M move, X demolish, G grid, F full screen, Z undo, N music/sounds/silent, Space stop time, 1/2/3 speed, Esc cancel or pause menu

## Structure

There are two versions with the same rules: the Godot project (computer) and one HTML file (phone). Rule changes always go into both.
Names and comments in the code are German. Every visible text exists in both languages: `Daten.t("English", "Deutsch")` in Godot, `L('English','Deutsch')` in the HTML file.

- `daten.gd`: all values, prices and building texts, this is where the balance is changed
- `netz.gd`: rules without graphics
- `konto.gd`: finished maps and difficulties; `spieldaten.gd`: records how games go, for balancing
- `welt.gd`: drawing, mouse and keys; `anzeige.gd`: stock, core goal, windows; `bauteile.gd`: buttons and windows for it
- `bilder.gd`, `formen.gd`, `nebel.gdshader`: drawing helpers; `kamera.gd`: moving and zooming; `klang.gd` and `klang/`: music and sounds
- `schrift/`: Nunito (SIL Open Font License)
- `web/blobnet.html`: the phone game, exactly the file of the Claude artifact. `web/build.py` turns it into an installable app
  (`app.html`, `app.js`: install hint and version number; `sw.js`: offline use and updates)
- `release/`: packages for players
- `tests/`: automated tests

Started from the editor, the game writes one file per game to `spieldaten/`. They stay on this computer (`.gitignore`).

## Releases

1. Raise `config/version` in `project.godot` and write `release/NEWS.md` ("New in ...").
2. Commit and push.
3. On GitHub: Actions, Release, Run workflow.

This tests the game, builds Windows, Mac and Linux, publishes them as a release and puts the phone version on GitHub Pages.
Phones only change with a release, not with a push. An installed app loads it in the background and uses it from the next start on; saved games stay.

Locally: `release/build.sh` (needs the export templates), or only the phone version with `python3 web/build.py`.

## Tests

    godot --headless --path . -s tests/test_regeln.gd
    godot --path . --fixed-fps 60 -s tests/test_bedienung.gd
