# Marketplace and PlayOS Store

The PlayOS Store is **API-first**: `https://store.playos.dev` serves the signed catalog,
package downloads, icons and publisher APIs. Players can browse/download from `playos-shell`
on the device **or** from the PlayOS-themed web storefront at `https://store.playos.dev`
(S133: signed-out front page, signed catalog browse, app detail and `.gpk` download; sign-in
uses the playos.dev/PlayOSUniverse session). Publishers use the CLI (`playos publish`), the
signed-in publisher onboarding page at `https://auth.playos.dev/publisher` (S126), or the
HTTP API directly.

Normative docs live in the workspace:

- `$PLAYOS_WORKSPACE/playos-spec/src/marketplace.md` — marketplace contract, API, storage
  and trust model
- `$PLAYOS_WORKSPACE/playos-spec/src/store-client.md` — `playos_store.h` API, cache, shell
  Store screens, errors
- `$PLAYOS_WORKSPACE/playos-marketplace/docs/selfhost.md` and `vps-deploy.md` — hosted
  service, publishing flow, operator setup
- `$PLAYOS_WORKSPACE/playos-tools/docs/packaging.md` — `.gpk` format, `pkg`/`store`/`publish`
- `$PLAYOS_WORKSPACE/playos-spec/src/sprints/Sprint-{24,117,118,119,121,126,132,133}.md` — delivery
  history and current follow-up

## Hosted endpoints

| Endpoint | Meaning |
|---|---|
| `GET /api/v1/marketplace/store` | store id/name, base64 store public key, fingerprint, catalog URL |
| `GET /api/v1/marketplace/catalog.json` | canonical, store-key-signed `catalog-v1` (items include `url`, `sha256`, `size`, `name`, `description`, optional `icon_url`) |
| `GET /api/v1/marketplace/apps/<app_id>` | public app detail |
| `GET/HEAD /packages/<app_id>/<version>/<app_id>-<version>.gpk` | package download (range/ETag) |
| `GET/HEAD /packages/<app_id>/<version>/icon.png` | package icon extracted from `manifest.icon` |
| `POST /api/v1/marketplace/packages` | publisher upload (multipart `.gpk`, bearer token) |
| `POST /api/v1/marketplace/packages/<app_id>/<version>/publish` / `unpublish` | publisher/admin status change; re-signs catalog |
| `GET /api/v1/marketplace/packages[?status=]`, `.../<app_id>/<version>` | publisher's own packages / admin sees all |
| `GET /api/v1/marketplace/catalog.json?channel=<dev\|beta\|prod>` | signed channel catalog (official catalog = prod only; `?channel=` for dev/beta) |
| `PUT /api/v1/marketplace/packages/<app_id>/<version>/metadata` | release notes (≤4000 B) + categories (≤8) |
| `GET /api/v1/marketplace/packages/<app_id>/<version>/channels` | channel memberships |
| `POST /api/v1/marketplace/packages/<app_id>/<version>/channels/<channel>/publish` / `unpublish` | per-channel promotion/demotion (re-signs catalogs) |
| `GET /api/v1/marketplace/admin/audit` | admin audit trail (publish/unpublish/channel/metadata) |
| `GET/POST /api/v1/publisher/application` · `POST /api/v1/publisher/applications` | signed-in player's publisher application (accountd; BFF proxies `/publisher/api/*`) |
| `GET /api/v1/publisher/applications`, `POST .../<id>/approve` / `reject` | admin review; approve grants the `publisher` realm role and writes `publisher_application_events` |

The official store public key is
`iowa/PpxkcHy9mxvqGNwrDw4ca5Wix7wTx24vnLsyqo=` (fingerprint
`5117d76edb50b0395a75f6dd681603e644af9a302302a5e140362adf9bf261fe`). Verify a downloaded
catalog with `playos store verify <dir> --key <public-key-file>`.

## Who can publish

Publishing requires a valid Keycloak access token from realm `playos` that:

1. carries realm role **`publisher`** or **`admin`** (`admin` implies publisher), and
2. comes from an allowed client (`azp`/`aud` in `PLAYOS_MARKETPLACE_CLIENTS`, default
   `playos-web,playos-publisher`).

Current paths:

- **Machine/CLI publishing:** the confidential Keycloak service-account client
  `playos-publisher` (`serviceAccountsEnabled`, `client_credentials`; its secret is
  `PUBLISHER_CLIENT_SECRET` in the VPS `/opt/playos-cloud/identity/.env`, never printed or
  committed). It carries only the `publisher` realm role. This is how the official Store
  packages are published. A fresh workstation does not have this secret; obtain it through
  the operator's documented flow (`vps-deploy.md` §6) or keep it on the publishing machine.
- **Human publisher (S126):** normal Sign Up creates a **`player`** account. To become a
  publisher, sign in and open `https://auth.playos.dev/publisher` (BFF page; same-origin
  `/publisher/api/*`) and submit an application (publisher name, optional website, reason) —
  or `POST /api/v1/publisher/applications` with the access token. An admin approves it
  (`POST /api/v1/publisher/applications/<id>/approve`), which grants the `publisher` realm
  role and records an audit row. The user then signs in with
  `playos auth login [--issuer https://auth.playos.dev] [--store https://store.playos.dev]`
  (device grant via the public `playos-cli` client; token cached at
  `$XDG_CONFIG_HOME/playos/auth.json` or `~/.config/playos/auth.json`, 0600 in a 0700 dir;
  `playos auth status` / `playos auth logout` to revoke) and publishes with the CLI.
- **Admin:** a realm `admin` can upload/publish/unpublish any package and list all
  packages; a publisher can only manage packages they uploaded (`publisher_id` = token
  `sub`).

Even with a valid token, the uploaded `.gpk` must verify against one of the store's allowed
package-signing keys (`PLAYOS_MARKETPLACE_ALLOWED_PUBKEYS`; the current alpha default is the
PlayOS dev platform key `playos-refdistro/keys/dev/manifest-key.sec`). Per-publisher key
onboarding is future ADR work; production key ceremony is not set up. Never expose the dev
key as a production trust root.

Getting a test/publishing token (external workstation, documented in `vps-deploy.md` §6):

```sh
PUBLISHER_CLIENT_SECRET=$(ssh -o BatchMode=yes root@<vps-host> \
  "grep '^PUBLISHER_CLIENT_SECRET=' /opt/playos-cloud/identity/.env | cut -d= -f2-")
TOKEN=$(curl -sS -d grant_type=client_credentials -d client_id=playos-publisher \
  --data-urlencode client_secret="$PUBLISHER_CLIENT_SECRET" \
  https://auth.playos.dev/realms/playos/protocol/openid-connect/token \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')
```

Never echo, log, or commit `PUBLISHER_CLIENT_SECRET` or `TOKEN`.

## Build, package and publish a game

Manifest requirements relevant to the Store:

- `id` is a unique safe id (`[A-Za-z0-9][A-Za-z0-9._-]{0,63}`); it becomes `/data/games/<id>`.
- `version` is immutable per `(id, version)` in the hosted store. Bump it for every update
  (for example `1.0.0` → `1.0.1`).
- `executable` must exist in the package (`bin/game` for SDK projects).
- `icon` must point at a square PNG in the package (normally `assets/icon.png`, 64×64 is
  the sample convention). The marketplace extracts it on upload, serves `icon.png`, and puts
  `icon_url` into the signed catalog. Without it the Store uses a fallback icon.

The SDK device build writes `bin/game` under its build directory. Package from a **clean
staging directory** so build trees are not collected into the `.gpk`:

```sh
export PLAYOS_WORKSPACE="${PLAYOS_WORKSPACE:-$HOME/playos}"
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"
P="$PLAYOS_SDK/bin/playos"

# 1. Build for device (musl) and stage the installable files (no build-* dirs)
"$PLAYOS_SDK/scripts/build-device.sh" "$PROJECT" /tmp/build-device
mkdir -p /tmp/stage/my-game/bin /tmp/stage/my-game/assets
cp "$PROJECT/manifest.json" /tmp/stage/my-game/
cp -a "$PROJECT/assets/." /tmp/stage/my-game/assets/    # include icon.png + game assets
[ -d "$PROJECT/resources" ] && cp -a "$PROJECT/resources" /tmp/stage/my-game/
cp /tmp/build-device/bin/game /tmp/stage/my-game/bin/game
chmod 755 /tmp/stage/my-game/bin/game

# 2. Package and verify (dev key is the current alpha allowed key)
"$P" pkg package /tmp/stage/my-game /tmp/my-game.gpk \
  --key "$PLAYOS_WORKSPACE/playos-refdistro/keys/dev/manifest-key.sec" --json
"$P" pkg verify /tmp/my-game.gpk

# 3. Optional signed delta for the previous version (or let publish do it)
"$P" pkg delta --from /tmp/my-game-1.0.0.gpk --to /tmp/my-game.gpk \
  -o /tmp/my-game-1.0.0-to-1.0.1.gpd --json
"$P" pkg verify-delta /tmp/my-game-1.0.0-to-1.0.1.gpd --json

# 4. Publish to the hosted store (draft upload + publish unless --no-publish)
PLAYOS_MARKETPLACE_TOKEN="$TOKEN" \
  "$P" publish --store https://store.playos.dev /tmp/my-game.gpk --json

# or with the cached `playos auth login` session (token auto-resolved):
"$P" publish --store https://store.playos.dev --channel beta \
  --release-notes-file notes.txt --category arcade --json /tmp/my-game.gpk
```

`--channel` is repeatable and defaults to `prod`; the official catalog
(`/api/v1/marketplace/catalog.json`) is prod-only, while dev/beta packages are served by
`?channel=dev|beta`. `--release-notes-file` (≤4000 bytes) and `--category` (≤8 slugs) are
stored as metadata and returned by the publish result; per-channel demotion is
`POST .../channels/<channel>/unpublish`.

**Cloud definitions after publish (S136):** the SDK validates `leaderboards`/`achievements`
at package time (required `min`/`max`, `points`/`target`), but the server only accepts
submissions for definitions it has imported. After publishing a version that declares
them, the operator runs `playos-cloud/identity/scripts/sync-cloud-defs.sh` on the identity
host (see the [cloud reference](cloud.md) §4) — until then leaderboard/achievement calls
return `404 unknown_title` and fall back offline while cloud saves work. Cloud saves need
no provisioning.

`playos publish` automatically generates and uploads signed `.gpd` deltas
against previous published versions (`--delta-from old.gpk`, `--no-delta`,
`--delta-key`). Deltas are listed in the separate store-signed `deltas.json`
(`store-deltas-v1`) sibling of `catalog.json`; `catalog-v1`/GPK1 are unchanged
and old devices keep downloading full `.gpk` packages. On-device
`playos-store-worker update` uses a matching delta when possible and
transparently falls back to the full `.gpk` on any base/delta failure.

The result prints `app_id`, `version`, `sha256`, `size`, `status`, `catalog_url`,
`filename` and `download_url`. A different `.gpk` for the same `(app_id, version)` returns
`package_conflict`; same bytes are idempotent. `--no-publish` leaves a draft; a subsequent
`POST .../publish` (or `playos publish` without `--no-publish`) makes it visible in the
catalog. Unpublish removes the catalog entry while retaining the stored blob.

## Device Store client and Shell UI

- `$PLAYOS_WORKSPACE/playos-platform-api/include/playos/playos_store.h` (libplayos 0.12.0,
  `PLAYOS_API_VERSION 1`) exposes `playos_store_list_sources/add_source/remove_source`,
  `playos_store_list_items`, `playos_store_icon_path`, `refresh_catalog`, `install`,
  `update`, `uninstall`, `poll`.
  Trusted/shell only; games get `-EACCES`. Never read `/data/stores/*` or
  `/data/config/stores.json` from the shell directly — use the API.
- `playos-store-worker` (built from `$PLAYOS_WORKSPACE/playos-marketplace/worker/`) is one
  request per process: `refresh-catalog`, `install`, `update`, `uninstall`. It owns HTTPS
  downloads, catalog signature verification (`libplayos-verify`), package verification,
  entitlement HMAC records (`/data/entitlements`), atomic `/data/games/<id>` swaps with
  rollback, bounded catalog-icon caching on explicit `refresh-catalog`
  (`/data/stores/<store_id>/icons/<app_id>/<version>.png`, root-only, pruned; failures
  never fail the refresh), and logs `/data/log/store-worker.log` (bounded).
- Verified catalog cache: `/data/stores/<store_id>/catalog.json` (root-only `0700` dir,
  file `0600`). `list_items` derives `installed`/`installed_version` from
  `/data/games/<app_id>/manifest.json` and collapses multiple catalog versions to the
  highest version per app. `-ENOENT` means no catalog cache yet (trigger refresh).
  `playos_store_icon_path()` returns the cached icon path or `-ENOENT` without creating
  dirs or fetching; the shell never builds `/data/stores` paths itself.
- `playos-shell` Store screens (Sprint 119): `SCREEN_STORE` (catalog), `SCREEN_STORE_DETAIL`
  (Download & Install / Update / Play / View Downloads / Retry, Uninstall confirm),
  `SCREEN_STORE_SOURCES` (list/select+refresh/add via OSK/remove), `SCREEN_STORE_DOWNLOADS`
  (shared persisted queue). Navigation: Home → Store tile → A detail, X downloads, Y
  sources, B Home; Store Detail A primary action, X Uninstall, B Store; Sources A
  select+refresh, X Add Store, Y Remove, B Store; Downloads A/Right actions, X clear
  completed, B origin.
- Shared queue: `/data/config/downloads.json` is device-global, versioned, atomic with
  `.bak`/quarantine recovery; `SHELL_DOWNLOAD_QUEUED` + `source`/`action`/`version` fields
  (queued serialized compatibly as PAUSED + `step:"queued"`). One active worker request;
  queued items auto-start when it completes. System update items keep
  Pause/Resume/Stop/Remove; game items: active/queued no Pause/Stop (no cancel API),
  paused/failed/stopped Retry/Remove, queued/completed Remove. Completed installs refresh
  the Library.
- Debug routes for UI work: `store`, `store-detail`, `store-sources`, `store-downloads`
  (via `/data/config/shell-debug-screen` or `PLAYOS_DEBUG_SCREEN`). Dev-only mock fixtures
  are selected only when `PLAYOS_STORE_MOCK=1` and `/etc/playos/devd.enable` exist;
  production uses the real API. Store tests live in `playos-shell` (`store_model`,
  `downloads`, `shell_state`, `library_model`, `screen_wiring`), plus
  `playos-marketplace` `test-worker`, `playos-platform-api` `test_store` and
  `playos-runtime` `test-verify`.
- **Uninstall an installed app:** on the device open **Home → Store**, select the installed
  game (badge `INSTALLED` or `UPDATE`), press **A** for Store Detail, press **X Uninstall**,
  confirm with **A**. Saves/cache are kept. The Library's Game Detail screen has no
  uninstall action. Store-installed updates use **A Update** in Store Detail.

## Catalog icons (Sprint 121 implemented)

Catalog items carry `icon_url` and the marketplace serves each package's
`assets/icon.png`; `PlayOSStoreItem.icon_url` is populated by libplayos. The store worker
caches validated PNG/JPEG icons (16–1024 px, ≤2 MiB, root-only atomic writes, pruned on
refresh, failures skipped without failing the catalog) under
`/data/stores/<store_id>/icons/<app_id>/<version>.png` on explicit `refresh-catalog`
(install/update stay catalog-only). `playos_store_icon_path()` (libplayos 0.9.0) returns
the cached path. Shell Store rows (56u) and Store Detail (132u) render cached Store icon →
installed Library icon → Lucide `package`/`store` fallback, with a bounded texture cache
invalidated on refresh/version/reset. Always include `manifest.icon` (64×64 or larger
square PNG) in every package; `sdk-reference` 1.0.1 is the icon-complete reference. **Status/evidence (2026-12-28):**
S121 implemented and validated on Ally dev 0.3.50 — official catalog 26/26 items carry
`icon_url`; worker cached 23 valid icons, rejected three legacy 1×1 `s24-devtest`
placeholders fail-open, and the shell rendered distinct list/detail icons, missing→Lucide
and installed→Library fallbacks, plus reboot/offline persistence with no UI stalls.

## Safety and operations

- Publishing is outward-facing and permanent for a version in public catalog terms; confirm
  the package id/version/contents before running `publish`.
- Never publish/commit production secrets, tokens, `store.key.sec`, publisher keys, Wi-Fi
  credentials or personal data.
- `marketplaced` verifies package structure/signature/Merkle and canonical manifest before
  accepting; tampered/corrupt packages fail with stable error codes (`invalid_signature`,
  `manifest_mismatch`, `hash_mismatch`, `bad_merkle`, `arch_mismatch`, ...).
- Operator/VPS deployment, backups, Keycloak and hardening are documented in
  `playos-cloud/docs/` and `playos-marketplace/docs/vps-deploy.md`; do not modify the VPS
  or Keycloak without explicit authorization.
