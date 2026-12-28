# Immersive Showers

A free camera while she washes, for the story mode of **Leonida**. The game locks the camera behind her in the shower. This
script gives it back to you.

> **This is vibecoded.** All of the code was written by Claude (Anthropic's AI). MasterRoshiHehe decided what it should do
> and tried it in the game. No human has reviewed it line by line.

> **Not affiliated with the rightful copyright owners.** Unofficial, free fan project. The names and content of Leonida belong
> to their owners, who reserve all rights to them. No game files are included. Offline story mode only.

**Contains nudity**, as the game's own shower does.

## What it does

- **Free camera**: the right stick turns the camera around her.
- **Cinematic camera**: slow shots that follow her hands.
- Press the **right stick** in to switch between the two.
- Neither goes through walls. In first person the script steps aside.
- Plain **Leave** keeps her undressed, without a bathrobe flashing up. **Leave and dress** works as in the game.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | played on **1.0.0**. **1.2.0** loads it without errors |
| A controller | |

## Install

1. Close the game.
2. Download the zip from this page's **Releases** and copy `scripts\better_shower.luau` into the `scripts` folder of your VISE folder (the folder with `vise_core.dll` in it).

The file keeps its old name from before the mod was renamed. To remove the mod, delete it. Distances, speeds and the starting camera are at the top of the file.

## Good to know

- **State:** the cameras work in game. The way **Leave** works in 0.2.1 is not confirmed yet. It was made next to a body mod
  and has not been tried without one.
- **Your bathrobe:** while she washes, the wardrobe's Bathrobe outfit is swapped for her washing look, and put back when she
  wears something else. If you close the game while she is still undressed after a plain Leave, that row can stay empty. The
  [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots) app can reset it.
- Bathtubs are supported in the script but not confirmed.

## Tests

`tests/run.sh` runs the script against a stand-in for the game. It needs [luau](https://github.com/luau-lang/luau/releases).

## Credits

- **letilav0**: [VISE](https://github.com/letilav0/VISE).
- **[gta6-immersion-mods](https://github.com/zizizizizizizizizizi/gta6-immersion-mods)** (`shower_cam_unlock`) and
  **Agnaren**'s [Agii's Euphoria](https://github.com/Agnaren/agiis-euphoria): showed which game functions and bones to use. No code is
  taken from either.
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code and text.

## Licence

MIT, see [LICENSE](LICENSE). It covers this script, not the game.
