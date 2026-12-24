# The Pangea engine

This fork packs NaiveProxy as a static library, so the [Pangea VPN app](https://github.com/pangeavpn/pangeavpn-app) can link it instead of starting `naive` as a second program. Everything else is upstream's.

## What is ours

| Where | What |
| --- | --- |
| `src/pangea/capi/` | The C API (`Start`, `Stop`, `Status`, and a hook for Android's `VpnService.protect`) and the test that links it |
| `src/net/BUILD.gn`, at the end | The `pangea_naive` target |
| `src/net/socket/socket_descriptor.*` | Calls the Android hook for every socket |
| `src/buildtools/third_party/libc++/BUILD.gn` | Lets the target pack libc++ |
| `src/build/config/compiler/BUILD.gn` | No CREL without thin LTO, because GNU ld cannot read it |
| `.github/workflows/pangea-*.yml` | Our builds, and an alarm for new upstream releases |

Upstream's own workflow, `build.yml`, is left as it is and switched off in this repository (`gh workflow disable build.yml`), so it never clashes on an update.

## What a release holds

| File | For |
| --- | --- |
| `pangea-naive-x64.zip`, `pangea-naive-arm64.zip` | Windows |
| `pangea-naive-mac-x64.zip`, `pangea-naive-mac-arm64.zip` | macOS 12 and later |
| `pangea-naive-linux-x64.zip`, `pangea-naive-linux-arm64.zip` | Linux, glibc 2.31 and later. The app does not link these yet |
| `pangea-naive-android-arm64-v8a.zip` | Android 7 and later |
| `SHA256SUMS.txt` | The checksums the app pins |

## Making a release

1. Push to `master` (or an `upstream-*` branch) and wait for the "Pangea engine" run. It tests upstream's binary, packs each archive, links it with a stock compiler and starts it.
2. Tag the same commit `pangea-naive-v<Chromium version>-<n>` and push the tag. The release appears when every target has passed, with all files, or not at all.
3. In the app, set `RELEASE_TAG` and the checksums in `scripts/lib/naive-download.mjs`. If the start test needed a new system library, the app does too (`scripts/lib/naive-cgo.mjs` and `naive-cgo-darwin.mjs`).

To build one target only: `gh workflow run pangea-naive.yml -f only=android-arm64-v8a`. The app's "Build Android" workflow can take the engine from such a run (`naive_run_id`) before anything is released.

## Updating

Upstream rewrites its history with every Chromium version, so GitHub's "Sync fork" button does not work here. Use a clone made with `git clone --filter=blob:none`:

```sh
src/pangea/update.sh start    # on a conflict: fix, git add, git cherry-pick --continue
src/pangea/update.sh finish
# Shows GitHub upstream's files first. Without it the push below sends all of Chromium's.
gh api -X POST repos/pangeavpn/naiveproxy/git/refs -f ref=refs/heads/klzgrad-master -f sha=$(cat src/pangea/UPSTREAM)
git push origin HEAD          # builds and tests every target
git push origin HEAD:master   # once that has passed; no force needed
git push origin :klzgrad-master
```

Between the two steps, compare `BuildURLRequestContext` and `MySSLConfigService` in `src/net/tools/naive/naive_proxy_bin.cc` with `src/pangea/capi/pangea_naive_capi.cc`. What upstream changes there for the TLS greeting must be copied, or our traffic no longer looks like Chrome's.

A check runs every Monday and fails when upstream has a release this fork is not built on. GitHub switches timed workflows off after 60 days without a commit; switch it on again under Actions.
