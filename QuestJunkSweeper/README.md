# QuestJunkSweeper

Quest-item hints for WoW: Forever Interface **16001**, API 1.60.1, target builds
69893–70755. English and German are selected by the client locale.

QuestJunkSweeper is an unofficial fan addon. It is not affiliated with or endorsed
by Blizzard Entertainment.

QuestJunkSweeper ist ein inoffizielles Fan-Addon. Es ist nicht mit Blizzard
Entertainment verbunden und wird von Blizzard Entertainment nicht unterstützt.

## Install

Extract the release ZIP into your WoW folder so that the addon is located at
`Interface/AddOns/QuestJunkSweeper/QuestJunkSweeper.toc`, then restart the client.
Version **0.3.2 runs standalone**: QuestieDB does not need to be installed or
enabled. QJS ships a compact, generated item-to-quest mapping and uses Blizzard
APIs for current character state and quest presentation.

## Item hints and deletion

Ordinary items receive no QJS verdict unless explicitly confirmed Keep below. `ItemTooltipHints.lua` holds hand-maintained
English and German notes for Cache of Mau'ari (12384), Goblin Transponder (9173),
and Rune of Opening (3745).
Both tooltip views show these notes, with English fallback for other client locales.
The database changes no verdict, bag mark, deletion eligibility or report decision.
Each entry cites a Wowhead Forever item and an explicit owner confirmation.
Run `python3 -I tools/validate_tooltip_hints.py` for the offline schema, text and
source-link check; link contents still require human review.

`ItemKeepOverrides.lua` holds explicit owner Keep decisions for Cache of Mau'ari
(12384), Gahz'ridian Detector (9978), Rune of Opening (3745), Goblin Transponder
(9173) and Security DELTA Data Access Card (9327). These items always show **Keep** without uncertainty or a report
corner, including when Blizzard treats them as ordinary items. The resolver
protects them from obsolete classification and does not attach quest links.
Each entry carries a Wowhead Forever item source and the owner decision comment;
these decisions are independent of display text and are never inferred from an
unclear evidence verdict. Run `python3 -I tools/validate_keep_overrides.py` for
the offline literal schema and source-link check.

Other items must first have positive quest-item evidence from Blizzard: a quest-item flag, slot quest ID, Quest class, exact
localized quest tooltip line, or a known active item objective. An item associated
with a future quest in upstream data alone does not bypass this gate.

A quest-item tooltip adds a blue **QuestJunkSweeper** header directly above a
compact verdict: **Keep**, **Keep — accepted quest name**, **Keep (?)**
when uncertain, or **Useless** for a fully indexed item with readable tooltip
hints, every linked quest confirmed completed and non-repeatable, and no active
use. If any of those reads is unavailable when the item would otherwise be
Useless, it stays **Keep (?)**. German: **Behalten**,
**Behalten — Questname**, **Behalten (?)**, **Nutzlos**. Hold either Shift key for
the expanded state, warnings and linked quests with their current status, directly
below the same header without internal blank lines. Both views add one separator
above the header when Blizzard tooltip text is present. Data provenance is kept
in this README, the generated mapping header and `/qjs debug`.
Titles and levels use available
Blizzard APIs, with an ID placeholder when a title is unavailable; QJS does not
ship quest titles or levels.

A **round green check at bottom-left** marks an obsolete item. Hovering its slot
shows a **trash corner at top-right**. Needed, candidate and uncertain items never
get a trash button. Only that small corner handles deletion; the remaining slot
keeps its normal item interaction. Clicking the trash corner opens a localized
Yes/No confirmation with the item and full stack count. **Yes deletes the entire
stack.** No or Escape cancels.

Deletion rechecks the current bag/slot, item ID, exact link, full stack count,
lock state, targeting state, cursor and quest evidence. After pickup it checks
again before deleting, including the still-occupied locked source slot. Changed
or unreadable evidence, combat, an occupied cursor or failed APIs abort. An abort
after QJS pickup returns the cursor item through the native API. Identical stacks
cannot be distinguished without unique instance identity; inspect the popup.

The shipped mapping represents the pinned upstream dataset, including quest
objectives, quest source items (`Quest.sourceItemId`), required source items,
item starters, `relatedQuests` backlinks and upstream corrections. It is not independent proof of every custom-server quest use.
Missing or malformed data stays conservative. Character completion flags and
accepted quests are read afresh for destructive checks; missing character state
never authorizes deletion. Banks and cached characters are outside scope.

## Unknown Quest Items and maintained corrections

`ItemObsoleteOverrides.lua` holds separately reviewed obsolete conditions:
`[itemID] = { when = "completed" | "accepted", quest = ID, source = "...", owner = "..." }`.
`when = "always"` omits both quest fields and requires a separate owner confirmation.
`quests = { ID, ID, ... }` may replace `quest = ID` with 2–8 unique alternative quests; any one satisfying `when` meets the condition.
| Item | Obsolete condition | Owner confirmation |
| --- | --- | --- |
| Belamoore's Research Journal (3711) | Always, subject to all usage protections | [#186](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/186#issuecomment-50034) |
| Translated Letter (3248) | Complete 252 | [#110](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/110#issuecomment-33469) |
| Skonk's List (283389) | Currently accepted quest 79677 | [#110](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/110#issuecomment-33469) |
| Crystal Pylon User's Manual (11482) | Complete 4321 | [#147](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/147#issuecomment-38307) |
| Lost Shipping Crate (276067) | Complete any of 93443, 94841, 94895, 94930 | [#147](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/147#issuecomment-38307) |
| Beacon Torch (12815) | Complete either 5097 or 5098 | [#157](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/157#issuecomment-41566) |
| Lamora's Key (268520) | Complete 95124 | [#164](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/164#issuecomment-43433) |
| Mason's Note (274077) | Currently accepted quest 96337 | [#193](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/193#issuecomment-53368) |

For `always`, any known generated, maintained or live quest link protects the
item, even after completion. Quest class (12) alone does not protect an owner-confirmed
`always` entry; positive tooltip/bag quest flags still do. Active usage, an unreadable item class,
missing index, unreadable tooltip or character log also veto Useless. With
readable data and no protection it is Useless without a quest-state condition.
3711 is an explicit owner exception to the UNKLAR evidence verdict in [#185](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/185);
no automatic report or runner approval is added.

The owner's decision of 2026-11-27 gives these conditions precedence over
generated QuestieDB links. Bag classification, tooltips, and deletion checks
use the same rule. Maintained quest links, live usage links and active item
evidence still protect the item. The quest-based conditions require positive Blizzard
quest-item evidence, readable character state, a non-repeatable quest, a valid
index, and a readable active log. Readable unrelated objectives (such as a
foreign kill quest) do not veto an exhaustive condition. An objective containing
the item's actual name protects it. An unreadable name with unresolved objectives
keeps the item uncertain. Missing or unreadable data means Keep (?). Conditions
are checked again during confirmation and after pickup. No saved acceptance
history is inferred.

The generated index now covers the single-quest completion rules for Belgrom's
Sealed Note (5850, 1146), Sample of Indurium Ore (5866, 1194), Rog'mar Report
(274981, 95066), and Letter to Jin'Zil (5594, 1060). Their original owner
confirmations are recorded on [#127 for the note](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/127#issuecomment-35805),
[#127 for the ore](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/127#issuecomment-35727), [#135](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/135#issuecomment-38107),
and [#157](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/issues/157#issuecomment-41566).

Run `python3 -I tools/validate_obsolete_overrides.py` to check the literal
format, evidence and owner URLs, and compatibility with the shipped index
and maintained quest links. An always entry with any such link is rejected.
The validator rejects both redundant exact single-quest completion matches and
indexed quests outside an override's condition. The single-quest completion
redundancy rule does not apply to always: its empty quest set adds an explicit
owner decision and cannot duplicate a completion rule. Maintainers verify each item's
evidence and owner approval before adding it.

`ItemQuestOverrides.lua` holds hand-maintained links absent from the generated
index. Entries use `{ [itemID] = { quests = {questID, ...} } }` and document the
item, quest, and source. The table is currently empty. QuestieDB now supplies
Recruitment Letter (4992, 840), Fizzle Brassbolts' Letter (5827, 1106), Belgrom's
Sealed Note (5850, 1146), and Totem Tote (257685, 93226/93227/94872/94873).

Readable live `log`, `event`
and other objective text also supplies literal localized item-name evidence,
even when the objective is already finished. Short/common names may match unrelated
objective text and suppress a legitimate obsolete mark; such matches only add
Keep protection and never authorize deletion. No saved quest history is needed.

An unknown item with positive Blizzard Quest Item evidence (tooltip/flag or
class ID 12), a valid exhaustive shipped index and **zero** index, override or live links has a small red **?** in
its slot corner while marks are enabled. It stays visible and mouse-transparent
until either Shift key is held. Only the ? corner receives mouse input then;
source slots keep their handlers. The Shift-click tooltip hint appears only when
marks are enabled and that tooltip refers to a visible, current bag report corner.
Chat links and missing/broken index data do not request reports. Release both Shift keys to restore mouse
transparency. Combat hides the corners and report window. These controls are
created outside combat, use modifier events, and add no OnUpdate handlers or
protected actions. Ordinary items and unreadable APIs alone get no report mark.

Shift-click opens QJS's own info box with a selected EditBox. It shows the detected
active quests with cached titles when available (otherwise quest IDs), or asks you
to accept/keep the quest in your quest log and report again if no objective literally
contains the item name. If the item name has not loaded yet, it asks you to try again
later. Ctrl+C copies;
Escape or Close dismisses it. Paste into a browser yourself. Reports point to
`https://addons.patchfield.de/qjs/report`; the server is implemented separately.
The addon makes no network requests and stores no new persistent data.
`/qjs link <itemID>` prints the same link without changing `/qjs report`.

To report a wrong **Useless**, **Keep** or **Keep (?)** verdict, hold Ctrl+Shift and
left-click the green check or the item slot while its QJS verdict tooltip is
visible. The report window shows the current verdict. You can also copy the
link from `/qjs check <itemID>`. Confirmed Keep entries in
`ItemKeepOverrides.lua` have no report, and unknown Quest Items with a red
**?** still use Shift+click. Verdict report targets are active only with both
Ctrl and Shift, outside combat. Shift alone retains the normal bag controls,
including chat links, stack splitting, dropping and dragging. Reporting leaves
the verdict and deletion controls unchanged.

### Report link format

The server must handle this link as a **GET that only shows the report for
confirmation**. GET must never store or create a report. Persisting a report
requires an explicit confirmation button submitting a **POST**, so link scanners
and prefetchers cannot create reports by following the link. A valid CRC does
not authorize storage without that confirmation.

Version 1 uses `https://addons.patchfield.de/qjs/report?v=1&item=...&name=...&build=...`
followed by optional `&quests=...&text=...`, then required `&c=...`, always in
this exact order: **v, item, name, build, quests, text, c**.

- `v`: format version, the literal `1` for this format.
- `item`: positive decimal item ID; `name`: localized item name (empty if unavailable),
  truncated to at most **120 UTF-8 bytes before encoding** at a codepoint boundary.
  Objective matching still uses the full item name.
- `build`: decimal client build, or `0` when unreadable/out of range.
  Item/quest IDs are in `1..4294967295`; builds are in `0..4294967295`.
- `quests`: comma-separated, sorted unique active quest IDs whose objective text
  literally contains the nonempty item name. Include at most the **50 lowest IDs**;
  omit both `quests` and `text` if none match.
- `text`: matching unique objective texts in scan order, joined with a newline.
  Truncate the joined UTF-8 text to at most **500 bytes before URL encoding**,
  dropping a partial final codepoint. Texts come from all matching objectives,
  even if the quest-ID list is capped.
- Names and text use UTF-8 and percent encoding: ASCII letters, digits, `-._~`
  remain literal; all other bytes become uppercase `%HH` (`%20` for space,
  `%0A` for newline, never `+`). Quest separators remain literal commas.
- `c`: exactly eight lowercase hex digits of standard zlib-compatible CRC-32
  (IEEE 802.3, reflected polynomial `0xEDB88320`, initial `0xFFFFFFFF`, final XOR
  `0xFFFFFFFF`). Compute over the **exact raw query bytes after `?` and before
  the final `&c=`**, including `v=1` and percent escapes. Do not URL-decode,
  reorder, re-encode or include `?` / `&c=` / the checksum itself. For example,
  CRC32 of `123456789` is `cbf43926`; of the empty string, `00000000`.

The complete URL is at most **2516 ASCII bytes**, including the endpoint and
checksum. Its maximum consists of the 39 endpoint bytes, 40 fixed query/separator
bytes, 10 item digits, 10 build digits, 360 encoded name bytes, 549 quest-list
bytes (50 ten-digit IDs and 49 commas), 1500 encoded text bytes and 8 CRC digits.
The test constructs an input attaining this bound.

Worked examples (each code block is one complete URL):

```text
https://addons.patchfield.de/qjs/report?v=1&item=5850&name=Belgrom%27s%20Sealed%20Note&build=70755&quests=1146&text=Deliver%20Belgrom%27s%20Sealed%20Note&c=8350d011
```

CRC input is the exact substring `v=1&item=5850&name=Belgrom%27s%20Sealed%20Note&build=70755&quests=1146&text=Deliver%20Belgrom%27s%20Sealed%20Note`;
its CRC is `8350d011`.

The second example includes UTF-8 umlauts and a newline between two objectives:

```text
https://addons.patchfield.de/qjs/report?v=1&item=5850&name=Gr%C3%BC%C3%9Fe&build=70755&quests=2,9&text=Gr%C3%BC%C3%9Fe%20finden%0AGr%C3%BC%C3%9Fe%20abgeben&c=7608744a
```

CRC input is the exact substring `v=1&item=5850&name=Gr%C3%BC%C3%9Fe&build=70755&quests=2,9&text=Gr%C3%BC%C3%9Fe%20finden%0AGr%C3%BC%C3%9Fe%20abgeben`;
its CRC is `7608744a`. Hash the literal `%C3` / `%0A` escapes, not decoded bytes.
These examples are checked against the Lua implementation and Python zlib in tests.

#### Version 2 — wrong verdict

Version 2 uses the same endpoint, preview, confirmation and encoding. The query
is `v=2&item=...&name=...&build=...&verdict=...&links=...[&quests=...&text=...]&c=...`.

- `verdict` is the addon's current rating. Use `obsolete` for Useless, `keep`
  for Keep (including Keep with an accepted quest), and `keepUncertain` for Keep (?).
- `links` is required. Use the lowest 50 unique IDs from the shipped QuestieDB
  index for the item, in increasing numeric order, with literal commas. IDs
  use the same decimal range as `quests`. Use `links=` for an empty list.
- The optional `quests` and `text` pair still describes matching active
  objectives, independent of `links`. The v1 byte limits also apply.
- Compute the CRC over the exact raw query including `v=2`, `verdict` and
  `links`. The complete URL is at most **3094 ASCII bytes**, including the
  endpoint and checksum. The extra fields can add 29 bytes for
  `&verdict=keepUncertain&links=` and 549 bytes for the link IDs and commas.

Worked examples:

```text
https://addons.patchfield.de/qjs/report?v=2&item=5850&name=Belgrom%27s%20Sealed%20Note&build=70755&verdict=obsolete&links=1146&c=37933a92
```

CRC input is the exact substring `v=2&item=5850&name=Belgrom%27s%20Sealed%20Note&build=70755&verdict=obsolete&links=1146`;
its CRC is `37933a92`.

```text
https://addons.patchfield.de/qjs/report?v=2&item=5850&name=Gr%C3%BC%C3%9Fe&build=70755&verdict=keepUncertain&links=&quests=2,9&text=Gr%C3%BC%C3%9Fe%20finden%0AGr%C3%BC%C3%9Fe%20abgeben&c=21b2b515
```

CRC input is the exact substring `v=2&item=5850&name=Gr%C3%BC%C3%9Fe&build=70755&verdict=keepUncertain&links=&quests=2,9&text=Gr%C3%BC%C3%9Fe%20finden%0AGr%C3%BC%C3%9Fe%20abgeben`;
its CRC is `21b2b515`.

Server support is tracked in [patchfield-addons-reports PR #75](https://forgejo.speakspeak.net/helmet/patchfield-addons-reports/pulls/75).
Release the addon with v2 reporting once the server accepts v2 links.

Server validation: inspect the raw query before decoding. Reject the submission
and mark it **not validated** for unknown/repeated fields, missing required fields,
wrong field order, an unmatched `quests`/`text` pair, `+`, malformed or lowercase
percent escapes, noncanonical escaping of unreserved bytes, invalid UTF-8,
out-of-range/noncanonical decimal numbers (including leading zeroes), unsorted
or duplicate quest IDs, any length-limit violation, an unsupported version, or an invalid/mismatching
checksum. Do not repair or normalize these links before validation. Enforce the decoded name/text byte limits, the quest-count
limit and the complete raw URL limit above. Semantic claims about quest text
or item data cannot be established by this checksum alone.

The endpoint can mark a supported-version report `validated` when this checksum
matches. This public algorithm only detects corrupted or hand-edited links; it
is **not anti-spam, authentication or proof of trustworthy item/quest data**.
Anyone can recompute the checksum. Fields describe the current in-memory scan.

Tests validate each override's shape, positive IDs, uniqueness, and redundancy with the shipped index. For an
integrity-checked private catalog, use the maintainer procedure in
`.agents/skills/qjs-reports/SKILL.md`, then run:

```sh
python3 -I tools/validate_overrides.py --catalog /private/qjs-wago/build/snapshot/manifest.json
```

The catalog records source/build/locale and hashes; those detect corruption,
not source authentication or a data license. It stays outside the repo and ZIP.
Report triage/proposals and acknowledgement use the same `--catalog`; ack refuses
missing/invalid catalogs and report-build mismatches. For a legacy, unverified
offline membership check, export **QuestV2** and **ItemSparse** CSVs with their
`ID` column from the same Wago **1.60.1.x** build, then run:

```sh
python3 tools/validate_overrides.py --build 1.60.1.70755 \
  --quest-v2 /path/to/QuestV2.csv --item-sparse /path/to/ItemSparse.csv
```

Without CSV arguments the script checks shape and index redundancy. The build argument records
the operator's declared export version; it cannot attest a CSV's origin. Wago
exports are not vendored or downloaded by tests. Before adding an entry, check
both IDs in those exports and verify the actual relationship manually in the
client or the cited quest source; ID membership alone does not establish it.

This branch prepares **0.3.3** using `bump_version.edit_toc(..., "patch")`.
Following the repository's review-candidate convention, the TOC and changelog
carry the stable version; the candidate is identified by its PR head SHA, not an
`-rc1` package/tag suffix. Package locally with `tools/package.sh v0.3.3`;
`v0.3.3-rc1` is a mismatched tag and is correctly refused. No tag, publishing
workflow or release is dispatched by this change.

## Bags and diagnostics

Separate and combined Blizzard bags are supported, together with BetterBags,
Baganator, EllesmereUI Bags, AdiBags, LiteBag, tdBag2, Baud Bag, Baggins and a
bounded generic fallback. Marks are QJS child frames; QJS does not replace item
handlers. BetterBags redraws, scrolling, layout changes and reopening refresh
source identities and marks through bounded callbacks. Ellesmere secure buttons
use copied painter data; use the uncovered item area for normal interactions.
Right-button passthrough uses the client's optional native API when available.

- `/qjs list`: carried quest items and unfinished linked quests.
- `/qjs mark [on|off]` and `/qjs tooltip [on|off]`: per-character options.
- `/qjs report`: selected bag compatibility information (unchanged).
- `/qjs link <itemID>`: print the same copyable unknown-item report link.
- `/qjs inspect`: pointer/source identity, visibility and classification details.
- `/qjs debug`: movable, fixed-size diagnostic window with wrapped text and
  vertical scrolling, current marks, data provenance, CPU counters and memory.
  All text is selected on opening. **Ctrl+C copies, then closes on the next
  frame**; Escape and Close also close it. Typing restores the report.
- `/qjs debug flash`: outside combat, flash obsolete marked buttons for eight
  seconds. Hiding the source, disabling marks or combat stops the flash.
- `/qjs debug cpu` / `/qjs cpu`: CPU counters; addon attribution needs client
  script profiling.
- `/qjs debug mem` / `/qjs mem` / `/qjs ram`: memory snapshots without
  forced garbage collection. Shared Lua heap includes all addons and garbage.

Quest data is generated offline. Startup and hover do not enumerate quests,
build an index or call QuestieDB. Only a requested item's packed record is
lazily decoded, with bounded QJS caches. BAG_UPDATE records changed bags; BAG_UPDATE_DELAYED reads those bags and
reuses bounded static item text. Slot quest flags/links remain independent.
Clients omitting BAG_UPDATE fall back to reading all bags. Quest events, world
entry and explicit full checks refresh the active quest log. Only requested
item/quest data notifications invalidate related entries; failed loads keep
unknown protection. Current carried requests survive bounded history eviction.
Positive slot quest flags still merge tooltip uncertainty: a cold unreadable or
secret tooltip remains unknown during ordinary refreshes as well as full checks.
Readable text without a quest marker is cached as a negative text hint. If item
data was readable before it finished loading, an otherwise unrecognized item
can safely remain unmarked until a QJS-requested item-data response, FIFO eviction
or /reload invalidates that hint; unrequested native load notifications are
ignored. This negative hint never supplies positive evidence for an obsolete mark.
Full deletion checks bypass slot/quest snapshots and re-read optional tooltip
evidence. Refresh work stays outside combat and `/qjs cpu` keeps its counters.
Inventory/quest events trigger finite visual updates. Stable closed bags have no
periodic QJS work after pending startup/load transitions settle. This describes
the implementation; actual game frame times and addon memory attribution require
client validation.

### Check any item

Use `/qjs check <itemID>` (for example, `/qjs check 22047`) or paste a WoW item
link after `/qjs check`. The chat shows the item's name, Blizzard class and
verdict for your current character, plus linked quest titles, IDs, status,
repeatability and sources. Owner Keep decisions and obsolete conditions are
identified separately. Up to 20 quests are displayed, with a count of any
remaining links. An unknown quest item with no known quest links includes the
same report URL as `/qjs link`. Reportable Useless, Keep and Keep (?) verdicts
include a version 2 link.

The check works for items outside your bags and uses the current quest log.
Its verdict can differ from the bag verdict because it lacks the bag tooltip
and slot quest flags. If the item name is still loading, the result appears
with the item ID immediately and is printed once more when the name is loaded.
Run the command again to pick up quest titles or status data loaded afterward.
The command works in combat, with data requests queued until combat ends. It
leaves bag marks and settings unchanged.

## Releases

Run `tools/package.sh` from the repository root to test and build
`dist/QuestJunkSweeper-X.Y.Z.zip` (using the TOC version). Requires Bash, Python
3.9+ and Lua; tests prefer `lua5.1`, then `luajit`, then `lua`.
Pass the intended tag to validate it: `tools/package.sh vX.Y.Z`.
Only `QuestJunkSweeper.toc`, its listed Lua files, `README.md`, `LICENSE`, `icon.tga`,
`media/check.tga`, `media/trash.tga` and `media/unknown.tga` ship inside
`QuestJunkSweeper/`;
archive ordering, permissions and timestamps are fixed for reproducible builds.

Update `## Version` in the TOC before pushing a matching `v<version>` tag.
The Forgejo workflow runs the same script, retains the ZIP as an Actions artifact,
and creates a draft release with the tag-version section from the manually
maintained bilingual [CHANGELOG.md](CHANGELOG.md), using its automatic Actions
token. It publishes the release only after the ZIP upload succeeds. Failed tests
or a version mismatch stop publication. An API failure can leave a draft; a retry
reuses that tag's draft/release and its same-name, same-size ZIP attachment.
Existing release bodies are preserved, including manually edited or empty notes;
only newly created releases receive the maintained notes. A
conflicting attachment size stops publication for manual inspection; existing
attachments are never replaced or deleted automatically. This is a name/size
check, not a cryptographic comparison of an existing attachment.
A manual `workflow_dispatch` run with an empty `release_commit` tests/packages
the selected revision and retains its ZIP artifact without creating a release.
An explicit `release_commit` enables publication only on a selected `v*` tag whose
checked-out commit exactly matches that full SHA (used by the bump workflow).
To recover an older tag with the current publishing tools, select **main** as the
workflow revision, set `release_tag` to the existing tag and `release_commit` to
its full commit SHA, and leave `publish_to=forgejo-only`. The workflow checks out
the addon tag separately and verifies its SHA; tools come from the workflow
revision. The curated changelog also comes from that tooling checkout via
`RELEASE_CHANGELOG_PATH=../CHANGELOG.md`, so main can supply notes for older
immutable tags (including v0.2.0). Selecting an old tag as the workflow revision
instead runs that tag's old workflow, so it cannot pick up later fixes.

Every publishing run validates that section before packaging or uploading the
workflow artifact, CurseForge file, or Forgejo assets. Missing/empty notes block
both services, including Forgejo-only recovery. Dry runs still package without
release notes. Keep the bilingual Blizzard non-affiliation/endorsement disclaimer in each new
version section; the uploader uses that section as its release text, not the
changelog preamble or README. This does not update the separate CurseForge
project overview or existing release bodies. New releases on both services
receive the same Markdown section
without its `## X.Y.Z` version heading; CurseForge uses
`changelogType: markdown`, supported by its official
[Upload API metadata](https://support.curseforge.com/en/support/solutions/articles/9000197321-curseforge-upload-api).
Standalone legacy callers can opt into the old git-log notes with
`RELEASE_NOTES_LEGACY_GIT_LOG=1` **only when no default CHANGELOG.md exists and no
RELEASE_CHANGELOG_PATH is selected**; they log a warning and use plain text. An
existing maintained file with a missing/empty version never falls back. The workflow
uses strict preflight and never enables this compatibility mode. The changelog is
not added to the ZIP.

The workflow assumes the
`linux-untrusted-disposable` runner label provides a fresh `node:22-bookworm`
container per job, without reused caches or inherited runner credentials, and can
reach Debian package mirrors. It leaves the runner image in control by omitting a
job-level `container` override. The job installs Lua 5.1, Python 3, Git and CA
certificates. Each apt operation has a 120-second limit (forced termination after
another 2 seconds), two acquisition retries and 15-second HTTP/HTTPS timeouts;
update also fails on any repository error. The entire job has a 15-minute limit.

### Bump version with one dispatch

Run **Bump version** (`.forgejo/workflows/bump.yml`) on **main**, selecting `patch`
(default), `minor` or `major`. For example, `0.1.0` becomes `0.1.1`, `0.2.0` or
`1.0.0`. Only stable `X.Y.Z` versions without leading zeroes are accepted; minor
and major reset the lower components. The workflow runs Python unit tests, changes
only the TOC version, creates `Release vX.Y.Z` on main and a matching lightweight
tag, then pushes both atomically using the automatic Actions token. It uses the
same disposable runner and bounded apt operations as the release workflow.

Before dispatching, commit a nonempty `## X.Y.Z` section for the **next** version
on main, newest first. Write short English and German notes for players, using New / Improved /
Fixed where useful. Bump refuses missing, duplicate or empty sections before editing
the TOC or creating a commit/tag. It does not generate placeholder release notes.

The script refuses a dirty checkout (including untracked files), a non-main or
detached checkout, a head different from the dispatch SHA, an outdated remote main,
or a tag already present locally or remotely. Explicit leases protect both refs
against races; a rejected lease or lack of server atomic-push support changes
neither remote ref. No force overwrite or automatic push retry is attempted.
There is currently no main branch protection (`GET branch_protections` returned
`[]`); future protection must permit this workflow's automatic token to write main.

To preview locally from a clean, current main checkout without changing files,
commits, tags or remote refs:

```sh
python3 -B tools/bump_version.py patch --expected-head "$(git rev-parse HEAD)"
```

`--push` enables the actual commit/tag/atomic push; the workflow additionally uses
`--dispatch-release`. Forgejo **16.0.7** suppresses follow-up workflows for pushes
made by an Actions user, so bump explicitly dispatches `release.yml` on the new
tag with `release_commit` set to the new SHA, using the same automatic token and
no new secret. This follows the versioned [Notify implementation](https://codeberg.org/forgejo/forgejo/src/tag/v16.0.7/services/actions/notifier_helper.go),
[dispatch API route](https://codeberg.org/forgejo/forgejo/src/tag/v16.0.7/routers/api/v1/api.go)
and [direct workflow dispatch](https://codeberg.org/forgejo/forgejo/src/tag/v16.0.7/services/actions/workflows.go).
In this version, [ReqToken](https://codeberg.org/forgejo/forgejo/src/tag/v16.0.7/routers/api/v1/permissions/req_token.go)
accepts Actions task tokens, and [RepoAccess](https://codeberg.org/forgejo/forgejo/src/tag/v16.0.7/routers/api/v1/permissions/repo_access.go)
grants non-fork tasks write access to enabled repository units, including Actions;
this satisfies the dispatch route's Actions-writer check.
Normal external tag pushes still release; manual dispatches without
`release_commit` still only package, including when a tag is selected.

After a Forgejo server upgrade, re-check whether automatic-token pushes still
suppress follow-up workflows before running bump: if this behavior changes,
the tag push and explicit dispatch could both publish. Do not run bump until
the trigger strategy has been adjusted for that version.

If dispatch fails after a successful push, main and tag already exist. Inspect
Actions first: a timed-out request may have succeeded. If no release run exists,
dispatch **Release addon** on **main**, with that tag in `release_tag`, the exact
SHA printed by bump in `release_commit`, and `publish_to=forgejo-only`. Do not
rerun bump. Inspect CurseForge before explicitly requesting another upload. A Git
transport error can also occur
after the server accepted the atomic push. In that case inspect remote main and
the intended tag: if both point to the new release commit, recover with the same
manual release dispatch, rather than rerunning bump. Actions writers can use
this explicit dispatch on existing tags too; the SHA check binds the selected
addon revision. The bump dispatch requests `publish_to=both` for the newly created
tag; manual recovery defaults to Forgejo only.
Actual live token access, server
atomic-push support and availability/version of the `linux-untrusted-disposable` runner need
live confirmation; local tests use disposable bare Git repositories only.

If the tag was already pushed but the **release-notes preflight** blocked the
run before any upload, commit the missing/corrected nonempty `## X.Y.Z` notes
on **main**. Create a **new dispatch** of **Release addon** on **main**, set
`release_tag` to that existing tag and `release_commit` to its full commit SHA
(`git rev-parse vX.Y.Z^{commit}`), and choose `publish_to=both`. The preflight
runs before all uploads and before the CurseForge attempt record is created,
so this dispatch can safely publish to both services when that blocked run was
the only publishing attempt. Confirm that no other run uploaded or left an
attempt/success record; otherwise use the recovery rules below. Do not rerun
bump or move/recreate the tag. Selecting main picks up the corrected notes and
current tools while packaging the original tag.
If an earlier run already created a Forgejo draft with incorrect release notes,
edit that draft's body manually in Forgejo before rerunning recovery. Correcting
CHANGELOG.md on main preserves the existing body and does not update those notes
during recovery.

### Project description / release-notes template

Use this English project description for the CurseForge overview and when
preparing new release text:

> QuestJunkSweeper provides conservative quest-item hints for WoW: Forever.
> It is an unofficial fan addon, not affiliated with or endorsed by Blizzard Entertainment.
> Artwork: helmet, AI-generated with OpenAI image generation.

Copy the disclaimer and artwork credit into each new version's English release
notes alongside the changes. The overview is maintained separately; editing this template does not
update CurseForge or existing releases.

### Optional CurseForge upload

For [CurseForge project 1799338](https://www.curseforge.com/wow/addons/questjunksweeper),
set the repository Actions secret `CURSEFORGE_API_TOKEN`. With
`CURSEFORGE_GAME_VERSION_IDS` absent or empty, the uploader calls authenticated
`GET https://wow.curseforge.com/api/game/versions` with the `X-Api-Token` header
and selects the unique entry named `1.60.1` (override the name with the Actions
variable `CURSEFORGE_GAME_VERSION`). Missing, malformed or ambiguous entries stop
the upload. This lookup runs with the repo secret; no token is needed locally.
An unauthenticated lookup returns HTTP 401, so no real numeric ID was verified
while implementing this flow.

Alternatively, set `CURSEFORGE_GAME_VERSION_IDS` to comma-separated positive IDs
**verified with that authenticated API**. An existing value takes precedence over
the name lookup: clear stale/unverified values to enable automatic lookup. WoW's
Interface number `16001` is not a CurseForge game version ID. See the official
[CurseForge Upload API documentation](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api).

After packaging, a `v*` tag push or a bump dispatch with `publish_to=both` uploads
the ZIP when the secret is present. Stable versions use `release`; prerelease
versions use `beta`. Without the secret, the step logs `skipped` and succeeds.
Dry runs (empty `release_commit` on dispatch) and manual recovery with the default
`publish_to=forgejo-only` never contact CurseForge.

Before each CurseForge POST, the uploader creates/reuses a Forgejo draft and
attaches a unique `curseforge-upload-attempt-<attempt>.json` with the tag, ZIP name,
SHA-256 and attempt ID. This durable **attempt** record is written before sending
the ZIP. An attempt without a matching definitive rejection blocks further uploads
for that tag, including dispatches on fresh runners. Legacy
`curseforge-upload-attempt.json` records also block uploads. An attempt alone is
not evidence that CurseForge accepted a file.

A confirmed upload adds `curseforge-upload-success-<attempt>.json`, recording the
CurseForge `file_id` and the same tag/archive/hash/attempt. It blocks further uploads.
A definitive HTTP rejection (400, 401, 403, 404, 405, 413, 415 or 422) instead adds
`curseforge-upload-rejected-<attempt>-http<status>.json`. That correlated record
allows a **new dispatch** with `publish_to=both` to create a new attempt; workflow
reruns still skip CurseForge. Other responses, including HTTP 408, 409, 429 and
5xx, malformed success responses and lost responses remain ambiguous and blocked.
Failed result persistence leaves the attempt blocking unless the record actually
reached Forgejo. The uploader never deletes an attempt or result automatically.

Workflow concurrency queues this repository's release runs (Forgejo provides
best-effort serialization, not a transactional lock). Do not run these scripts
concurrently outside the workflow or modify/delete records or their release while
a release run is active. Record names are part of the recovery protocol: do not
rename them or fabricate rejection records.

Failure coupling is explicit: failure to persist the attempt prevents the upload.
After the shared release-notes preflight passes, an optional CurseForge step
failure never blocks the subsequent Forgejo ZIP publication; the workflow reports that failure after Forgejo's independent attempt
and leaves the job red. Logs name the failed service and phase, distinguish uploads
not sent from confirmed success and unclear outcomes, and redact both credentials
(including URL/JSON representations across read and output boundaries) from bounded
API error text. A Forgejo failure may leave a draft or record; use Forgejo-only
mode to complete the release.

For an unclear upload response, inspect the CurseForge project first. If the file
exists, keep the attempt record and recover only Forgejo. If an operator confirms
that no file exists (including pending moderation), stop/wait for all release runs,
remove **only the unresolved attempt record** from the Forgejo release, and create
a new dispatch with `publish_to=both`. The same recovery applies when persisting
an attempt succeeded but its response was lost. Never remove a confirmed success
record to force another upload. Legacy uploads without records cannot be detected:
use Forgejo-only mode for them.

To publish the missing **v0.1.1** Forgejo release, first commit a nonempty
`## 0.1.1` changelog section on main; historical recovery also needs maintained
notes. Then run **Release addon** on **main** with `release_tag=v0.1.1`, `release_commit` set to
`git rev-parse v0.1.1^{commit}` (the full SHA), and `publish_to=forgejo-only`.
This packages the original tag and attaches its ZIP without uploading the
already manually published CurseForge file. No tag movement or addon changes
are required.

## Assets and provenance

Git history records when files were added or converted, not who created the
artwork or granted rights to it. The commits below record **intentic** as both
Git author and committer; this is not an artwork-author credit.

| Asset | Evidence in repository history | Artwork author and licence |
| --- | --- | --- |
| `icon.tga` | Added in [`d3a6b799c5e4`](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/commit/d3a6b799c5e450c6817434fa4d0b5d82ae0d9767). The format test records conversion from an RGB PNG; that source PNG is not retained here. | Created by owner **helmet** using ChatGPT image generation (OpenAI; exact model/version unknown). Owner-confirmed on **2026-11-22**: **GPL-3.0-only**, insofar as rights exist in the images; see the confirmation and terms below. |
| `art/QuestJunkSweeper-Check.png`, `art/QuestJunkSweeper-Trash.png` | Added as “supplied artwork” in [`812911ff6c8d`](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/commit/812911ff6c8dec687135c62066aae37901f95f2a). | Created by owner **helmet** using ChatGPT image generation (OpenAI; exact model/version unknown). Owner-confirmed on **2026-11-22**: **GPL-3.0-only**, insofar as rights exist in the images; see the confirmation and terms below. |
| `art/QuestJunkSweeper-Unknown.png` | Added in [`c39eacbd8ebf`](https://forgejo.speakspeak.net/helmet/wow-QuestJunkSweeper/commit/c39eacbd8ebf54ae0c8d5867e3b4d56ac13ced8a). | Created by owner **helmet** using ChatGPT image generation (OpenAI; exact model/version unknown). Owner-confirmed on **2026-11-22**: **GPL-3.0-only**, insofar as rights exist in the images; see the confirmation and terms below. |
| `media/check.tga`, `media/trash.tga`, `media/unknown.tga` | Derived from the corresponding PNGs above by [tools/build_media.py](tools/build_media.py); Check/Trash were added in `812911ff6c8d`, Unknown in `c39eacbd8ebf`. The script preserves orientation and converts RGBA to uncompressed 32-bit BGRA TGA. | Derived from the owner-created OpenAI artwork above. Owner-confirmed on **2026-11-22**: **GPL-3.0-only**, insofar as rights exist in the images; modification and distribution, including TGA conversion, permitted as confirmed below. |
| Website `web/static/qjs-logo.png` in `helmet/patchfield-addons-reports` | Added in [`631bbe64637a`](https://forgejo.speakspeak.net/helmet/patchfield-addons-reports/commit/631bbe64637a4831ff79ca20b37be6ddc1e83629), resized in [`5cf211d4d0f6`](https://forgejo.speakspeak.net/helmet/patchfield-addons-reports/commit/5cf211d4d0f64af6df720b762d7e28bc43c3b443). That repo's README and `tools/generate_icons.py` describe an owner-provided 256×256 source, resized with Pillow 11.1.0/LANCZOS to 128×128. This history does not establish a relationship to `icon.tga`. | Created by owner **helmet** using ChatGPT image generation (OpenAI; exact model/version unknown). Owner-confirmed on **2026-11-22**: **GPL-3.0-only**, insofar as rights exist in the images; see the confirmation and terms below. |

Only the TGA files above ship in the addon ZIP; the PNG sources and website logo
do not. The project's GPL-3.0-only distribution statement and QuestieDB
attribution below remain in place.

**Artwork: helmet, AI-generated with OpenAI image generation**

**Owner confirmation (#94, chat cards dated 2026-11-22):** Owner **helmet**
created all source artwork listed above (addon icon, Check/Trash/Unknown PNGs
and website logo) using **ChatGPT image generation (OpenAI)**. The exact
model/version and generation dates are unknown. Git history establishes that
the icon existed before its commit on **2026-11-12**, and the Check/Trash/Unknown
badges before their commits on **2026-11-13**; these are check-in dates, not
generation dates. No generation-date bound is established here for the website logo.
The media TGA files derive from the corresponding PNGs as recorded above.

The owner licenses all listed images under **GPL-3.0-only**, like the addon,
**insofar as rights exist in the images**. The owner confirms use of a private
account and the [OpenAI Europe Terms of Use](https://openai.com/policies/eu-terms-of-use/)
version dated **2026-01-16** as applicable. Under “Ownership of content”, output
belongs to the user; OpenAI does not guarantee that output is unique. The owner
confirms that distribution and modification, including TGA conversion, are
permitted, requests the artwork credit above, and confirms no deliberate
imitation of third-party works (Blizzard or others).

These statements record the owner's confirmation; they have **not been legally
reviewed** and are not legal advice. Whether AI-generated images qualify for
copyright protection has not been assessed.

**TODO(owner): historical terms evidence (#94).** The exact terms version in
force at generation time has not been independently established because the
generation dates are unknown. The owner confirmed the **2026-01-16** version as
applicable; this is an owner confirmation, not verification of the historical terms.

**Artwork: helmet, KI-generiert mit OpenAI**

**Owner-Bestätigung (#94, Chat-Karten vom 2026-11-22):** Owner **helmet** hat alle
oben genannten Ausgangsbilder (Addon-Icon, Check/Trash/Unknown-PNGs und
Website-Logo) selbst mit der **ChatGPT-Bildgenerierung (OpenAI)** erstellt.
Das genaue Modell bzw. die Version und die Erzeugungsdaten sind unbekannt. Laut Git-Historie
existierte das Icon vor seinem Commit am **2026-11-12**, die Check/Trash/Unknown-
Badges vor ihren Commits am **2026-11-13**; dies sind Eincheckdaten, keine
Erzeugungsdaten. Für das Website-Logo wird hier keine zeitliche Grenze für die
Erzeugung belegt. Die Media-TGA-Dateien sind wie oben dokumentiert aus den
jeweiligen PNGs abgeleitet.

Der Owner lizenziert alle genannten Bilder wie das Addon unter **GPL-3.0-only**,
**soweit an den Bildern überhaupt Rechte bestehen**. Er bestätigt die Nutzung
eines privaten Accounts und die [OpenAI Europe Terms of Use](https://openai.com/policies/eu-terms-of-use/)
mit Stand **2026-01-16** als maßgeblich. Nach „Ownership of content“ gehört der
Output dem Nutzer; OpenAI sichert keine Einzigartigkeit des Outputs zu. Der
Owner bestätigt die Zulässigkeit von Weitergabe und Änderung einschließlich
TGA-Konvertierung, wünscht die obige Nennungszeile und bestätigt, keine fremden
Werke (Blizzard o. a.) bewusst nachgebildet zu haben.

Diese Angaben dokumentieren die Owner-Bestätigung; sie sind **nicht rechtlich
geprüft** und kein Rechtsrat. Die Rechtslage zur Schutzfähigkeit KI-erzeugter
Bilder wurde nicht geprüft.

**TODO(owner) — historische Terms-Fassung (#94):** Die zum Erzeugungszeitpunkt
geltende genaue Fassung ist wegen der unbekannten Erzeugungsdaten nicht
unabhängig belegt. Der Owner hat die Fassung vom **2026-01-16** als maßgeblich
bestätigt; dies ist eine Owner-Bestätigung, keine Prüfung der historischen Bedingungen.

## Generated data and provenance

`ItemQuestIndex.lua` derives from **QuestieDB 1.1.0 / Forever**, build commit
`90ab55bdddd6ef6507fe51610b9c26948bbeb637`, from the
[upstream release](https://github.com/Questie/QuestieDB/releases/tag/v1.1.0).
Its header records the exact version, flavor, commit, source URL, TOC/input
SHA-256 values and generation date. The generated mapping covers 3,954 items
with 5,860 unique item–quest links. It includes quest objectives, required
source items, `Quest.sourceItemId`, item starters, related-quest backlinks and
upstream corrections. It contains links only, without upstream runtime code or
quest presentation rows.

QJS and its release ZIP are distributed under **GPLv3 (GPL-3.0-only)** because
this generated data derives from QuestieDB. See [LICENSE](LICENSE), included in
the ZIP, and the generator source in this repository. Upstream's attribution and
licensing discussion is in
[QuestieDB LICENSE.md](https://github.com/Questie/QuestieDB/blob/90ab55bdddd6ef6507fe51610b9c26948bbeb637/LICENSE.md).

Python 3 and Lua 5.1 or LuaJIT are required for generation. Generation executes
Lua from the selected trusted upstream release in an offline build adapter and
validates the resulting map. Failed generation preserves the previous index.

```sh
python3 tools/build_item_index.py /path/to/QuestieDB-1.1.0-Forever.zip \
  --url https://github.com/Questie/QuestieDB/releases/download/v1.1.0/QuestieDB-1.1.0-Forever.zip \
  --date 2026-11-13
python3 tools/update_index.py --check
python3 tools/update_index.py
```

`--check` reports whether a newer stable upstream release exists. The normal
updater selects its exact Forever ZIP and regenerates the mapping. The
**Check QuestieDB data** workflow runs weekly or manually on main, generates
and checks an independent schema-aware raw CBOR oracle against the actual
downloaded source, alongside all 18 public-getter personas. Future changes to
corrections or storage that disagree with the independent oracle block updates.
The updater also checks the verified candidate against the obsolete override
rules before replacing the index. An indexed quest outside an owner's condition
fails generation and blocks the data-only PR. A fresh disposable writer job downloads only the data file into
a separate directory and validates the entire literal document without executing
Lua, git or subprocesses, then opens or refreshes a data-only PR on
an immutable `automation/questiedb-data-<main>-<data>` branch based on the
validated event revision. Stale or merged branches are preserved; successor PRs
reference older open data PRs. Proven updater PRs with an older validated main
are marked with an idempotent superseded comment and the `data-superseded` label;
they remain open. Ownership requires the authenticated updater author, same-repository
head/base, recorded provenance and matching immutable one-commit data-only history
and content. Manual branches and foreign PRs are never marked. Damaged, deleted
or hand-edited updater branches halt the run safely for inspection.
Existing branches must have exactly the validated
parent, data-only diff and content before reuse; races abort instead of overwriting.
Configure the repository Actions variable `DATA_PR_MAX_OPEN_PRS` with a positive
integer before running the workflow; there is no default. The writer requires
`--max-open-prs` and rejects missing/invalid configuration before any writes.
All proven open updater PRs, including superseded PRs, count toward this cap.
At the limit, creation stops before creating a branch or PR; existing exact PRs
can still be refreshed. Explicit owner approval to close older PRs is needed
to free capacity. The updater never closes PRs or deletes/modifies older branches.
Workflow concurrency serializes writers; do not run separate writers concurrently.
Only ItemQuestIndex.lua is updated. Maintainers
review and merge that PR through the normal process. This workflow does not bump
QJS versions, create tags, dispatch another workflow or publish a release.

## Maintainer: processing player reports

Use the [qjs-reports agent skill](.agents/skills/qjs-reports/SKILL.md) to fetch
private reports, verify a few candidates in Wowhead Forever, and prepare reviewed
quest-item override proposals. Reports are never applied automatically.

## Validation and scope

```sh
lua5.1 tests/run.lua
python3 -B -m unittest  # skips optional real-source oracle without QJS_QUESTIEDB
QJS_QUESTIEDB=/path/to/QuestieDB python3 -B -m unittest
```

`tests/refresh_performance.lua` uses 100 items and constant mock API tables to
count tooltip/quest/slot calls, distinct returned evidence/result tables (a lower
bound on table allocation), and total GC-stopped Lua heap growth. Run the same
fixture with `QJS_TEST_ROOT=/path/to/main QJS_BASELINE=1` against unmodified main
for comparison. This measures mock Lua work, not real-client time or API garbage.
It also exercises selective bag scans, duplicate-stack links, late requested
loads after FIFO eviction, unrelated events and combat deferral.
`tests/refresh_classification.lua` runs secret/unreadable/partial tooltip cases
through both ordinary and forced refreshes, including invalidated warm hints.
Its `VERDICT` lines can be compared against main with the same `QJS_TEST_ROOT`
mechanism; `QJS_BASELINE=1` skips the PR-specific negative-cache lifetime test.

Offline tests exercise conservative classification, malformed/missing data,
fresh deletion checks, cursor restoration, restricted values, tooltips, bounded
cache behavior and bag integration fixtures. Generated-data checks compare the
real composed upstream mapping and lazy decoder. Source fixtures support the
integration contracts; actual target-client UI, input routing, combat/taint,
copy/scroll behavior and full custom-quest coverage remain in-game validation
work tracked in [issue #3](***/helmet/wow-QuestJunkSweeper/issues/3).
The Blizzard UI reference used for API selection is build 70888, outside the
target 69893–70755 range, and does not establish target-build execution.
