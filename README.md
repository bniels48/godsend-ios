# GODsend for iOS

A companion app for [GODsend 360 Web Extended](https://github.com/bniels48/godsend-360-web-extended).
It shows your GODsend server's web console full screen on an iPhone or iPad.

It holds no games and downloads nothing on its own. Everything it shows comes
from your own GODsend server.

## Features

- Asks for your server address once (`10.0.0.56`, `10.0.0.56:8080` or a full URL)
- Change the address later in the app's menu or in the iOS Settings app, under GODsend
- Pull down anywhere to reload
- No accidental zooming when you tap a text field
- Two-finger long press for a menu: reload, go to the start page, change server
- A clear screen when the server can't be reached, with Try again and Change server
- Native dialogs for the console's confirm and rename prompts
- Downloads (saves, logs) open the share sheet
- Links to other sites open in Safari

## Install

### AltStore or SideStore

GODsend is available in [bniels48's IPA Stash](https://github.com/bniels48/ipa-stash),
one source for all of my iOS apps. Add it, then install GODsend from it.
Updates show up there too.

```
https://raw.githubusercontent.com/bniels48/ipa-stash/main/apps.json
```

### Anything else

Releases ship as an **unsigned IPA**. Sign and install it with the tool you
already use (Sideloadly, AltStore, SideStore, TrollStore and so on). Signing,
push notifications and any other entitlements are up to your signing method.

The app talks plain http to your server, so it works on your home network.
Away from home, connect to your home network's VPN first. The GODsend server
has no login of its own: keep it off the open internet.

## Requirements

- iOS or iPadOS 16 or newer
- A GODsend 360 Web Extended server

## Building

Needs Xcode 26 with the iOS platform installed.

```sh
xcodebuild -project GODsend.xcodeproj -scheme GODsend -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/device \
  CODE_SIGNING_ALLOWED=NO build
mkdir -p dist/Payload
cp -R build/device/Build/Products/Release-iphoneos/GODsend.app dist/Payload/
(cd dist && zip -qry GODsend-unsigned.ipa Payload && rm -rf Payload)
```

To try it in the simulator, build with `-sdk iphonesimulator` and
`-destination 'generic/platform=iOS Simulator'`.

## License

MIT. See [LICENSE](LICENSE).
