# Ports Monitor

A macOS desktop widget that shows which processes are listening on your dev ports and lets you stop them. Nothing runs in the background.

## Features

- Lists the port and the app or project using it, e.g. `5173 node · my-app`
- Shows CPU and memory use at the last refresh, for the processes holding the port
- Stop a process in two clicks, with **Force quit** if it ignores the request
- Watches common dev ports by default, plus the 10 ports after each one, for servers that move from 8080 to 8081
- Each widget can watch its own ports

## How it works

macOS sandboxes widgets, so they can't see or stop other processes. When you press a button, the widget launches a small helper app that scans or stops the process, updates the widget and quits about a second later.

- The list is only as fresh as your last refresh.
- Before stopping anything, the helper checks that the same process still owns the port.
- It only manages processes your user account can inspect, not root-owned ones.
- It can't be published on the App Store, because the helper has to run outside the sandbox.

## Requirements

- macOS 14 or later (tested on macOS 27.3 only)
- Xcode 16 or later (tested with 26.5)
- An Apple Development certificate; a free Apple account is enough

The certificate is required: with ad-hoc signing the widget appears, but its buttons time out.

## Build and install

1. In Xcode, open **Settings > Accounts**, add your Apple account, then choose **Manage Certificates > + > Apple Development**.

2. Find your team ID, which is the `OU` value printed by:

   ```sh
   security find-certificate -a -c "Apple Development" -p |
     awk '/BEGIN/ {c = "openssl x509 -noout -subject -startdate"} {print | c} /END/ {close(c)}'
   ```

   If it lists several certificates, use the one you just created (see `notBefore`).

3. Build, replacing `YOUR_TEAM_ID`:

   ```sh
   git clone https://github.com/pavielkolpakov/ports-monitor.git
   cd ports-monitor
   xcodebuild -project PortsMonitor.xcodeproj -scheme PortsMonitor \
     -configuration Release -derivedDataPath build \
     DEVELOPMENT_TEAM=YOUR_TEAM_ID CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build
   ```

4. Install and open it once, so macOS registers the widget:

   ```sh
   mkdir -p ~/Applications
   ditto build/Build/Products/Release/PortsMonitor.app ~/Applications/PortsMonitor.app
   open ~/Applications/PortsMonitor.app
   ```

   No window appears. The app refreshes the port list and quits.

5. Right-click the desktop, choose **Edit Widgets**, search for "Ports" and add it.

Keep the app installed, because the widget depends on it.

## Choosing ports

Right-click the widget and choose **Edit "Ports"**. Enter ports separated by commas, or leave the field empty to show all of them. Turn off **Also watch the next 10 ports** to watch exact ports only.

| Default port | Commonly used by |
|---|---|
| 3000 | React, Next.js, Rails, Axum |
| 4173, 5173 | Vite |
| 4200 | Angular |
| 4567, 9292 | Sinatra, Rack |
| 5000 | Flask (also macOS AirPlay Receiver) |
| 5037, 5554 | Android adb, emulator |
| 8000 | FastAPI, Django, Rocket |
| 8080 | Spring, Tomcat, Actix, webpack |

## License

[MIT](LICENSE)
