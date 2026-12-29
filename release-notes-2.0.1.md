# XIChat 2.0.1 — Automatic clock sync and party locations

**Discord replies now work even when your PC clock is a little fast or slow.** XIChat measures the difference in the background without changing your Windows clock. The 15-second delivery deadline still applies to each new submission, so delayed messages and commands won't run later.

## What's new

- **Party locations.** Use **Party Info** or `/xichat partyinfo` to see each member's last reported zone alongside their activity and vitals. For members in your zone, XIChat also shows a map square such as **H-8** when Windower can determine it.
- **More consistent linkshell timestamps.** XIChat uses synchronized time to help match copies of the same message forwarded by different players. Linkshell-only users get this automatically without a WebSocket connection.
- **Clock diagnostics.** Run `//xic ws status` in-game to see the timing source, round-trip time and approximate clock correction.

## Updating

1. Download **XIChat-2.0.1.zip** from the release assets. It includes `windower_http17.dll`.
2. Extract it into your Windower `addons` folder, merging the existing `XIChat` folder. Keep your licenses, settings and older DLLs.
3. Run `//lua reload xichat` on each character you want to update. You can update characters independently.

No new license permissions or configuration are required. To verify the update, run `//xic ws status` and look for `windower_http17`. The first timing sample may take a few seconds.

See the [bot command reference](https://github.com/Kaiconure/XIChat/blob/main/bot-commands.md) for Discord controls and the [installation guide](https://github.com/Kaiconure/XIChat/wiki/Installation-and-Setup-Guide) for first-time setup.
