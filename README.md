# AXIOM

A first-person puzzle game set inside the Institute of Necessary Truths. Each chamber grants a few specific exceptions to ordinary physics. Early on, applying a law cancels the last one. Synthesis lets you maintain two laws. Backscatter and Last Postulate let you combine three.

[Download the latest unsigned IPA](https://github.com/darknessest/axiom/releases/latest/download/Axiom.ipa) · [Installation and builds](docs/ios.md) · [Chamber guide and further experiments](docs/experiments.md)

## LiveContainer

Use **Sources → +** to add the [release feed](https://github.com/darknessest/axiom/releases/latest/download/source.json) when the repository is public. The [install page](https://darknessest.github.io/axiom/) also supports direct installation when GitHub Pages is enabled. See [iOS distribution](docs/ios.md) for private downloads and deployment settings.

## Play

Move with the left thumb and swipe on the right to look. Tap a power symbol and use the matching power switch to toggle it. Cyan changes the player, amber changes an object and violet changes the world. The filled symbols are active. Small dots above them show how many can run at once.

The hand appears near a usable device or core. Tap to interact or release a carried core. Double chevrons jump. The lightbulb opens a brief optional tip. Enter the lit elevator to finish.

**Chambers** shows all 30 puzzles. Swipe or use the shoulder buttons to turn the page. A check marks a solved chamber. Take as long as you like and use hints freely. The controls panel shows the bindings for your input device and adjusts look sensitivity. Relaunching resumes at the start of the last room.

| Action | Controller | Keyboard and mouse |
|---|---|---|
| Move and look | Left and right sticks | WASD and mouse |
| Choose law | Bumpers | 1–3 or wheel |
| Apply or release | Right trigger | F or right click |
| Use | X | E or left click |
| Jump | A | Space |
| Hint | Y | H |
| Reset | D-pad down | R |
| Pause | Start | Esc |

## Develop

Open project.godot in Godot 4.7.2. The project uses GDScript and the Compatibility renderer. No third-party game addons are required. The same project exports to iOS and Web. The game has its own original ambient score and a narration_cue signal for later voice work.

Run the same six suites used for device builds. The runner gives each suite a separate temporary profile. Graphical tests require a display.

```sh
godot --headless --import
godot --headless --script tests/campaign.gd
python3 scripts/test.py
AXIOM_TEST_PROFILE=/tmp/axiom-graphics.cfg AXIOM_CAPTURE=/tmp godot --resolution 1440x700 --script tests/duo.gd
```

The suites check apparatus rules, failure recovery, controller and touchscreen input, menu navigation, save upgrades and a complete 30-room walkthrough. The walkthrough uses normal game actions and stick inputs to physically walk into each elevator. To see the new chambers, use tests/render.gd in place of tests/duo.gd above. The Duo test keeps two laws and a recording active through a resize from 2034 × 1398 to 2670 × 1878 and back. These [iPhone Duo landscape sizes](https://www.apple.com/iphone-duo/specs/) check layout and state preservation. Physical folds, camera occlusion, iOS memory pressure and sustained device frame rate still need hardware testing.

The room shell uses one combined mesh and a shader for window light and reflections. A mipmapped 2048 × 2048 grayscale texture provides the surface grain. The 3D resolution scales with pixel budget separately from the HUD. Rendering targets 60 fps. Inspect performance on a real device before increasing the budget.

Godot Engine and third-party notices are in [docs/licenses](docs/licenses).
