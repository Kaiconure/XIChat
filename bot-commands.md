# XIChat bot commands

Install your personal license and load XIChat. Chat and status features follow your license automatically unless you previously turned them off. **Run Command** requires a separate local opt-in.

Use `/xichat` in your **XIChat Direct** Discord DM. Type `//xic` commands in FFXI chat on the character you want to configure.

## Turn interactive features on or off

| In-game command | What it does |
| --- | --- |
| `//xic ws status` | Show the loaded DLL, connection state, clock synchronization and local settings. “Per license” means the addon allows the feature if your license grants it. |
| `//xic ws off` | Disconnect this character and stop interactive chat, replies, status queries and remote commands. Ordinary notification forwarding continues. |
| `//xic ws on` | Reconnect with your saved preferences. This is the default on a fresh install. |
| `//xic ws retry` | Restart the connection after a permission or connection change. |
| `//xic ws ping` | Check the connected service's response time. |

The master switch applies to **one character**. It remembers your choices across reloads and logins. Turning it back on preserves individual settings, including any prior Windower command opt-in.

With DLL 17, XIChat measures the service clock automatically. If a request reports that clock synchronization is unavailable, wait a few seconds and check `//xic ws status`. A healthy sample shows the timing source, round trip and approximate correction. The correction only applies inside XIChat. It never changes the Windows clock.

## Choose a character in Discord

| Discord command | What it does |
| --- | --- |
| `/xichat characters` | List your connected characters with slash command access. |
| `/xichat default from:Carbonite@Bahamut` | Set your default sender until you clear it or the service restarts. |
| `/xichat clear` | Clear your default sender. |
| `/xichat panel` | Bring a copy of the selected character's controls to the bottom of the DM. Pin the original panel for use across reconnects. |
| `/xichat status` | Show jobs, zone, HP, MP and TP. |
| `/xichat partyinfo` | Show each party member's zone, map square when available, activity, HP, MP, available percentages and TP. |

Party activity includes Idle, Engaged, Mounted, Resting and KO. If Windower can't see a member or they're in another zone, the panel shows **Out of range** and keeps any available vitals. Unrecognized states appear as **Status unavailable**.

Party Info shows each known zone, even for members in other zones. A map square such as **H-8** appears only when Windower can resolve a position in your current zone. Locations are snapshots taken when you request them.

Add `from:Carbonite@Bahamut` to a panel, status, or send command to select that character explicitly. If you have multiple characters online and no default, choose one with `from`. A button always uses the character shown on it.

## Send chat or run a command

**These commands submit immediately.** Add `send:false` to preview without sending or executing anything. For example, try `/xichat tell to:Gavilar message:Hello! send:false` to check the sender and recipient first.

| Discord example | Destination |
| --- | --- |
| `/xichat tell to:Gavilar message:Hello!` | Gavilar |
| `/xichat party message:Thanks for the invite!` | Your current party |
| `/xichat ls1 message:Good morning!` | The linkshell equipped in slot 1 when the message is submitted |
| `/xichat ls2 message:Anyone free?` | The linkshell equipped in slot 2 when the message is submitted |
| `/xichat command command:input /echo XIChat test` | The selected character's Windower console |

Use a single line of up to 120 printable ASCII characters. Avoid semicolons and leading slashes. Chat also disallows angle brackets. For Windower commands, omit the leading `//`.

You can also use the panel buttons or **Reply as** on eligible notifications. Submitting a form sends immediately. A confirmation means Windower accepted the input. Check the game before retrying an unconfirmed send.

If another player examines your character or directs an emote at you, **Reply as** opens a tell to that player. Check the names in the form before submitting. This requires personal interaction notifications and tell access. Emotes you send or observe between other players have no reply button.

## Optional per-character controls

With WebSockets on, use these in-game commands to change individual permissions. Enabling a feature still requires a license that grants it.

| Feature | Enable | Disable | Fresh install |
| --- | --- | --- | --- |
| Tells | `//xic ws tell on` | `//xic ws tell off` | Per license |
| Party chat | `//xic ws party on` | `//xic ws party off` | Per license |
| Linkshell 1 | `//xic ws ls1 on` | `//xic ws ls1 off` | Per license |
| Linkshell 2 | `//xic ws ls2 on` | `//xic ws ls2 off` | Per license |
| Windower commands | `//xic ws command on` | `//xic ws command off` | Off |

**Only enable Windower commands if you trust the linked Discord account with console access.** Commands can control other addons, change settings and send chat independently of individual chat switches. You can use regular chat, status queries and routed replies with console access off.

## Route an unlicensed alt's tells

Run these on the **unlicensed alt**. The licensed character and alt must be on the same server and trusted computer.

| In-game command | What it does |
| --- | --- |
| `//xic routing -name Carbonite` | Forward notifications through Carbonite and allow replies when Carbonite's license permits them. |
| `//xic routing status` | Show the current routing recipient. |
| `//xic routing off` | Stop forwarding and replies through that recipient. |

If Gavilar tells Steris, choose **Reply as Steris to Gavilar** in Discord. Carbonite relays the reply and Steris sends it in-game. Carbonite never substitutes for an unavailable alt. See [personal notification routing](readme.md#personal-notification-routing) for setup and compatibility details.
