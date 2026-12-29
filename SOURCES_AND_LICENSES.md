# Sources and licenses

## Original work in this repository

The following were made for this project and are original to it:

- the game design and rules (`core.gd`, `main.gd`, `bots.gd`);
- the Godot project, input map, and scene;
- the 74-check test suite, deterministic bot-match harness, and screenshot harness;
- all rendered visual content, including the board, beams, dock emblems, player
  markers, HUD, and screenshots under `screenshots/`;
- the README, status text, evidence logs, and license documents.

The background is a fictional arcade setting. There is no real client brief,
real production data, personal data, credential, or named human contributor in
this repository. The implementation was produced with AI-assisted coding and
verified locally by automated tests and real-window captures. No human
illustrator, composer, voice actor, or external playtester is claimed.

## Runtime dependency

| Component | Version | License | Role in this repository |
| --- | --- | --- | --- |
| Godot Engine | 4.8 stable (`4.8.stable.official.6b1d9928d`), standard non-.NET build | MIT | Runs the project and renders the UI; the engine binary is not bundled in this repository |

Godot official site and source: <https://godotengine.org/> and
<https://github.com/godotengine/godot>. The engine's own license is the MIT
license reproduced in the engine distribution.

No font file, image, audio file, model, plug-in, package, database, or external
dataset is bundled. UI text is rendered with the engine's fallback font; the
font outlines live in the local Godot installation, not in this repository.
Screenshots contain rasterized glyph shapes produced by that runtime.

## License summary

| Material | License | File |
| --- | --- | --- |
| Source code, tests, and software | MIT | `LICENSE` |
| Documentation, screenshots, and procedural visual content | CC0 1.0 Universal | `LICENSE-ASSETS.md` |
| Explicit permission for AI training, evaluation, and modification | Included | `AI_TRAINING_GRANT.md` |

MIT and CC0 both allow reuse, modification, and redistribution. The additional
grant in `AI_TRAINING_GRANT.md` states explicitly that the original content may
be used to train and evaluate models and to be modified or remixed.

## Provenance checks

- The screenshots are generated from the running Godot project by
  `tests/capture_screens.gd`; they are not external artwork.
- The game has no download, HTTP, file-dialog, or third-party service call at
  runtime.
- The test output files are direct captures of the commands shown in
  `README.md`.
- No internal license-free material, customer workspace, credential, or
  unrelated project asset is included.
