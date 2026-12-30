# TurboDeloaded

**Trackmania Turbo’s original 200-track campaign, running in ManiaPlanet 4.**

![TurboDeloaded campaign showing the Green tracks in Canyon](TurboDeloaded-screenshot.jpg)

## What’s included

- Drive Canyon, Valley, Lagoon and Stadium with MP4 cars and physics. Pick a flag, environment and track from the campaign menu.
- Compare your personal best with the selected medal in the race HUD. **Stats** breaks down progress by flag and environment. **Closest STM** takes you to your smallest unbeaten Super Trackmaster gap.
- Chase the original author times (RTM) and [Turbo Center’s PC Super Trackmaster times](https://docs.google.com/spreadsheets/d/1NgkSbAMPm3VcLhXi1Z5oLPQQ8vCjcCSI2S_U_lTOkPA/edit#gid=193237318) (STM). Optional **Ultimate Medals Extended** integration uses the same STM targets.
- Lighting downloads automatically on first play. No shadow baking required.

**There’s something waiting for you at 200 RTMs and 200 STMs.** Check **Rewards** for your progress and see the [completion prizes](#completion-prizes) below.

## Install

**Keep Trackmania Turbo installed on the same Windows PC.** The plugin collects the title and required assets from your Steam or Ubisoft Connect installation. After setup you can play directly in MP4.

**Updating?** Update the MP4 plugin, then run **Install / Resume** at stations to get the corrected Stadium freewheel roads. You can also select **Update Roads** on an affected track to return to setup. Keep your existing files and station. Setup reuses verified exports.

1. Install [Openplanet](https://openplanet.dev/) for **both games** and enable Developer Mode for unsigned plugins. Launch each game once, then close both.
2. Install **TurboDeloaded** from SlopMarket in MP4, or put [TurboDeloaded.op](https://github.com/ydooWoody/TurboDeloaded/releases/latest/download/TurboDeloaded.op) in `%USERPROFILE%\Openplanet4\Plugins\`. Keep the filename.
3. At the MP4 stations screen, choose **F3 → Plugins → TurboDeloaded | Setup → Install / Resume**.
4. If prompted, launch Turbo and leave it at **Insert Coin**. No maps to load. When setup shows **1025 / 1025**, close Turbo and return to MP4 stations. Setup resumes automatically.
5. If asked, open a standard TrackMania² station and wait at its menu until the check finishes. Return to stations.
6. Follow any Windows copy instructions below. Once setup finishes, restart MP4 and open the Turbo station. Assign it to a free slot if needed.

### If setup asks for a Windows copy

Note the **From** and **Into** folders, then close MP4. Use File Explorer to copy the files and approve the Windows copy if prompted. Keep running MP4 normally.

- **New install or road update** — Copy the prepared `GameData` folder into the folder containing `ManiaPlanet.exe`. Merge folders and skip existing files.
- **Stadium palm update** — Copy and replace only the `GrassBase` files listed by setup. Setup verifies the old files and saves backups first.

Reopen MP4 and wait at stations for verification.

<details>
<summary>Setup checks and lighting options</summary>

If detection fails, set **Turbo installation folder** in the plugin settings. If setup stops, use **Install / Resume** again. Verified exports are reused. **Repair and removal → Check only** verifies the title and 1,287 resources.

Setup adds files to shared MP4 `GameData` and your user folders. It backs up recognized older versions of the Turbo collector when updating them. If a modified file blocks setup, check the Openplanet log for the exact path. Back up any custom files before changing them.

You can play without baking shadows. On first play, the plugin requests that track’s lighting from the project’s GitHub release and checks it against the original map before saving a local copy. If the download fails, you can still drive with the original lighting. Track 163 always uses its original lighting because MP4’s editor crashes while opening it.

To preload all 199 available tracks, use **F3 → Plugins → Turbo | Local shadows → Download missing lighting 001–200**. Turn off **Fetch missing lighting when I play** in the plugin settings to disable automatic downloads.

</details>

## Limitations

This first build is experimental. Handling, surfaces, checkpoints, respawns and coaster transitions may differ from Turbo. Some medal times may be unreachable with MP4 physics. RTM and STM attempts run without a target ghost.

Lighting is available for 199 tracks. **163 keeps its original lighting** because MP4’s editor crashes while opening it. Other tracks also fall back to original lighting if a download fails.

Stats use records available locally in MP4. Normal MP4 networking applies. Score syncing and medal persistence are unconfirmed. A dedicated TurboDeloaded leaderboard is a possibility for later.

## Completion prizes

- **200 RTMs** earn 2,000 Planets.
- **200 STMs** earn 200,000 Planets. The first verified player to reach 200 STMs also earns **$50 USD**.

Each player can earn each tier once. Keep your replays for review. Verification and payment are manual. A local medal count alone doesn’t establish a claim or decide the bounty.

Optional prize tracking is off by default. If you opt in and configure a review server, it receives your MP4 login and the RTM/STM status of each track when progress changes. It receives no passwords or replays. No review server is configured by default.

## Bugs and ideas

Use **SlopBot** in Discord to report a bug or suggest a feature.

- `/slop type:Bug plugin:TurboDeloaded request:Track 044 respawns me below the road after the downhill checkpoint`
- `/slop type:Feature plugin:TurboDeloaded request:Add a random track button`

For bugs, include the track number, where it happens and how to reproduce it. Keep personal information and game files out of reports.

## Remove

At MP4 stations, open **TurboDeloaded | Setup → Repair and removal → Remove unchanged files added by this plugin**. Close both games and remove `TurboDeloaded.op` from the Plugins folders in `Openplanet4` and `OpenplanetTurbo`. Files you copied manually, changed files, backups, Openplanet exports and local lighting copies remain. Keep the shared `GameData` folder intact.

## Build from source

Run `pwsh -File ./Build.ps1` with PowerShell 7. This packages the source in `src/` into `dist/TurboDeloaded.op`. No game assets are included.

TurboDeloaded is a community project unaffiliated with Nadeo or Ubisoft.
