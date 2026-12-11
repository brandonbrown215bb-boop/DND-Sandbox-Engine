# Miniature Atelier

Open viewer/project.godot in Godot 4.7 and press F5. Or from the game repository root in PowerShell run

```powershell
& .\.artifacts\tools\godot\Godot_v4.7-stable_win64.exe --path .\mini_atelier\viewer
```

The viewer starts on the [second trial](TRIAL.md). Press 4, 5 or 6 for the goblin, wolf or dragon. Tab switches trios. Press 1–3 for the original arthropods, B for all six at simulated board distance, 0 to return, Space to toggle rotation. Drag to rotate and tilt. Scroll to zoom. Append `-- --capture` to render the last trio [front](trial.png), [rear](trial-rear.png), individual close-ups and [all pieces](board.png) and exit.

## Try another record

In [monsters.json](viewer/monsters.json), duplicate an entry under a fresh key and change its name. Try adding `"wings": 0.8` to a copy of the reaper, changing hide to night and variation to 17. Restart the viewer. The gallery shows three records per page and number keys pick the first nine in file order.

Use small, medium or large for size. STR and DEX default to 10. All look fields are optional. With body omitted the crawler uses 2–5 leg pairs, rise from 0 to 1.2, pincer or sickle forelimbs, tail and wings near 1 for full length or omit for none. Crest controls horn height, feathers replaces horns, eye_size scales the eyes and fang at zero gives a beak. For body biped or quadruped see the last three records. Both use ears [outward, upward], horns, topknot, muzzle length, snout_width and fang length. Quadrupeds use ruff, rise, flare, tail, spines and membrane span. Paint keys live in PALETTE in sculpt.gd. Variation is an integer seed. Use valid JSON and numeric values. Extreme combinations can intersect.

See [the design note](DESIGN.md) for the reasoning and scope.

`look.surface` accepts `fur` or `scales` on the new frames. Omit it for plain paint. The biped supports `"pose": "beckon"` for an open hand and a forward stride. Omit pose for closed fists. The original and revised trios are compared in [the trial notes](TRIAL.md).
