# XIChat 2.0.0 — Reply to FFXI chat from Discord

You can now answer a tell, chat with your party, or send a message to either linkshell from your **XIChat Direct** DM. If you play multiple characters, each gets its own panel showing the character name and server. Pin the panels you use most. XIChat updates them when you reconnect.

## What's new

- **Reply from a notification.** Choose **Reply as** to answer a tell or party message. If someone checks your character or directs an emote at you, the button opens a tell to that player.
- **Reply as an alt.** If you already route an alt's tells through a licensed character, the alt can now send the reply in-game. Both characters must be running XIChat 2.0.0 on the same computer and server. If the alt is offline, your main won't send in its place.
- **Check on your party.** **Status** shows your jobs, zone, HP, MP and TP. **Party Info** adds a snapshot of each member's vitals, HP and MP percentages when available, and activity such as Engaged, Idle, Mounted, Resting or KO.
- **Choose who sends.** Use the buttons on a character's panel or, if your license includes slash commands, use `/xichat` in the bot DM. You can select a sender with `from` or set a default character.

**Messages send as soon as you submit.** For a preview, try `/xichat tell to:Gavilar message:Hello! send:false`. A confirmation means Windower accepted the input. Delivery can still fail if the recipient is offline or changing zones.

## Getting started

1. Install the full addon release, including the bundled DLL. Keep your existing `licenses` and `config` folders.
2. Run `//lua reload xichat` on each character already running XIChat. For a first install, use `//lua load xichat`.
3. Open your **XIChat Direct** DM. Chat and status features enabled by your personal license are available automatically unless you've turned them off. Shared linkshell licenses continue to forward messages and don't grant sending access.

Use `//xic ws status` in-game to check your connection and settings. To keep receiving notifications without interactive features, use `//xic ws off`. Use `//xic ws on` to reconnect. XIChat remembers these choices per character.

## Optional Windower commands

**Run Command is off by default.** It requires license permission and a separate opt-in on each character. Only enable it if you trust the linked Discord account with full Windower console access, including control of other addons. Use `//xic ws command on` to enable it or `//xic ws command off` to revoke access.

See the [bot command reference](https://github.com/Kaiconure/XIChat/blob/main/bot-commands.md) for examples, per-character settings, and tell routing, or the [installation guide](https://github.com/Kaiconure/XIChat/wiki/Installation-and-Setup-Guide) for first-time setup.
