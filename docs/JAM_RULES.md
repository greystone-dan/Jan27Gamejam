# Jam rules and requirements tracker

Source: [rules](https://joinaigamejam.com/#/rules), [FAQ](https://joinaigamejam.com/#/faq), [draft terms](https://joinaigamejam.com/#/terms), [safety](https://joinaigamejam.com/#/safety). Read January 1, 2027. The terms are still a draft, so recheck before submitting.

Tick a box only when it has been checked, not when it is planned.

## Key rules (breaking one can disqualify us)

| # | Rule | What it means for us |
|---|------|----------------------|
| K1 | Game-specific work starts on or after Jan 1, 2027, 12:00 AM Central | No earlier prototypes, levels, art or design docs for this game |
| K2 | At least 30 minutes of gameplay, with a clear beginning and ending | Sets the minimum scope. Ask organizers before relying on repeated rounds or an endless mode |
| K3 | Windows PC or browser | Pick the export target early |
| K4 | Free to play throughout the event | No purchase or subscription |
| K5 | Rights to everything included | Log the source and license of each asset and piece of outside code as it is added |
| K6 | Every AI tool disclosed (code, art, writing, audio) | Log tools as we use them, Claude included |
| K7 | No real person's name, likeness, voice or persona without written permission | Includes Asmongold, AI voice clones and lookalikes |
| K8 | One game per person | The first submission locks the team, project and listing |
| K9 | No builds, store links or playtest requests in the jam Discord, including DMs | Find playtesters elsewhere |
| K10 | No paid votes, vote trades, bots or alternate accounts | Promoting the trailer is fine |
| K11 | Suitable for livestreaming, and no malware, hidden downloads or undisclosed data collection | Applies to add-ons and AI-written code too |

## Dates

| Milestone | Central | Eastern |
|---|---|---|
| Building opens | Jan 1, 12:00 AM | Jan 1, 1:00 AM |
| **Entry deadline** | **Jan 28, 11:59 PM** | **Jan 29, 12:59 AM** |
| Trailer voting | Jan 29, 12:00 AM to Jan 31, 11:59 PM | Jan 29, 1:00 AM to Feb 1, 12:59 AM |
| Live finals | Feb 1, time not announced | Feb 1 |

## 1. Eligibility (Daniel, do first)

- [x] Discord account created before Dec 1, 2026, 12:00 AM Central (`/verify` passed, Jan 1, 2027)
- [ ] 18 or older, and of legal age where you live
- [ ] Local law allows entering and receiving prizes
- [x] Joined the jam Discord through the official site
- [ ] Twitch linked
- [ ] itch.io account ready to link (not needed for Spawn)
- [ ] Any teammates meet the same rules, with the prize split agreed in writing

## 2. During development

- [ ] Git history running from the first day, as dated proof of work
- [ ] Dated screenshots or exports saved along the way
- [ ] AI tool log kept up to date (below)
- [ ] Asset and code log kept up to date (below)
- [ ] Full playthrough timed at 30 minutes or more
- [ ] Clear beginning and ending in the game
- [ ] Tested on a Windows PC or in a browser, outside the Godot editor

## 3. Build and game page (itch.io route)

- [ ] Public itch.io page, first published on or after Jan 1, 2027
- [ ] One free standalone ZIP as the only upload, not marked as a demo
- [ ] ZIP is 512 MiB or less, and 2 GiB or less unpacked
- [ ] No file over 512 MiB, and no more than 10,000 entries
- [ ] Stored or Deflate compression, with expansion of 200x or less
- [ ] No password, nested archives, disk images or file links
- [ ] Browser game: playable export included in the ZIP
- [ ] No installer, special hardware or separate login, unless organizers approve it

Alternative: a free browser game hosted on Spawn, which needs no ZIP or itch.io account.

## 4. Trailer

- [ ] On YouTube or Vimeo
- [ ] At least 60 seconds long
- [ ] At least 30 seconds of unedited gameplay, ideally one continuous take at normal speed
- [ ] No download links, store links, QR codes or "DM for a build" in the video, description, thumbnail or end card

Both community votes ($90,000 of the prizes) are based on the trailer alone.

## 5. Entry form

- [ ] Title, developer or team name, and credits
- [ ] Private contact
- [ ] Game page link
- [ ] Description and genre
- [ ] Controls and setup instructions
- [ ] Estimated playtime
- [ ] Cover image (the YouTube thumbnail counts)
- [ ] Trailer link, with the unedited gameplay time in seconds
- [ ] AI and asset disclosures
- [ ] Creator award only: channel with 500 or more followers registered
- [ ] Final terms read and accepted by Daniel
- [ ] Submitted in My entry (a saved draft does not count)
- [ ] Verification code added to the itch.io description
- [ ] Entry shows as approved

Any edit or new build needs another scan and review, so submit early. Leave the ZIP unchanged after submitting.

## 6. After the deadline

- [ ] Check My entry for an identity check request and its deadline
- [ ] If notified of a prize, respond within 14 days

## Judges' Choice scoring ($10,000, finalists only)

| Fun and gameplay | Originality | Polish | Visuals and audio | Replayability |
|---|---|---|---|---|
| 40% | 20% | 15% | 15% | 10% |

## Open questions

- [ ] When do entries open? Not announced.
- [ ] Are the final terms published, and did anything change?
- [ ] What time are the live finals?
- [ ] Does the scanner accept Godot `.pck` files? The rules name Unreal and Electron files, not Godot's. Ask in #submission-support.

## AI tool log

| Tool | Used for | First used |
|---|---|---|
| Claude | Rules research, planning, project setup, code, code-made sound effects, the music tool, and music written or edited in it at Daniel's request | Jan 1, 2027 |
| Claude | Rules research, planning, project setup, code, code-made sound effects and 3D models, the music tool, and music written or edited in it at Daniel's request | Jan 1, 2027 |

## Asset and code log

Log everything we didn't make ourselves, in the same commit that adds it: art, audio, fonts, shaders, add-ons, libraries, and code copied or adapted from online.

- **Good to use:** CC0, MIT, BSD, Apache 2.0, CC BY, OFL (fonts). Credit the author where the license asks for it.
- **Check first:** GPL, CC BY-SA, and store or custom licenses. Read the terms and note any limits here.
- **Don't use:** anything with no stated license, "non-commercial" or "no derivatives" terms (the jam pays prizes, and we will edit things), or ripped from another game.
- Keep the license file next to the asset or code when it comes with one.
- If a pack was made with AI, add it to the AI tool log too.

| Item | Type | Author | Source link | License | Used in | Changes made | Added | Credit text needed |
|---|---|---|---|---|---|---|---|---|
| Godot Engine 4.8 | Engine | Godot Engine contributors | https://godotengine.org | MIT | Whole game | None | Jan 1, 2027 | Yes, include the Godot license text with the game |
| Universal Animation Library (Standard, free) | 3D mannequin and 46 animations | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html (downloaded from https://opengameart.org/content/universal-animation-library) | CC0 1.0 | assets/animations/universal_animation_library, not used in the game yet | None, only the Godot GLB and license file kept | Jan 1, 2027 | No |
| Blender 5.3 (Python module) | Modelling tool | Blender Foundation | https://pypi.org/project/bpy/ | GPL (the tool only; what it makes is ours) | tools/rope_arm, to build the rope arm model | None, not shipped with the game | Jan 1, 2027 | No |
| VSCO 2 Community Edition (selected notes) | Orchestra, piano, organ and drum recordings | Versilian Studios; organ by Simon Dalzell (Ivy Audio) | https://github.com/sgossner/VSCO-2-CE | CC0 1.0 | tools/composer/samples (the music tool; in the game only through music exported from it) | Trimmed, level-matched, looped, converted to mp3 | Jan 1, 2027 | No (credit encouraged) |
| VexFlow 4.2.5 | Sheet music library | Mohit Muthanna Cheppudira and contributors | https://www.vexflow.com | MIT (license beside the file) | tools/composer/vendor, music tool only | None | Jan 1, 2027 | No, not shipped with the game |
| MakeHuman base body, shape targets, game rig weights and face masks (from the MPFB2 repository) | 3D human mesh and data | MakeHuman community | https://github.com/makehumancommunity/mpfb2 | CC0 1.0 (asset data; the add-on's code is not used) | humanlab/human/*.glb, the human enemies | Reshaped, re-posed to the animation skeleton, painted; clothes, wounds and guns built on it by our scripts | Jan 1, 2027 | No |
| Universal Animation Library (Standard), second copy | 46 animations | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html | CC0 1.0 | humanlab/human/anims.glb | Retargeted to the enemies when loaded | Jan 1, 2027 | No |
| Blender 5.3 (Python module) | Modelling tool | Blender Foundation | https://pypi.org/project/bpy/ | GPL (the tool only; what it makes is ours) | tools/rope_arm and tools/enemies, to build the rope arm and enemy robot models | None, not shipped with the game | Jan 1, 2027 | No |
| Universal Animation Library (Standard, free) | 3D mannequin and 46 animations | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html (downloaded from https://opengameart.org/content/universal-animation-library) | CC0 1.0 | assets/animations/universal_animation_library, not used in the game now (it was the player's body until the robot model), kept for later | None, only the Godot GLB and license file kept | Jan 1, 2027 | No |
| Modular SciFi MegaKit (Standard, free) | 3D walls, floors, props and their textures | Quaternius | https://quaternius.com (downloaded from https://opengameart.org/content/modular-sci-fi-megakit) | CC0 1.0 | assets/environment/modular_scifi_megakit, the room | Only the pieces we use kept, moved into one folder; darkened and aged by our own shader in the game | Jan 1, 2027 | No |
| MakeHuman base body, shape targets, game rig weights and face masks (from the MPFB2 repository) | 3D human mesh and data | MakeHuman community | https://github.com/makehumancommunity/mpfb2 | CC0 1.0 (asset data; the add-on's code is not used) | assets/humans/*.glb, the human enemies | Reshaped, re-posed to the animation skeleton, painted; clothes, wounds and guns built on it by our scripts | Jan 1, 2027 | No |
| Universal Animation Library (Standard), second copy | 46 animations | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html | CC0 1.0 | assets/humans/anims.glb | Retargeted to the enemies when loaded | Jan 1, 2027 | No |
| VSCO 2 Community Edition (string and drum notes) | Orchestra recordings | Versilian Studios | https://github.com/sgossner/VSCO-2-CE | CC0 1.0 | Inside assets/music/bad_signal_*.ogg, our own track, made with our music tool | Sequenced, mixed and glitched by us | Jan 2, 2027 | No (credit encouraged) |
| Chakra Petch SemiBold font | Font (WOFF2, latin) | The Chakra Petch Project Authors | https://fontsource.org/fonts/chakra-petch (from the npm package @fontsource/chakra-petch) | OFL 1.1 | assets/fonts, menus and HUD | None | Jan 2, 2027 | Yes, ship the OFL text kept beside it |
| Barlow Medium font | Font (WOFF2, latin) | The Barlow Project Authors | https://fontsource.org/fonts/barlow (from the npm package @fontsource/barlow) | OFL 1.1 | assets/fonts, menus and HUD | None | Jan 2, 2027 | Yes, ship the OFL text kept beside it |
| Share Tech Mono font | Font (WOFF2, latin) | Carrois Apostrophe | https://fontsource.org/fonts/share-tech-mono (from the npm package @fontsource/share-tech-mono) | OFL 1.1 | assets/fonts, menus and HUD | None | Jan 2, 2027 | Yes, ship the OFL text kept beside it |
