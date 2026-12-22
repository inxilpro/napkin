# Napkin

A native macOS app written in [Blood](https://blood-lang.org). For now it opens one empty window.

## Build and run

Install Blood (Apple silicon, macOS 15+, Xcode command line tools):

```sh
curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh
sh install.sh --version 0.0.19   # the `toolchain` pinned in package.blood
export PATH="$HOME/.blood/bin:$PATH"
```

Then:

```sh
blood run                       # build and run the bare binary (no updater)
scripts/build-app.sh            # build/Napkin.app, ad hoc signed, Sparkle embedded
open build/Napkin.app
```

## Releases and updates

Pushing a `vX.Y.Z` tag builds, signs, notarizes, and publishes the app to GitHub Releases, and
installed copies update themselves through Sparkle. See
[Documentation/RELEASING.md](Documentation/RELEASING.md) for setup and the required secrets.
