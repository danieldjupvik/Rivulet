# Agent guidance for this Rivulet fork

This file belongs in version control in this fork so its guidance survives across machines and checkouts. Keep it out of upstream contribution PRs and do not copy these fork notes into upstream's documentation.

## Read upstream guidance too

Codex loads this file instead of the root AGENTS.md. Before working, also read the current CLAUDE.md, which contains upstream's architecture, build, test, and code-quality instructions. Some local checkouts have an ignored AGENTS.md symlink to CLAUDE.md; a fresh clone may not. Read CLAUDE.md directly and keep fork notes here rather than editing through that symlink. Global Codex instructions still apply. The user's explicit instructions take precedence.

## Starting a task

1. Read CLAUDE.md and inspect Git status, the current branch, remotes, worktrees, and stashes before changing anything.
2. For fork workflow decisions, read the current fork main copy of this file with `git show origin/main:AGENTS.override.md` after refreshing the remote ref. Older feature branches can lack these rules. Carry them into contribution worktrees without copying the file upstream. If offline, note which revision you used.
3. Use Daniel’s stated intent first, then the matching fork PR’s tracking label or split table. Only if intent is still unknown, ask “Do you want to contribute this upstream or keep it Lab-only?” before writing feature code. Wait for an answer. Branch names and draft status alone do not determine intent.
4. For syncs, PR updates, or cleanup, verify current remote branch tips, PR status, and merged history. Local tracking refs and dated notes may be stale. Check for maintainer commits before updating a contribution branch; never overwrite them.

## Apple documentation

For Apple platforms, frameworks, and SDKs, prefer Xcode MCP’s `DocumentationSearch` when available. Use web search alongside Xcode documentation for additional context or verification. If Xcode documentation is unavailable or incomplete, use Apple’s developer site or Context7.

## Review verification

- Use the scheme's normal signing from the first simulator test run. For the `Rivulet` tvOS simulator scheme, leave `CODE_SIGNING_ALLOWED` at its default. Setting it to `NO` can cause Keychain access failures in app-hosted tests. Confirm any such failure with normal signing before reporting it as a regression.
- For routine code reviews, build the affected target when useful and run tests that exercise the changed behavior and its affected callers. Use `-only-testing` to select those tests. Daniel runs the full app suite before committing. Run the full suite during review when Daniel asks for it or when the change has cross-cutting effects that targeted tests cannot cover. Report which checks ran and which findings they support.

## UIKit and Apple-reference investigations

- Before changing UIKit layout, animation, focus or navigation, read `Docs/UIKIT_FOUNDATIONS.md` and the relevant sections of CLAUDE.md. Consult the maintainer's design/player docs and `rivulet-tvos-uikit` skill when available; report missing resources rather than inventing their guidance. Historical research is evidence to recheck against current code, not a mandate to rewrite the architecture.
- Saved sidebar feasibility research: `Docs/sidebar-detail-navigation-investigation.md`. No implementation was started. It concerns eligible detail/actor browsing pages, not sidebar access over players, alerts or authentication. Preserve the shell's focus-containment guards and one tab/profile authority.
- Detail motion experiment: `feat/detail-motion`; its WIP commit records the remaining season-row, focus/divider and movie-section issues. Home scroll experiment: `fix/scroll-animation-improvements`; read `Docs/Investigations/2026-11-03-scroll-animation/README.md` on that branch before resuming. Neither experiment is finished merely because it builds.
- Local Apple research root: `~/.codex/visualizations/2026/11/04/01a1a76d-da47-7a52-9349-f364741f4174/`. Start with `detail-motion-investigation/report.html`, its `metadata/` and `recording-measurements/` directories; artwork work lives in `episode-scrim-lab/` and `selector-comparison/`. These artifacts are local, not supplied by a fresh clone. Check existence before relying on them.
- Matching Apple/Rivulet movie and show recordings are in `~/Downloads/`, named `apples-tv-movie-details-animation.mov`, `apples-tv-tvshow-details-animation.mov`, `rivulet-movie-details-animation.mov` and `rivulet-tvshow-details-animation.mov`. Screenshots are in `~/Desktop/`. Verify matching artwork, focus state and capture timing before comparing. Recordings do not prove rendered frame rate; physical-device input/focus checks remain necessary.
- The public index at https://github.com/AazainKhan/tvos-26-decompiled contains derived names, signatures, paths and timings, not Apple source or binaries. Our newer investigation used the local tvOS 27.2 build 24K154 (AppleTV18,1), with tvOS 26.6 build 23L773 (AppleTV5,3) as fallback. Downloads are `~/Downloads/AppleTV18,1_27.2_24K154_FullOTA.aea` and `~/Downloads/AppleTV5,3_26.6_23L773_Restore.ipsw`; the newer artifact is an OTA, not an IPSW restore image.
- For further binary research, read the `reverse-engineer-anything` skill, discover the current REA/Hopper tools and use the installed `ipsw` CLI where appropriate. Locate existing extractions before downloading or extracting again. Record image/build, symbol/address and supporting instructions with each finding. The detail report's successful evidence came from ipsw metadata and ARM64 bodies; Hopper/REA had readiness problems, so do not attribute those results to successful decompilation.
- Distinguish observed runtime behavior, recovered compiled behavior and inference. A method name or global animation constant does not establish the timing of a particular route. Implement through public UIKit APIs; do not copy Apple binaries, artwork or decompiled code into the repository. Keep raw firmware, captures and personal library imagery local.
- Artwork research recovered useful fade-compositing behavior and artwork-associated color metadata. It did not recover Apple's color-selection algorithm; dataset experiments did not justify replacing our existing selector. Do not restart color tuning as a prerequisite for motion or sidebar work.
- Separate chats must not switch or edit the same checkout concurrently. Use separate worktrees if working in parallel, with local-only research paths shared read-only. Run heavy Xcode builds serially; stale open workspaces have reverted SwiftPM checkouts during branch switches, so verify pins and refresh the project before diagnosing missing package files as source failures.

## Fork workflow

- Do not commit, push, merge, or publish PRs without the user's explicit authorization for that work. A request to investigate or implement alone is not authorization to publish.
- Integrate changes into fork main through a fork PR by default; do not bypass branch protection. An explicitly requested local commit on main does not authorize a direct push.
- Include `@coderabbitai ignore` on its own line in the description when opening a fork upstream sync PR.
- Use concise conventional commit subjects with a lowercase imperative, such as `fix: preserve episode focus`. Do not include Co-Authored-By trailers.
- Keep fork main integration separate from upstream contribution branches. Base upstream contributions on upstream main; never merge fork main into them, which would expose fork configuration and unrelated changes.
- Never link or reference upstream contribution PRs in fork PR metadata or commit messages unless the user explicitly requests it. Such references create unwanted upstream timeline entries.
- Prefer the visible checkout. Preserve unrelated changes and stashes; do not treat old experiments as disposable without checking.
- For new UI text, add English source strings to the String Catalog. Include Norwegian translations once the project supports Norwegian. Add support for Norwegian and translate other languages in separate localization changes.
- Validate code changes with builds and relevant tests. Textually clean merges do not prove behavior or signing works. Physical-device verification matters for tvOS focus and remote gestures.

### Branches and merge policy

Check remote URLs and start from the current remote base. Keep existing published names.

| Goal | Base | Branch and destination |
| --- | --- | --- |
| Develop and test a change | `origin/main` | `fork/<topic>` → fork main |
| Submit one independent change | `upstream/main` | `contrib/<topic>` on the fork → upstream main |
| Bring upstream into Lab | `origin/main` | `sync/upstream-<date>` → fork main |
| Try several changes together | `origin/main` | Local `preview/<name>` in an isolated worktree, no PR |

- **Lab-only work** follows the normal fork PR process without waiting for upstream.
- **Upstream-bound work** stays in an open, unmerged fork PR until a verified sync brings it into Lab. A request to try a feature does not authorize merging it.
- **Submission.** Check upstream’s current guidelines. Discuss UI changes beyond bug fixes first and test on hardware. Port only the relevant changes. For a split, use independent `contrib/<topic>-<part>` branches. Build and test each without relying on sibling changes, Lab test helpers or fork configuration.
- **Revisions.** Check for maintainer commits first. Refresh an open fork branch only when needed for development, testing or integration. Avoid updating every waiting branch after each sync. Address upstream feedback on the contribution branch. Port fixes between branches only when needed. Never merge fork or preview history into a contribution.

### Track contributions on fork PRs

Use the fork PR as the record. No background automation updates it. During authorized branch work, submission, revisions and syncs, update only changed tracking metadata on `danieldjupvik/Rivulet`. Always specify that repository for tracking writes. Preserve unrelated labels and description text. In read-only tasks, report discrepancies only.

| Label | Evidence |
| --- | --- |
| `lab-only` | Daniel chose to keep the change in Lab only. |
| `upstream: pending` | Intended for upstream, awaiting submission. |
| `upstream: submitted` | Matching upstream PR open, including drafts and revision rounds. |
| `upstream: merged` | Verified in upstream main, including maintainer rewrites. Awaiting Lab sync and verification. |
| `upstream: declined` | Explicit rejection by the maintainer. |

- Skip sync PRs. Leave new fork drafts unlabeled until ready for review, unless a contribution has already been submitted. Preserve tracking when returning to draft. When marking ready, apply the verified status. Never apply these labels upstream.
- For one change, use one label. Replace stale statuses when the evidence changes. For a split, keep an **Upstream status** table in the fork description with **Change**, **Contribution branch** and **Status**. Use plain branch names or a dash if unknown. Apply each distinct outstanding status as a label. Mark verified rows synced and remove their labels unless another row needs them. Omit upstream PR links and numbers.
- Match the fork PR by head repository and branch. Check upstream for the corresponding contribution branch and actual change. Skip upstream lookups for Lab-only work. Approval alone does not establish integration. A closed PR can have landed through other commits. Verify the behavior on upstream main before deciding. If unclear, flag the discrepancy and ask before changing status.

### Early access on Apple TV

Build a single feature from its fork branch when suitable. For a combined build or a feature on current Lab, use a disposable local preview.

1. Use the fork PRs Daniel names. For a refresh, reuse the previous selection from the build report when known. Ask once if unclear. Exclude drafts unless requested. Verify heads and omit parts already in Lab.
2. Reuse a clean, idle preview when its recorded tip, Lab base and selected heads still match. With the same base, add new PRs or merge updated heads if each old head is an ancestor of its replacement and the dependency order still works. Rebuild from current `origin/main` after a base change, removal, partial integration, rewritten history or uncertain provenance. Preserve any local work.
3. Apply dependencies first, then use PR number order. Check the combined result. Resolve integration issues locally and ask about conflicting behavior before dropping any part.
4. For recurring conflicts, Git can remember a reviewed resolution. If Daniel opts in, set `git config --local rerere.autoUpdate false` and `git config --local rerere.enabled true` once per clone before merging. This affects all linked worktrees. Review any replayed edits before staging. Resolve new conflicts manually and run `git rerere` after review to record the result.
5. Build with Lab signing and run focused tests serially. List the preview tip, base SHA, fork PR numbers and head SHAs, resolutions and remaining checks in the build report. Install only when requested. Installing a preview with Lab’s bundle ID replaces the installed Lab app. Reinstall a build of Lab main to switch back.
6. Keep lasting fixes on the owning branch. Never push a preview, use it as a development base, merge it back or change labels because of a preview.

### Upstream sync and reconciliation

Before syncing, check outstanding tracking labels across **open and merged** fork PRs and Daniel’s open contributions and those resolved since the last sync. Match these contributions to earlier Lab merges even when those PRs have no labels. Compare actual changes on both sides of overlapping files. Resolve conflicts on the sync branch and preserve Lab identity and intentional Lab-only behavior.

- **Still waiting.** Keep unaccepted work out of Lab main. Offer a preview. Merge early only if Daniel explicitly requests it after understanding the sync cost. Retain tracking on that merged fork PR until reconciled. Preserve early Lab changes during intervening syncs.
- **Integrated upstream.** Use the upstream implementation, verify maintainer edits and test the combined result. After the sync lands and Lab main covers the full change, close the redundant fork PR without merging it. For an earlier Lab merge, remove obsolete tracking after verification. Isolate any desired differences in a focused Lab PR.
- **Mixed outcomes.** Reconcile each part independently. Keep unresolved rows tracked. Before merging any remainder into Lab, isolate it on current Lab main so the combined PR cannot overwrite accepted changes.
- **Declined or withdrawn.** Ask whether to drop, revise or keep in Lab. Address technical objections before retention. Apply `lab-only` if Daniel chooses retention.

Before proposing each sync, verify the upstream commit being integrated is an ancestor of the sync tip. Run `git diff --stat <upstream-sha> HEAD` on the completed sync branch and review the actual hunks, including shared files. Report these groups separately.

- **Intentional Lab differences** include identity, signing, entitlements, Dolby support, fork features such as badges, their integration and tests, tooling, agent guidance and research documents. Preserve them.
- **Temporary exceptions** are contributions already merged into Lab and still awaiting an upstream outcome. Identify the owning fork PR and what will resolve each exception.
- **Unexplained differences** include superseded code, orphaned tests and obsolete strings. Verify usage and history. Flag unrelated cleanup for a separate Lab PR.

Report unresolved decisions. Obtain explicit authorization before closing or merging PRs.

## Preparing upstream contributions

Apply upstream's technical and product-fit review standards before calling a change ready. The November 2026 integrations exposed specific gaps in our reviews; use these checks to reduce avoidable maintainer work, not to promise acceptance without revisions.

- **Check current integration context.** Inspect recent upstream changes and nearby implementations before designing a fix, then recheck the target branch before submission. Account for new callers, relocated shared code, and features such as theme-video backdrops. Do not solve against an old fork snapshot or discard newer upstream behavior to simplify the patch.
- **Reuse the existing owner.** Prefer the current loader, state machine, input predicate, and animation coordinator. Avoid parallel fetch paths, duplicate gesture state, and separate animations for parts of one transition. Keep abstractions proportional to actual callers; fewer lines alone do not establish a simpler design.
- **Review asynchronous ordering explicitly.** Reuse already-fetched data, cancel superseded work before starting more, and fetch independent inputs concurrently where appropriate. Check stale completion after navigation or reconfiguration, failure/fallback paths, and late data arriving after the user takes focus. Initial positioning must not override subsequent user navigation.
- **Review the whole input sequence.** Share eligibility guards between touch swipes and discrete presses where they represent the same action. Check fresh versus continuing gestures, holds/repeats, arrival on a control, and first/last-item boundaries in both directions. In particular, paging from item 1 to item 0 must not let the same gesture escape into the sidebar. Do not substitute an arbitrary delay for gesture ownership without evidence that timing is the intended policy.
- **Exercise lifecycle transitions.** Check reconfiguration during animation, cancellation, presentation/dismissal, and animated versus immediate updates. Preserve related behavior such as backdrop/video suspension and focus restoration, not only the primary visual effect.
- **Keep the review diff focused.** Separate fork identity/configuration and unrelated cleanup from upstream contributions. Inspect the complete diff against the intended upstream base for accidental changes and redundant state. Use the simplify skill for implementation cleanup, then review behavior again; skill completion is not a quality verdict.
- **Test observable regressions.** Prefer cases that fail before the fix and cover the ordering or boundary that caused the bug. Avoid tests that merely repeat implementation constants. Use controlled async completions or bounded condition waits where possible; isolate locale/timezone and app-identity assumptions. Run the relevant checks and disclose flaky failures even if an isolated rerun passes.
- **Report evidence, not certainty.** State what builds/tests and physical-device checks actually covered, plus remaining gaps. For focus work, distinguish simulator results from remote testing. Do not call code "perfect" or "production-ready" solely because tests, skills, or automated reviews passed. Maintainer edits can be bug fixes, integration requirements, or preferences; distinguish them using the actual diff and carry forward only supported lessons.

## Features the fork intentionally retains

- Keep Dolby Vision Profile 7 FEL composition, Height Speakers / TrueHD Atmos and DTS:X height rendering, and Dolby Vision still reshaping.
- Upstream now provides the tvOS self-build implementation in `Scripts/enthusiast-build.py`. Use its player, conditional settings, and license notices rather than restoring a separate implementation. Lab commits all four AetherEngine traits: DualLayerDolbyVision, DolbyVisionStillReshaping, TrueHDObjectAudio, DTSXObjectAudio, alongside DolbyVisionFelCurves and the resolved LibTrueHD dependency. The trait-restoration CI check permits these only for Lab identity. The shared LibTrueHD license notice defaults on because all three Lab app targets link it; upstream only enables that notice from tvOS startup.
- Follow upstream playback defaults. On Dolby Vision-capable displays, Profile 7 FEL defaults on when the engine supports it and the user has no stored preference. Preserve explicit choices. Height rendering still requires choosing a speaker layout. Physical FEL and height-audio playback still require device validation.
- Keep fork bundle IDs, signing, and app groups. Use the fork-owned iCloud.com.danieldjupvik.rivulet.lab.sync container in both app entitlements and AccountVault. Incoming iCloud settings must match the fork's provisioning, not upstream's container.

## Branch roles (snapshot: 2026-11-06)

Former upstream contribution branches: episode-selection-fix, hero-navigation-improvements, sidebar-improvements. The maintainer integrated all three through new commits and closed their PRs on November 6. Their former merge conflicts no longer need resolution. Verify integration before cleaning up these branches; do not reopen or update the closed PRs automatically.

Historical fork branches included feat/episode-poster-effects, fix/episode-detail-navigation and fix/metadata-badge-styling. Check live PRs for current work.

Parked experiments: feat/detail-motion and fix/scroll-animation-improvements. Do not resume or merge these without a request. The detail-motion WIP commit records unresolved season-row, focus/divider, and movie-animation issues.

Use `experiment/` for new parked investigations. Follow the current branch and merge policy above for active work.

## Audit context (2026-11-06; recheck before acting)

The sync branch sync/upstream-2026-11-06 was created from fork main 96fac940. Commit 807d27d5 merges upstream dd6e1c46 with fork-owned iCloud configuration; be8b50c7 restores Dolby features separately. These commits were local and not merged into fork main when these notes were written. Recheck remote and branch state before acting.

- Upstream adopted gesture-based hero arrival protection for both swipes and button presses. The temporary delay experiment was discarded at the user's request; use the integrated upstream implementation.
- Integrated episode selection includes the maintainer's redundant/superseded-load fixes, concurrent target fetching, and protection against late rail repositioning. Keep these alongside the relocated EpisodePicker helpers.
- AetherEngine 7.57.0 retains the four traits; the restoration pins LibTrueHD 3.2.0. The combined app builds and all 11 targeted Dolby/settings tests pass. The broader suite has known Emby app-name/timezone test failures left unchanged by request, plus a theme-video timing failure that passed an isolated rerun. Physical Dolby playback and cross-device iCloud sync still need validation.

Build and test the combined result before proposing a merge. Leave the parked experiments alone. These notes are context, not standing authorization to commit, push, merge, or publish.

## Sync decisions (2026-11-14)

- Keep Lab identity, signing, app groups, URL scheme and iCloud container.
- Keep native focus scrolling.
- On Apple TV, verify held Up/Down scrolling on Home and Library, including uncached posters. Check that focus is visible on a tile after release or can return from the fast-scroll index with Left, Select, or Menu.
- Prefer upstream's integrated episode navigation, badge styling, language matching and playback reporting, including maintainer refinements.
- Keep upstream project format; exclude incidental Xcode serialization changes from the sync.

## Episode artwork decision (2026-11-24)

- Use upstream’s complete episode card. Upstream `6453b86d` puts the dark fade layer above the tint and synchronizes the description with artwork focus, and `b4ac4af8` adds native layered-image focus with the fade and badges in the overlay. On Apple TV, verify the highlight, badge legibility on light artwork, clearance during description focus, and whether a bright strip appears after preview expansion. Revisit the fork version only if Daniel requests it.
- The previous fork card is in pre-sync fork main `8a164676` and on `feat/episode-poster-effects`. The relevant changes are `536c3af8` for native image focus and the specular highlight, `de32b5ae` for the composited fade, and `61fe1f3a` for stale fade cancellation and artwork backing. The composited fade addressed the bright strip seen when artwork lost focus after preview expansion.
