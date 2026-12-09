# Trading

MotiveWave, and the tools to write your own studies for it. It sits behind
`modules.trading.enable`, which `hosts/zenbook-duo` turns on.

## What it installs

- **MotiveWave 7.1.6**: the charting and trading platform. It comes from
  MotiveWave's own Linux `.deb`, unpacked into the Nix store with its bundled
  Java 27, so `make home` installs it and no root step is needed. It shows in
  the app grid as MotiveWave.
- **`mw-studies`**: makes, builds and loads your own studies, with JDK 25. That
  JDK is only used by this command and is not on your PATH.
- **`~/MotiveWave Extensions`**: the folder MotiveWave loads studies from:
  loose classes in `dev/`, jars in `lib/`.

MotiveWave keeps your settings and workspaces in `~/.motivewave`. Display
scaling, memory and extra Java options go in `~/.motivewave/startup.ini`, for
example `SCALE=200%` or `MAX_HEAP=4G`.

## Write a study

1. Run `mw-studies init`. It makes a project in `~/p/motivewave-studies`, with
   a starter study, `src/studies/PriceChannel.java`. The first run also downloads
   the SDK into `~/.local/share/motivewave-sdk`.
2. Run `cd ~/p/motivewave-studies`.
3. Run `mw-studies build`.
4. In MotiveWave, add it to a chart from the Study menu, under **My Studies**.
5. Edit the code and run `mw-studies build` again. MotiveWave reloads it while
   it runs.

To share a study or keep a finished one, run `mw-studies jar`. It packs the
project into one `.jar` in `~/MotiveWave Extensions/lib`. Keep each study in
`dev/` or in a jar, not both, or MotiveWave loads it twice.

The project opens in VS Code with the Java extension: `.vscode/settings.json`
points it at the SDK and the JDK. The menu text lives in
`src/studies/nls/strings.properties`.

- SDK reference: [Javadoc](https://www.motivewave.com/sdk/javadoc/index.html),
  also saved offline in `~/.local/share/motivewave-sdk/sdk_api_doc.zip`
- [SDK page](https://www.motivewave.com/sdk.htm), with MotiveWave's sample
  studies and strategies

## Why the SDK is downloaded

The `mwave_sdk.jar` inside the app is stripped down for running studies. Its
`Enums` type lists no nested types, so `javac` stops on `Enums.BarInput`,
MotiveWave's own samples included. The jar in MotiveWave's sample project is
the full one, and `mw-studies` checks for `Enums$BarInput` before keeping it.
It is not pinned in Nix: its download link has no version, so a new upload
would fail the hash and stop `make home`. Run `mw-studies sdk update` to get a
newer one.

## Update MotiveWave

1. Copy the Linux link from [motivewave.com/download.htm](https://www.motivewave.com/download.htm).
   It redirects to `downloads.motivewave.com/builds/<build>/motivewave_<version>_amd64.deb`.
2. Run `nix-prefetch-url <that .deb link>`.
3. In `default.nix`, set `build`, `version` and the hash, then run `make home`.
