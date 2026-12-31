# PlayOSUniverse cloud services in games

Last verified: 2026-12-31 against `libplayos` 0.12.0 (`PLAYOS_API_VERSION 1`, minor 12),
`playos-platform-api` `c151656`, `playos-cloud` `1c627a2`, `playos-tools` `1c76d1e`.
Authoritative docs: `$PLAYOS_WORKSPACE/playos-tools/docs/cloud-services.md`
(`playos_cloud.h`/`playos_account.h` headers are in
`$PLAYOS_WORKSPACE/playos-platform-api/include/playos/`), contract in
`$PLAYOS_WORKSPACE/playos-spec/src/cloud-services.md`, server runbooks in
`$PLAYOS_WORKSPACE/playos-cloud/docs/cloud-services-selfhost.md` and
`identity-vps-deploy.md` §8d/§8e.

Use this reference when a game needs **leaderboards, achievements/trophies or cloud save
slots**. Everything is local-first: calls record local state first and sync when an
account is linked and the network is up.

## 1. How it works

- The game only calls `playos_cloud.h` functions (included by `<playos/playos.h>`). Games
  never see tokens, credentials, `/data/config` or the cloud URL.
- The trusted `playos-account` daemon holds the profile's sealed refresh token, derives
  the game title from the launcher binding, requests short-lived service tickets
  (`aud` = `leaderboards`, `achievements` or `saves`) and hands over the ticket + base URL
  on `PLAYOS_ACCOUNT_FD`.
- A profile must be **linked to a PlayOSUniverse account** for online calls. Linking is
  user/shell work: Home → Account (device code or email/password). Games cannot link
  (the link APIs are trusted-shell only over `/run/playos/account.sock`).
- Offline or unlinked: every call returns `0` with `"offline":true` (and `"pending":true`
  where a queue exists) so the game keeps working; the next online call syncs pending
  data.
- On device the sandbox can resolve DNS: `/etc/resolv.conf` is a symlink to
  `/run/resolv.conf`, which `playos-init` now allows read-only (S134 `f20d296`). If a game
  gets DNS errors inside the sandbox, that rule is the first thing to check.

## 2. Manifest declarations (required fields, S136)

Cloud saves need **no** manifest field. Leaderboards/achievements are declared in
`manifest.json` and validated by `playos validate` / `playos pkg package`
(`invalid_cloud` errors):

- `leaderboards`: up to 32 items. Required: `id`, `name`, `score_type`
  (`integer|decimal|duration_ms`), `order` (`higher|lower`), **`min`**, **`max`**.
  Optional: `description`, `unit` (≤16 chars), `visibility` (`public|private`).
- `achievements`: up to 128 items. Required: `id`, `name`, `description`, **`points`**
  (integer 0..1000), **`target`** (finite > 0). Optional: `icon` (relative asset path),
  `hidden`.
- IDs are immutable slugs `[a-z0-9._-]{1,64}`, unique per title. `target` is the progress
  bound; `target: 1` is the unlock-once convention.

```json
{
  "leaderboards": [
    { "id": "high", "name": "High score", "description": "Best run score",
      "score_type": "integer", "order": "higher", "min": 0, "max": 1000000,
      "unit": "pts", "visibility": "public" }
  ],
  "achievements": [
    { "id": "first-run", "name": "First run", "description": "Finish a run",
      "points": 10, "target": 1 },
    { "id": "score-100", "name": "Century", "description": "Reach 100 points",
      "points": 25, "target": 100 }
  ]
}
```

The server defaults an omitted achievement `points` to 0 and `target` to 1 for legacy
published manifests; there is no default for leaderboard `min`/`max` (the validator/schema
require them, so `playos pkg package` fails first).

## 3. API cheat sheet

### Leaderboards and achievements (`playos_cloud.h`)

| Call | Purpose | Notes |
|---|---|---|
| `playos_cloud_supported()` | 1 when a cloud/account transport exists | gate the UI on it |
| `playos_leaderboard_submit(board, score, &json, &len)` | submit a score (best-only) | order/min/max come from the manifest; retries/syncs pending best; offline JSON `{"improved":…,"personal_best":…,"pending":true,"offline":true}` |
| `playos_leaderboard_get(board, limit, around_me, &json, &len)` | top-N / around-me | `limit` 1..100; falls back to local cache |
| `playos_achievement_unlock(id)` | unlock once (idempotent) | returns 0; local-first |
| `playos_achievement_progress(id, value)` | advance progress | monotonic high-water mark clamped to `[0, target]` |
| `playos_achievement_list(&json, &len)` | definitions + this account's state | online when possible, else cache |
| `playos_cloud_service_ticket(profile, service, title, …)` / `playos_cloud_shell_get(...)` | trusted shell only | games get `-EACCES` |

Server JSON shapes (online): submit →
`{"improved":true,"personal_best":1234,"rank":1,"achieved_at":"…"}`; get →
`{"board":{…},"entries":[{"rank","account_id","display_name","score","achieved_at","is_me"}],"me":{…}|null,"total":N}`;
achievements list →
`{"achievements":[{"id","name","description","icon","hidden","points","target","unlocked","unlocked_at","progress"}]}`.
Rate-limited writes return `-EAGAIN`; wrong tickets `-EACCES`; unknown definitions
`-ENOENT` (online) or the offline fallback.

### Cloud saves (`playos_cloud_save_*`, libplayos 0.12.0)

```c
#include <playos/playos.h>

char *out = NULL; size_t len = 0;
int rc = playos_cloud_save_upload("autosave", data, data_len, &out, &len);
/* 0: {"slot":"autosave","status":"synced"|"queued",...} — free(out)
   -EEXIST: stale base_version conflict (out holds the server copy; local payload kept) */
if (rc == 0 && out) { /* inspect JSON */ free(out); }

if (playos_cloud_save_download("autosave", &out, &len) == 0) { /* metadata + payload_base64 */ free(out); }

playos_cloud_save_list("auto", &out, &len);   /* server merged with local flags */
playos_cloud_save_sync(&out, &len);           /* flush queued uploads + tombstones */
playos_cloud_save_delete("autosave");         /* tombstone offline; 0 or -EEXIST */
```

- Macros: `PLAYOS_CLOUD_SAVE_SLOT_MAX` 64, `PLAYOS_CLOUD_SAVE_MAX_BYTES` (4 MiB),
  `PLAYOS_CLOUD_SAVE_MAX_SLOTS` (32), `PLAYOS_CLOUD_SAVE_SERVICE` `"saves"`.
- Slot names/prefixes match `^[a-z0-9][a-z0-9._-]{0,63}$`. `list` JSON:
  `{"title","offline","count","slots":[{"slot","version","sha256","size","updated_at","local","pending","conflict"}]}`.
  `download` JSON: metadata + `payload_base64` (+ `previous_local_base64` when a dirty
  local copy was preserved). `sync` JSON: `{"synced","conflicts","pending","offline"}`.
- **Conflict rule:** every upload/delete is against the slot's known `base_version`. A
  stale base returns `-EEXIST` and **never overwrites the server**. The local payload is
  preserved (`conflicts/<slot>.local.bin`, download returns `previous_local_base64`).
  Merge, then upload against the new version; `sync` records conflicts and does not
  auto-retry them.
- Local state: `<saves_path>/.playos/cloud/saves/{index.json,<slot>.bin,conflicts/…}`;
  leaderboards/achievements at `<saves_path>/.playos/cloud/{leaderboards,achievements}.json`.
  Recovery after a crash/partial write is in `sv_index_load` (S134): orphan `.bin` and
  mismatched index entries become pending again without losing bytes.

## 4. Provisioning definitions on the server (important)

Leaderboards and achievements only work online when the **definitions are registered**
on the server for `(tenant, title)`. The official deployment imports them from the
**published** catalog manifest:

- After publishing a game that declares `leaderboards`/`achievements`, the operator runs
  on the identity host (`/opt/playos-cloud/identity`):
  `./scripts/sync-cloud-defs.sh` (`--dry-run` to plan, `--app <app-id>` for one title,
  `--tenant` default `playos`). It reads the latest published version per app from
  `playos_marketplace.packages` and calls `leaderboardd`/`achievementd import-def` in a
  throwaway container. Re-running is an idempotent upsert per title; changing
  `score_type`/`order`/`min`/`max` on an existing board id fails (pick a new id).
- **Until then** the service answers `404 unknown_title`; libplayos falls back to local
  state (`"offline":true`) while cloud saves still go online. That is the normal state
  for a brand-new published game until the reconcile runs.
- Self-hosters / manual import (file must be mounted; the service entrypoint is the
  daemon binary, so `import-def` is the first argument after the service name):

  ```sh
  docker compose --env-file versions.lock --env-file .env run --rm --no-deps -T \
    -v "$PWD/manifest.json:/tmp/playos-manifest.json:ro" leaderboardd \
    import-def --tenant playos --title com.example.game --manifest /tmp/playos-manifest.json
  # same with achievementd for achievements
  ```
- Cloud saves need no provisioning (`savesd` + `playos_saves` only; DB created with
  `./scripts/init-cloud-db.sh saves`).

## 5. Limits and timeouts

- Saves: 4 MiB/slot, 32 slots/game/profile locally; server defaults 4 MiB/slot, 32 slots,
  64 MiB per account+title (`PLAYOS_SAVES_MAX_BYTES`/`_MAX_SLOTS`/`_MAX_TOTAL_BYTES` in
  `identity/.env`, hard caps 16 MiB/slot and 128 slots); saves upload rate limit 120/min
  per account.
- Leaderboards: 32 boards/title; scores must be finite and inside `[min, max]`; metadata
  ≤ 1024 B; write rate limit 120/min per account.
- Achievements: 128/title; progress monotonic in `[0, target]`; unlocks are never deleted.
- HTTP bounds in libplayos: write ≤ 10 s, read ≤ 10 s (connect 2 s) — S136 aligned the
  leaderboard/achievement timeouts with the saves client.

## 6. Build, run and test the reference sample

`$PLAYOS_WORKSPACE/playos-samples/cloud-demo` (1.0.2) is the complete example: leaderboard
submit/get, achievement progress/unlock/list, and save upload/list/download/sync/delete,
printing each result.

```sh
export PLAYOS_SDK="$PLAYOS_WORKSPACE/playos-tools/sdk"

# device (musl) and desktop (glibc) builds of the sample
"$PLAYOS_SDK/scripts/build-device.sh"  "$PLAYOS_WORKSPACE/playos-samples/cloud-demo" /tmp/cd-device
"$PLAYOS_SDK/scripts/build-desktop.sh" "$PLAYOS_WORKSPACE/playos-samples/cloud-demo" /tmp/cd-desktop
```

- **Desktop profile is offline-only** (no real account transport): set
  `PLAYOS_GAME_ID=com.your.game` and a writable `XDG_DATA_HOME`; you get the local-first
  path (`"offline":true`/`"pending":true`, queued saves, local list/download/sync).
- **On the Ally** (dev image): deploy with `playos deploy <project> --host <ally-ip>`,
  launch from the shell or `playos-dev games launch <game-id>`, read
  `/data/log/game-<game-id>-stderr.log`. For test data use an **unlinked test profile**
  (or a temporary test account linked to it) — never the linked personal profile; clean up
  the test saves/rows and unlink afterwards.
- What good online output looks like (`cloud-demo`):
  - `save upload autosave: {"slot":"autosave","status":"synced",…,"version":1,"offline":false}`
  - `save list auto*: {"title":…,"offline":false,"count":1,…}`
  - `save sync: {"synced":0,"conflicts":0,"pending":0,"offline":false}`
  - `submit high 100: {"improved":true,"personal_best":100,"rank":1,"achieved_at":"…"}`
  - `get high: {"entries":[…,"is_me":true],"me":{"rank":1,"score":100,…},"total":1}`
  - `achievements: {"achievements":[{"id":"first-run",…,"unlocked":true,"unlocked_at":"…"}]}`
  - offline: `"status":"queued",…"pending":true,"offline":true` and `"offline":true`
    leaderboard/achievement JSON.

## 7. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Everything `"offline":true` on a linked profile | network/DNS or no account transport; check the account link state in Home → Account and that the game was launched by the PlayOS launcher (it sets the title binding) |
| Saves online (`"offline":false`) but leaderboards/achievements offline | definitions not provisioned for the title (`404 unknown_title`) — run the catalog reconcile / `import-def` (section 4) |
| `-ENOTSUP` | no account transport (unlinked profile), desktop profile, or no saves path/title available |
| `-EEXIST` on save upload/delete | stale `base_version` conflict; download (merge) and re-upload against the new version; local copy is kept in `conflicts/<slot>.local.bin` |
| `-EFBIG` / `-ENOSPC` | payload > 4 MiB / more than 32 slots / disk full |
| `-EAGAIN` | server write rate limit (120/min per account) |
| `-EACCES` | rejected ticket — wrong/missing link, or a game calling shell-only functions |
| Pending data never syncs | call `playos_cloud_save_sync()` (saves) / re-submit (leaderboards); an unlinked profile keeps everything locally |
| Local state missing | first call creates `<saves_path>/.playos/cloud/…`; on device the launcher sets `PLAYOS_PROFILE_ID`/`PLAYOS_SAVE_PATH` |

## 8. Server-side quick reference (operator / self-host)

- Endpoints under the universe origin (`https://auth.playos.dev`):
  `/api/v1/leaderboards/{title}`, `…/{title}/{board}` (`?limit&around`),
  `POST …/{title}/{board}/scores`; `/api/v1/achievements/{title}`,
  `POST …/{title}/{id}/unlock|progress`; `/api/v1/saves/{title}[/{slot}]`
  (`PUT`/`GET`/`DELETE`). Tickets are scoped `aud` = `leaderboards` / `achievements` /
  `saves` and must match the `{title}` path.
- Databases: `playos_leaderboards` (`leaderboard_defs`, `leaderboard_entries`),
  `playos_achievements` (`achievement_defs`, `achievement_progress`,
  `achievement_unlocks`), `playos_saves` (`save_slots`).
- Scripts: `identity/scripts/init-cloud-db.sh <service>`, `sync-cloud-defs.sh`,
  `public-smoke.sh` (401 checks), `security-audit.sh`, `backup-postgres.sh` (discovers
  `playos_*`).
- Live status 2026-12-31: `savesd`, `leaderboardd`, `achievementd`, `accountd` healthy on
  `auth.playos.dev`; `com.example.cloud-demo` definitions imported and the sample verified
  online on the Ally (saves `synced` v1, leaderboard rank 1, achievement unlocked).
