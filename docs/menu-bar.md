# UPS in the menu bar

[ups.10s.sh](../ups.10s.sh) is an optional [SwiftBar](https://github.com/swiftbar/SwiftBar) plugin. It shows the UPS charge in the menu bar and the readings, shutdown mode and monitor state in its menu. It only reads. The warning windows and the shutdown service work without it.

![Menu bar item on mains, in a power cut, with a low UPS battery and without an answer, next to the open menu with Open UPS dashboard above the macOS NUT shutdown logo and name](menu-bar.png)

It needs the [installed client](../README.md#connect-a-real-ups) and macOS with `/usr/bin/timeout`. It asks the UPS server from the client's settings every ten seconds, without a password.

## Install or update

1. Install [SwiftBar](https://github.com/swiftbar/SwiftBar/releases) in `~/Applications`. The plugin was tested with 2.1.1.
2. From this checkout, as your normal user, copy the plugin to its own folder. Run the same commands to update it.

   ```sh
   plugins="$HOME/Library/Application Support/SwiftBar/LocalPlugins"
   mkdir -p -m 700 "$plugins" && install -m 755 ups.10s.sh "$plugins/"
   ```

3. Open SwiftBar and select that `LocalPlugins` folder. SwiftBar runs every script in the folder and its subfolders, so keep other files out of it. Allow Local Network access when macOS asks.

Two settings are optional. The menu shows the UPS model unless you set a name. Set a dashboard URL to show **Open UPS dashboard** above the project name. The link can point to `nut_webgui`, `nut-ups-dashboard` or another HTTP or HTTPS dashboard.

```sh
defaults write local.ups-menu name "Office UPS"
defaults write local.ups-menu page "http://ups.example.net/"
```

A name can have up to 40 letters, digits, spaces and `. _ ( ) / -`. Undo either setting with `defaults delete local.ups-menu name` or `page`.

## Read the menu

- A plug means mains power, a bolt means charging and a crossed-out bolt means a power cut. The runtime is the UPS's own estimate, not the shutdown countdown.
- An exclamation mark means a warning from the UPS, such as `UPS low` or `Replace battery`. The battery level follows it, and in a power cut the runtime too.
- A question mark means the UPS did not answer or its state is unclear. A triangle means that readings are incomplete or the local monitor needs a check. The menu says which.
- **Shutdown** is `Armed` or `Log only`. **Monitor** should be `Running`. The menu compares the running service with its startup record. For a full check run `sudo ./setup status`.
- Open the menu, then hold **Option (⌥)**. **macOS NUT shutdown** beside the acorn changes to **Project on GitHub**. Click it while holding Option to open the [repository](https://github.com/lukdz/macos-nut-shutdown).
- The menu can miss a short power cut and can show old readings right after sleep. It updates every ten seconds, and **Last poll** shows the time of the last try.

Option-click the item for SwiftBar's own settings. If it is missing while SwiftBar runs, check **System Settings → Menu Bar**. To remove it, quit SwiftBar and move `ups.10s.sh` to the Trash. `./test/menu-tests` checks simulated readings and failures without touching the service.

## Start SwiftBar at login

Turn on SwiftBar's own login option in its settings, or add SwiftBar in **System Settings → General → Login Items**. Use only one of them.
