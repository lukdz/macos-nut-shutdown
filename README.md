<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.webp">
    <img src="docs/logo-light.webp" width="512" alt="macOS NUT Shutdown">
  </picture>
</h1>

[macOS NUT Shutdown](https://github.com/lukdz/macos-nut-shutdown) warns you when
the power goes out. On an Apple silicon desktop Mac, it can also shut down the
computer before the battery in your uninterruptible power supply (UPS) runs out.

In a home lab or small office, several computers may share one UPS. You can
connect it to a Raspberry Pi or another computer running
[Network UPS Tools (NUT)](https://networkupstools.org/). Your Mac monitors
the UPS over the network and can show the estimated runtime in the menu bar.

**The client starts in log-only mode.** It shows warnings and records when
the Mac would shut down. Automatic shutdown requires explicit confirmation.
MacBooks stay in log-only mode.

Written in [Zsh](https://www.zsh.org/) and [POSIX shell](https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html)
and released under the [MIT license](LICENSE). First published in December 2026.
Current version [v0.1.0](https://github.com/lukdz/macos-nut-shutdown/tree/v0.1.0) (January 2, 2027).

[Try it](#try-a-simulated-outage) · [Install](#connect-a-real-ups) · [Menu bar](docs/menu-bar.md) · [Automatic shutdown](#enable-automatic-shutdown) · [Maintenance](docs/maintenance.md) · [Participation](#participation)

<img src="docs/demo.gif" width="720" alt="Menu bar showing 100% on mains, then a power-cut countdown with the battery level and runtime, then power returning and the shutdown being cancelled">

## What you see

When automatic shutdown is on, the warning leads with the countdown. In log-only mode, it shows what would happen and makes clear that the Mac will stay on. A simulated power cut is always marked `TEST`.

<img src="docs/windows.png" width="720" alt="Power-cut windows with automatic shutdown on, with it off and in a simulated power cut, and the window shown when power returns">

An optional [menu bar item](docs/menu-bar.md) shows the battery level, runtime, shutdown mode and whether the UPS answers.

<img src="docs/menu-bar.png" width="720" alt="Menu bar item on mains, in a power cut, with a low UPS battery and without an answer, next to the open menu with Open UPS dashboard above the macOS NUT shutdown logo and name">

These are illustrations with the real texts and example readings. The actual windows use [swiftDialog](https://github.com/swiftDialog/swiftDialog) and the menu bar item uses [SwiftBar](https://github.com/swiftbar/SwiftBar).

If you have a web dashboard, set its URL in the [menu bar settings](docs/menu-bar.md#install-or-update)
to add **Open UPS dashboard**. The companion [nut-ups-dashboard](https://github.com/lukdz/nut-ups-dashboard)
charts battery levels and past outages. You can also link to
[nut_webgui](https://github.com/SuperioOne/nut_webgui) or another dashboard.

## Try a simulated outage

You can try the simulator without a UPS or administrator access. On an Apple
silicon Mac with [Homebrew](https://brew.sh/), run these commands as your normal
user. The preflight check verifies that macOS has `/usr/bin/timeout` and a
version of `/usr/bin/lockf` that accepts a file descriptor.

```sh
git clone https://github.com/lukdz/macos-nut-shutdown.git
cd macos-nut-shutdown
brew install nut
./test/outages
```

In about a minute, look for these three lines in the output.

```text
PASS  Preflight accepted mains and rejected battery power.
PASS  Power returned and the timer was cancelled.
PASS  Sustained outage ran the log-only action once.
```

Run `./test/log-only` to check the warning messages too. Both tests use a
simulated UPS on this Mac, a temporary configuration and a command that logs
what would happen. They leave the installed service alone.

To see the warning windows, put [swiftDialog 3.1.1](https://github.com/swiftDialog/swiftDialog/releases/tag/v3.1.1) in `~/Applications/Dialog.app` and run `./test/rehearse demo`. The two-minute demo shows the countdown, reminders and cancellation. Every title starts with `TEST:`. If the app is elsewhere, set `DIALOG` to the full path of its `Contents/MacOS/dialogcli` executable.

## Connect a real UPS

You need an existing NUT server with a dedicated `upsmon secondary` account. Use a trusted network. Keep the server and network equipment on battery power too. This client only shuts down the local Mac. It does not switch off the UPS.

1. Install the Xcode Command Line Tools (`xcode-select --install`) and NUT. The installer prefers [MacPorts](https://www.macports.org/) under `/opt/local` (`sudo port install nut`) and otherwise uses Homebrew under `/opt/homebrew` (`brew install nut`). Leave the package manager's NUT service stopped.
2. Replace `office@ups.example.net` below with the UPS name and server hostname or IPv4 address. A port is optional, as in `office@ups.example.net:3493`. Run the check from the cloned directory with mains connected.

   ```sh
   ./setup check office@ups.example.net
   ```

3. Look for `OL` (online) and `Ready.` Review the [installer](setup) before granting administrator access. It downloads and [verifies swiftDialog](docs/maintenance.md#installed-components) for the warning windows. Install with a 180-second example countdown and enter the NUT credentials when prompted. Both fields accept letters, digits, hyphens and underscores.

   ```sh
   sudo ./setup install office@ups.example.net 180
   ./setup status
   ```

   The client starts in log-only mode. The windows then show what automatic shutdown would do and say that it is off. After the countdown the window stays until power returns, and nothing shuts down.

   Sleep settings stay unchanged by default. A sleeping Mac may miss the outage. To disable automatic system sleep on AC power, append `--keep-awake` to the install command on a desktop. The display can still sleep.

4. Verify `LOG-ONLY`, the server address, a running worker, the window service and `OL`. Check the **secondary login in the server log** too. A successful status query alone does not prove that the monitor authenticated.
5. On stable mains, test the installed log-only action. This skips the countdown. NUT may broadcast a shutdown message to terminals. Look for `PASSED`, a restarted monitor and a fresh server login.

   ```sh
   sudo ./setup test-log
   ./setup status
   ```

   The test refuses armed mode. Restart the Mac at a convenient time and repeat the status and login checks before relying on startup. FileVault may require an unlock first.

## Enable automatic shutdown

**Unsaved work can be lost.** Only arm an awake desktop after verifying the connection, restart behavior and available battery runtime under load. Allow time for polling, the countdown, NUT's five-second final delay and macOS shutdown. The example countdown is not a runtime recommendation. Laptops stay log-only.

On stable mains, use `sudo ./setup countdown 90` to set the timer for the next outage (5–1800 seconds). Monitoring continues during the change. Wait until calibration, bypass and UPS alarms have cleared. The preflight check, arming, countdown changes and log-only test all require healthy mains power. Only [updates in verified log-only mode](docs/maintenance.md#update-or-remove) can proceed with a replace-battery warning.

Run each command separately.

```sh
sudo ./setup arm
sudo ./setup status
```

Check the displayed server and timer before typing `SHUT DOWN`. Confirm that status shows `ARMED`. To turn automatic shutdown off again, run **`sudo ./setup log-only`** and confirm `LOG-ONLY` with `sudo ./setup status`.

| Event | What happens when armed |
| --- | --- |
| Battery power detected | A countdown starts. Hiding the warning leaves the timer running. |
| Mains returns before commitment | The timer is cancelled. The deadline handler also checks for mains before acting. |
| No online reading at the deadline | The monitor commits to shutdown, even if the server is unreachable. Recovery during the final delay cannot cancel it. |
| Low battery, forced shutdown or lost contact while on battery | NUT can shut down early. Do not rely on the whole countdown. |
| Lost contact on normal mains power | A notice appears after a minute. The Mac stays on, including with a replace-battery alarm alone. It can miss a power cut until contact returns. |
| Lost contact during calibration (`CAL`), bypass (`BYPASS`) or output off (`OFF`) | NUT can shut down the Mac even if the last reading also showed mains (`OL`). A sustained `OFF` can trigger shutdown even with contact. |

**Before a planned UPS test**, switch to log-only and verify it. A calibration that reports battery power (`OB CAL`) starts the ordinary countdown. If the UPS enters calibration or bypass after arming, NUT’s own critical-state rules still apply.

If disarming fails, check [recovery instructions](docs/maintenance.md#recover-after-a-failed-disarm) before relying on the Mac.

The monitor runs independently of the logged-in user. A restart during an outage can start a fresh countdown. Avoid restarting or reconfiguring it on battery.

## Maintenance and test coverage

See [installation details, troubleshooting and tests](docs/maintenance.md). To remove the client on stable mains, run `sudo ./setup uninstall` from this checkout. This removes its logs and credentials too. It leaves the original packages installed.

The simulator tests cover outages and recovery. In a real outage, a Mac in
log-only mode detected the power cut and cancelled the countdown when power
returned. **Actual automatic power-off, sleep/wake and removal after a full
live install remain unverified.** Keep independent protection in place while
evaluating it.

## Participation

[lukdz](https://github.com/lukdz) maintains this project. To report a bug,
open a [GitHub issue](https://github.com/lukdz/macos-nut-shutdown/issues)
with your macOS and NUT versions, the project tag or commit, and what you
expected and observed. Remove credentials, hostnames and private addresses
from logs and screenshots. Never post `upsmon.conf` from an installed client.

[Pull requests](https://github.com/lukdz/macos-nut-shutdown/pulls) are welcome.
For behavior changes, include a test and say which [checks](docs/maintenance.md#reproduce-the-tests)
you ran. Use the simulator to reproduce outages.

## License

[MIT license](LICENSE) · NUT, swiftDialog and SwiftBar are separate dependencies under their own licenses.
