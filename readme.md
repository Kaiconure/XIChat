## Overview

XIChat is an addon for FFXI and Windower 4, which serves as the client side of a service that allows for linkshell chat to be mirrored to any number of destinations. The currently supported destinations are Slack and Discord, but new ones can be added at any time without updating the client addon (it's all handled on the server).

XIChat uses secure HTTP (SSL/HTTPS) via a custom-developed native C++ DLL. As far as I am aware, this is the first networking implementation available to Windower addons that allows for secure communication over the internet.

You can get the latest release [here](https://github.com/Kaiconure/XIChat/releases).

*Note: Because this addon uses an online service, API keys are required for it to work.*

## Installation guide
You can view our step-by-step setup guide [here](https://github.com/Kaiconure/XIChat/wiki/Installation-and-Setup-Guide).

## How does it work?

API keys are issued based on your player/character/toon name, linkshell name, and server name. They will come in the form of a JSON configuration file which can be dropped into the "licenses" folder under the addon.

Matching messages are sent to a custom web service, which handles message normalization/de-duplication, and multicasting.

- **Normalization** - This breaks the message down into a basic representation, independent of variables such as time zone and linkshell slot. This offers several advantages, including the ability to "de-dupe" messages. It's what allows you to crowdsource messages across any number of players in your linkshells to ensure zero downtime. *Note: De-duplication does not currently handle distinguishing between language filtered and non-language filtered messages. For this reason, I recommend turning off language filters for anyone running the addon with an API key.*
- **Multicasting** - The XIChat service will take any matching message sent with your API key, and re-broadcast it to all configured destinations. This means your Discord or Slack access tokens are **never** sent to anyone in your LS; it's configured one time on your account, and XIChat's own API keys handle the rest.

**API keys should be treated like passwords.** Keep them safe.

## Automatic clock synchronization

XIChat 2.0.1 with DLL 17 measures the service clock in the background. This helps match copies of the same linkshell message from different players and keeps Discord requests on their 15-second deadline even when your PC clock is off. XIChat never changes your Windows clock.

Linkshell-only characters use HTTPS without opening a WebSocket. Forwarding continues while XIChat gets its first timing sample. Use `//xic ws status` to see the timing source and approximate clock correction. If you see **legacy system clock**, check that you installed the DLL bundled with the release.

## Private Discord controls

See the [bot command reference](bot-commands.md) for Discord examples, Windower switches, and tell routing.

Install your personal license and load XIChat. If your license includes interactive messaging, XIChat Direct automatically sends a private panel for each eligible online character. Pin the panel in your DMs for easy access. XIChat updates the same message when you reconnect.

The character and server appear on the panel. **Send Tell** asks for a recipient and message. **Party Chat** sends to that character's current party. Submitting the form sends the message immediately. You can also reply from eligible notifications. A submission confirmation means Windower received the input. It does not confirm delivery to another player.

**LS1** and **LS2** send to the linkshell equipped in that slot when Windower receives the message. Check the equipped slots before sending. Each slot needs its own personal license permission. Shared linkshell notification licenses do not grant sending access. Use `//xic ws ls1 off` or `//xic ws ls2 off` to disable a slot locally.

**Run Command** requires a separate license permission and is off locally by default. Use `//xic ws command on` to opt in for this character and `//xic ws command off` to revoke access. Only enable it if you trust the linked Discord account with full Windower console access, including control of other addons. Commands can change settings or act on other game instances.

Enter a single console line without the leading `//`, for example `input /echo XIChat test`. The form runs it on submission. Use up to 120 printable ASCII characters without semicolons. The confirmation reports submission only. Console output stays in Windower.

If your license allows it, **Status** shows your character's jobs, zone, HP, MP and TP. **Party Info** shows the current party's names, activity, available vitals and known zones. Members in your zone also show a map square when Windower can locate them. Both request a snapshot when you click. They do not send anything to game chat.

On a personally licensed character, you can reply by tell to a player who examines you or directs an emote at you. Use **Reply as** on the notification. This uses the same permissions as sending a tell.

Where slash commands are enabled, use `/xichat panel` in the bot DM for a fresh copy of the controls. Use `from` to choose a character. The copy works until that character reconnects. Pin the original panel for ongoing use.

**Slash commands submit immediately.** For `tell`, `party`, `ls1`, `ls2` and `command`, set `send:false` to preview without sending chat or running a command.

You can disable interactive messaging and status queries locally with `//xic ws off` or disable a single chat mode with `//xic ws tell off` or `//xic ws party off`. These choices persist. Use `on` in place of `off` to restore what your license permits. Use `//xic ws status` to check your connection. Ordinary notification forwarding works independently.

## Personal notification routing

On a character without a personal license, configure a recipient with:

```text
//xic routing -name Samsonite
```

This saves `routing_recipient` in `config/players/<player-name>.json` and takes
effect immediately. Settings are loaded again on login or `//xic reload`.
The Windower Send addon must be loaded, and the recipient must be running XIChat
with a personal license that allows notifications.

XIChat forwards incoming and outgoing tells, checks received, bazaar sales, and targeted emotes. Notifications
identify the original character, for example `Steris received a tell: Kaladin>> Hello!`.
KO and revival messages use the same route and include the zone when available.
Interactions involving Samsonite are suppressed, regardless of name casing.
This includes bazaar purchases made by Samsonite. Routed bazaar notifications
include the buyer, item, quantity, and original seller in the message text.
Characters with a personal license continue to use their own license and filters.

### Replying through an unlicensed alt

Setting the routing recipient also enables replies when that recipient's license permits them. Existing routes work automatically after both characters reload the updated addon. Use `//xic routing status` to see the active recipient or `//xic routing off` to stop both forwarding and replies. Local WebSocket and tell opt-outs still block replies.

XIChat uses Windower's local IPC for tells. Both characters must be on the same server and computer. Only enable this where you trust the local Windower instances and addons. IPC messages do not authenticate the sending character. Other notification types and tells to older addons use Send.

When Kaladin tells Steris, Samsonite forwards a notification to Discord with **Reply as Steris to Kaladin**. Steris submits the tell in-game. Samsonite never substitutes as sender. The reply button requires a new routed notification. If no confirmation arrives, check the game before trying again.

## FAQs

- **How do I install my license?** Copy your license file into the `licenses` folder under `Windower4/addons/XIChat`. Either add XIChat to your init.txt, or load the addon manually with `lua load xichat`.
- **Someone in my LS leaked their API key/license. What do I do?** Each individual license can be revoked on the server. I am working on a way for you to self-revoke keys, but for now you can just let me know. It's worth noting that the API keys are designed to only work for the player/linkshell it was assigned to.
- **I want to set up another destination. How do I do that?** Let me know. Slack and Discord are already supported, so that's easy. If you want something else (SMS, TikTok, etc), let's have a conversation. This would *not* require addon or license updates, multicast is handled 100% on the server side.
- **How much does it cost?** I'll give out a few free licenses to people in my own linkshells. I may also give out limited term trial licenses if you want to try it out. However, it costs me money to host all of this stuff and the cost only increases with use. I don't know what the fee will be, but there will need to be *something* in order for me to justify the hosting cost. I'm thinking somewhere in the realm of $25/year for five licenses per linkshell.
- **What's the best way to use my licenses?** Optimally, you'd distribute licenses across users who collectively give you 24/7/365 coverage of the LS. This way you don't miss anything.
