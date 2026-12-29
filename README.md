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
- Plain **Leave** keeps her undressed, without a bathrobe flashing up.
- **Leave And Dress** becomes **Put On Towel**: Lucia leaves in one of her four bath towels, picked at random. She puts it on once she is out of the shower,
  with an animation if you also have [Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress). Without that mod the towel just appears. Jason still gets dressed.
- **Towels in reach**: without clothes near a towel or a towel rack, Lucia gets the prompt **Put On Towel**, indoors and at a Homestead home.
- **Lucia talks**: now and then she says one of 23 of her own lines on the way in, while washing or on the way out, with a face that fits. The
  recordings are the game's own and are not included.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | played on **1.0.0**. **1.2.1** loads it without errors |
| A controller | |
| Optional: [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies). Older builds put her clothes back on while she should be bare | **1.5.3-r86** |

## Install

1. Close the game.
2. Download the zip from this page's **Releases** and copy its `plugins`, `scripts` and `mods` folders into your VISE folder (the folder with `vise_core.dll` in it).

The script keeps its old name from before the mod was renamed. To remove the mod, delete `scripts\better_shower.luau`, `plugins\immersive_showers_voice.asi` and `mods\stream\immersive_showers`.
Distances, speeds, the starting camera and how often she talks are at the top of the script. `voice = false` keeps her silent, and so does leaving out the plugin.

## Good to know

- **State:** the cameras and plain **Leave** work in game. Her lines have played in the game. The towel after the shower, towels in
  reach and the fixes of 0.5.1 are **not confirmed in play yet**. The script was made next to
  Immersive Bodies and has not been tried without it.
- **Your bathrobe:** while she washes, the wardrobe's Bathrobe outfit is swapped for her washing look, and put back when she
  wears something else. If you close the game while she is still undressed after a plain Leave, that row can stay empty. The
  [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots) app can reset it.
- The sound of the shower can start again after she has left. The cause is not found yet.
- A towel rack that is built into a room may not be found.
- Bathtubs are supported in the script but not confirmed.

## Build and tests

`tests/run.sh` runs the script against a stand-in for the game. It needs [luau](https://github.com/luau-lang/luau/releases).
`source/build.sh` builds the small plugin that asks the game for her lines, with MinGW and VISE's `sdk/include`.

## Settings for mods by others

The version is the one it is played with. Others may work too. Close the game before you change an `.ini`.

| Mod | What happens | Settings |
|---|---|---|
| [Native First Person](https://github.com/0xAuro/NativeFirstPerson) (0.7.0) | In first person the shower camera steps aside. | Nothing to change |
| Homestead (0.5.3) | At its homes she can put on a towel at the towels and towel racks you placed. | Nothing to change |

## Works together with

- **[Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies)**: After a shower she stays undressed or in her towel, and her old clothes are not put back on. Optional.
- **[Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress)**: She puts her towel on with an animation after a shower, and you can take it off in the wheel. Optional.
- **[More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots)**: If the Bathrobe outfit is left empty after a shower, Reset in More Outfit Slots can bring it back. Optional.

## My other Leonida mods

- [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies): CBBE bodies with physics, soft breasts, muscles that grow and body presets
- [Immersive Clothing](https://github.com/MasterRoshiHehe/Immersive-Clothing): keeps clothes out of her body and out of each other
- [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port): a character editor and outfit menu
- [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots): more places to save outfits, on the phone
- [Immersive Keep Outfit](https://github.com/MasterRoshiHehe/Immersive-Keep-Outfit): she keeps her outfit after loading and after missions
- [Immersive Hair Growth](https://github.com/MasterRoshiHehe/Immersive-Hair-Growth): hair that grows with time
- [Immersive Gym Training](https://github.com/MasterRoshiHehe/Immersive-Gym-Training): each exercise trains its own muscles
- [Immersive Needs](https://github.com/MasterRoshiHehe/Immersive-Needs): hunger and thirst
- [Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress): clothes off and on in layers from the wheel, with animations
- [Immersive Shop Hours](https://github.com/MasterRoshiHehe/Immersive-Shop-Hours): shops close at night
- [Immersive Mod Wheel](https://github.com/MasterRoshiHehe/Immersive-Mod-Wheel): a MODS tab in the game's own wheel
- [Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate): Skate 3 skateboarding, with the board as a weapon too
- [Immersive OStim](https://github.com/MasterRoshiHehe/Immersive-OStimLeonida): OStimGTA with the game's own look and controls (adults only)

## Credits

- **letilav0**: [VISE](https://github.com/letilav0/VISE).
- **[gta6-immersion-mods](https://github.com/zizizizizizizizizizi/gta6-immersion-mods)** (`shower_cam_unlock`) and
  **Agnaren**'s [Agii's Euphoria](https://github.com/Agnaren/agiis-euphoria): showed which game functions and bones to use. No code is
  taken from either.
- **[Ragingkitttyx](https://www.patreon.com/ragingkitttyx/posts/new-ww-animation-101087693)**: the towel animation is made from one of their undressing animations for The Sims 4. It was converted for this game, shortened and
  turned round (`source/reverse_clip.py`).
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code and text.

## Licence

MIT, see [LICENSE](LICENSE). It covers this mod's own code, not the game and not the towel animation in `mods/stream`, which stays the work of its author.
