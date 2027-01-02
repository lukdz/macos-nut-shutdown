# Maintaining macOS NUT Shutdown

Start with the [setup guide](../README.md). Run setup commands from the same trusted checkout. Keep the Mac on mains while changing the configuration.

## Installed components

- The [installer](../setup) copies NUT and its libraries into `/Library/UPSClient`, rewrites library paths and signs the copies locally. It checks the swiftDialog 3.1.1 disk image against a pinned SHA-256 digest and checks the app signature and developer team. Installation trusts the checkout and package files at install time.
- The system LaunchDaemon `local.ups-client` runs the [launcher](../upsmon-service). NUT keeps a root parent for its shutdown command and runs the monitoring worker under a dedicated hidden account, `_upsclient`. The generated `etc/upsmon.conf` contains a password and is readable only by root. Never post it in issues.
- The [scheduler](../upssched.conf) calls the [event handler](../ups-event) to maintain the outage state. The [window agent](../ups-window) runs in the graphical session as `local.ups-window`. It reads that state independently. Closing the window does not acknowledge the outage or postpone shutdown.
- In log-only mode the event script does not ask NUT to shut down at the deadline, because NUT would exit, restart and begin a new countdown in the same outage. It writes `LOG-ONLY` to `state/events.log` and keeps the window current until power returns. Low battery and lost contact still run the log-only command and restart the monitor.
- The worker writes events in `state/`. Only root writes the service logs and PID records. The launcher checks for an obsolete PID file from a previous boot so that reuse of the same process number does not block startup.

The event handler releases its state lock while polling the UPS. An online notification or a new outage can invalidate a pending decision. If the deadline check sees mains but the monitor missed the transition, the handler checks again after 12 seconds. On that follow-up, it requests shutdown only if the UPS reports battery power again (`OB`). NUT can still act independently on a critical condition.

## Diagnose an installation

Run `./setup status` for recent events and `sudo ./setup status` to compare the live service with its configuration. If the mode is unknown, assume shutdown is possible and protection is uncertain.

| Symptom | Check |
| --- | --- |
| No UPS answer | Verify the UPS name, host, port, local network permission and the server's access rules. |
| UPS answers but the monitor fails | Check the server log for the dedicated login. Review `/Library/UPSClient/log/upsmon.log` locally. |
| No warning window | Check the console user is logged in and run `launchctl print gui/$(id -u)/local.ups-window` in that session. |
| Installation stops | Read the first error and any rollback report. Never delete an existing account to bypass a name or ID conflict. |
| Missing library | Check package versions and installation prefix. The installer rejects unexpected dependencies. |

## Recover after a failed disarm

Run `sudo ./setup status`. Until you confirm the result, assume shutdown is possible and protection is uncertain.

When switching to log-only, the installer moves the verified startup plist to `/Library/UPSClient/etc/daemon.paused` before unloading the job. If it cannot validate the account or safely change the configuration, the stopped service stays disabled across reboots. The configuration on disk may still be armed. If the job could not be unloaded, it may still be running.

Correct the reported problem and retry `sudo ./setup log-only`. The command restores startup only after verifying the log-only configuration. Confirm `LOG-ONLY` and a running worker with `sudo ./setup status`. Do not manually reload the paused plist.

## Update or remove

To replace the warning window and the event script, pull the latest version and run `sudo ./setup update` on stable mains. It works in log-only and armed mode. The countdown, password and mode stay the same. `sudo ./setup update undo` restores the earlier scripts. The [menu bar item](menu-bar.md#install-or-update) is updated separately.

On mains (`OL`), a replace-battery warning (`RB`) alone allows update and undo only when the running monitor matches the log-only configuration. The installer prints a warning. If the UPS also reports `ALARM`, the installer checks that `ups.alarm` identifies only battery replacement and that the status is unchanged. An armed monitor, another fault or a failed reading blocks this exception. Updating does not clear the warning.

Since January 2027 the update also adds `ALARMCRITICAL 0` to `upsmon.conf` if the file does not mention it, and restarts the shutdown service once. NUT 2.8.3 and newer otherwise treats a UPS alarm followed by lost contact as a dead UPS. A worn battery and a server restart were then enough to shut a Mac down on mains. With the setting, lost contact still shuts the Mac down if it was on battery. To keep NUT's behavior, write `ALARMCRITICAL 1` instead. The installer leaves your value alone.

This setting only affects the alarm rule. [NUT 2.8.5](https://github.com/networkupstools/nut/blob/v2.8.5/clients/upsmon.c#L1499-L1542) separately treats lost contact during calibration, bypass or output off as critical. Plan maintenance in verified log-only mode.

The installed copies do not track package upgrades. To refresh the rest, rotate credentials or change the address, record the endpoint, timer and sleep preference. Keep the password in a password manager. On stable mains switch to log-only, verify the mode, then run `sudo ./setup uninstall`. This also restores the recorded AC sleep timer if the installer disabled it and you have left it disabled.

Resolve any reported cleanup failure before installing again. Install from a trusted checkout and repeat the log-only checks before arming. There is a gap in monitoring while the client is removed.

## Reproduce the tests

Use Homebrew NUT for the dummy server. Run the tests without sudo from the repository root. The [outage test](../test/outages) uses port 13598, the [window demo](../test/rehearse) uses 13493, the [log-only test](../test/log-only) uses 13611–13620, and the [installer tests](../test/setup-tests) use 13599 on loopback. Keep these ports free. The [event tests](../test/events) use stand-ins for both NUT commands to control the exact timing of cancellations and contact recovery.

```sh
./test/events
./test/outages
./test/log-only
./test/menu-tests
UPS_DIALOG_DMG="$HOME/Downloads/swiftDialog-3.1.1-5000.dmg" ./test/setup-tests
```

Download the [pinned image](https://github.com/swiftDialog/swiftDialog/releases/download/v3.1.1/swiftDialog-3.1.1-5000.dmg) before running installer tests. They use temporary directories, substitute privileged commands and replace power-off with a marker. To test MacPorts libraries, also set `UPS_TEST_MACPORTS` to an extracted arm64 `opt/local` tree.

The public beta was exercised on Apple silicon with Homebrew NUT 2.8.5 and OpenSSL 4. The earlier installer was also tested with MacPorts NUT 2.8.4, OpenSSL 3 and zlib. Other package layouts and Intel Macs are outside the tested scope.
