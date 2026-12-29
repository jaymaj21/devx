# Native Tk SIP: source-anchor and sidecar foundation

**Not yet an active Tcl/Tk editor SIP adapter.** These are local
components for a future native note insertion transaction, not a
server activation or remote Save. The actual editor listener remains
VS Code; the Tcl/Tk headless session/loopback fixture is separate.

## Exact authoritative source

`spectral_sip_tk_anchors.tcl` reads a trusted absolute named regular
local source file in binary, bounded at 1 MiB. Refuses final symlinks,
bad file identity, unsupported/invalid UTF-8 or NUL, and changed/
incomplete reads. A fixed adjacent `sip_hash_bytes.cjs` computes
SHA-256 of **exact raw bytes** through a binary stdin pipe (no
request-selected executable, arguments, file or code). Node is a
local prerequisite; failure refuses. The helper hashes at most 4 MiB
and returns a validated fixed-length digest. Tcl8.6 Linux binary pipe
half-close tested; Windows native compatibility not certified.

The logical source projection interprets a single UTF-8 BOM as
encoding metadata, maps CRLF and CR to logical LF, retains every
other character including spaces, tabs, numeric-looking text, and
final newline (or absence). Original BOM/EOL/bytes and file identity
remain in the snapshot independently; this NEVER rewrites the
source file. A widget must match this exact logical projection;
if a loader retains BOM as a visible character, or loses trailing
spaces/newline, it is refused rather than normalized again. A
clean named source is required; no dirty-buffer approximation.

This matters because the actual legacy Tcl `saveToTextFile` uses
`$w get 0.0 end`, and may include Tk's synthetic newline plus platform
encoding translation. The exact clean source snapshot uses
`$w get 1.0 "end - 1 chars"`. Do not route remote Save to the
legacy writer without an independent source byte/companion proof.

## Source anchor mapping through the actual native widget API

`capture widget trustedPath` compares the real text-only projection
to clean source and verifies `dump -text -window -image` contiguous
triples through the sentinel-free endpoint. Each text run independently
matches widget `get`; each window/image contributes zero source and
must occupy exactly one proven native index. Reconstructed text equals
source, not merely size. Unknown/malformed/ambiguous dump refuses.

`resolveBatch widget snapshot typedTargets` verifies unchanged
widget dump+source and exact unchanged disk bytes/file identity before
and after an ordered bounded batch (1–128). `resolve` wraps a single
target; an eventual insertion adapter must recheck before mutation.
It supports:

- one-based source line, zero-based Unicode scalar column;
- familiar `1.0`, `2.3`, `2.end`, `end` in source space;
- before-rich/after-rich across adjacent zero-width source atoms;
- true editor start/end independently of source endpoint affinity.

The raw remote index string is **never** a Tk index expression.
Only local canonical dump indexes, explicit bounded derived scalar/
unit offsets and fixed literal arithmetic are queried. Tcl8.6
surrogate pair internals and native index units may differ, so a
candidate internal boundary must be unique and independently satisfy
the exact text-run prefix/suffix and full source prefix/suffix.
Candidate media affinities use actual widget comparison, not guessed
columns. The logical mapper does not clamp invalid positions. Numeric
source text and native indexes such as 1.10 are kept as strings.
Headless tests simulate both UTF-16-unit and scalar-native indexes.

The snapshot proves exact source and source-boundary structure;
it is NOT a full document revision including arbitrary tag attributes,
existing external annotation sidecar edits, file reopen generations or
undo state. The actual editor session adapter must bind these locally,
and ensure a fresh authoritative source/structure before and after
its transaction. No widget mutations occur in these helpers.

## Sidecar staging for native N notes

`spectral_sip_tk_sidecars.tcl` defines a local Stage for a verified
source snapshot and **trusted local random nonce** (32 lowercase hex).
The local adapter selects a single safe subfolder name under the
bound parent (default .spectral). No remote paths, token, or requested
note identity can choose filesystem name. All typed native notes and
logical IDs are preflighted before mkdir/write, with known local
existing IDs, at most 128, bounded UTF-8 per note/total, literal text
only. Missing logical IDs assigned from local nonce and ordinal.
Files `sip-<local nonce>-<ordinal>.txt` created exclusively
(WRONLY CREAT EXCL, Unix mode 0600), exact binary UTF-8 literal
including CRLF/Unicode, read back and compared, source bytes never
written. Local directory/file identity and non-symlink checks.
If newly needed, the local sidecar directory may be created; empty
directory deliberately retained on rollback.

`stage items existingIds` returns local logical ID/path records.
The future adapter must then place native widgets with fixed
list-form callback commands, bind general_filenames and prove
projection and undo/HLT serialization. Only after that proof may
`commit` transfer sidecar ownership to the editor (not source Save).
Commit verifies exact source/sidecar bytes and identities again.
`rollback` removes only own completed regular sidecar with verified
same identity, directory, bytes; incomplete, ambiguous, changed
or replaced sidecars preserved for local recovery. Decision
idempotent, no destructive retry; committed note files are never
staging-rollback targets. If staging fails after partial file
creation and cannot prove ownership/content, report uncertainty and
preserve it. Local filesystem race against an adversarial process
replacing entries between lstat/open/delete is not formally excluded;
Qt/Tk platform Windows native ACL/inode semantics unverified.
Use trusted local bound document and private directories.

Actual editor default is .spectral; its legacy `create_note` and
`insert_note_button` interpolate widget creation scripts and write
sidecars immediately; do not invoke those from remote protocol.
Native adapter should use direct button -command [list showFile
ownedPath] and window create -window, prove the actual widget
index/name and general_filenames map, preserve HLT note format,
rollback only its own widgets and verified sidecars, restore selection/
undo state or recover safely. Existing note text must remain literal.
The native fixture demonstrates this candidate pattern but is not
the production adapter or HLT persistence proof.

## Tests

- `tclsh test_sip_tk_anchors.tcl`: 240 assertions across independent
  headless cell models, UTF-16 and scalar index units, exact byte
  projection, BOM/CRLF, numeric text, 1.10, astral characters, tabs,
  final newline/no-final-newline, empty source, leading/adjacent/
  trailing images+windows, affinity, batch, drift, invalid index,
  unsupported dump and symlink refusal.
- `python audit_sip_tk_coordinates.py`: independent Python scalar/
  UTF-16 oracle, 11,662 source/index/edge offsets over deterministic
  mixed Unicode, EOL/BOM fixtures.
- `tclsh test_sip_tk_sidecars.tcl`: 21 assertions exact literal
  bytes, local filenames, commit, owned-only/idempotent rollback,
  collision preserving prior files, modified sidecar recovery, exact
  source-drift refusal, no writes on bad preflight, duplicate IDs,
  folder traversal/symlink rejection.
- `tclsh test_sip_tk_native_anchors.tcl`: actual Tk Text widget,
  native window/image, each source scalar boundary, media affinity,
  candidate note-sidecar staging and fixed callback, exact source
  after real window insertion, stale snapshot refusal. Added to
  `node check-spectral.cjs --tk`. Attempted in current Linux cloud;
  **blocked before Tk loads** (no DISPLAY, Xvfb/xvfb-run absent).
  No native parity claims; run with real display and installed Node
  on Windows/Linux before enabling user endpoint.

## Candidate recoverable note transaction (not enabled in application)

`spectral_sip_tk_transaction.tcl` orchestrates a whole typed note batch.
It accepts only a trusted widget, previously captured clean source
snapshot, local nonce, existing logical IDs, an expected protected-rich
evidence value and four fixed local application callbacks. This is
an adapter boundary, **not** another wire protocol.

- `inspect excludedNewNames` returns a canonical local evidence value
  covering the application open/reopen generation, bound document,
  all original notes, sidecar contents, media, tags/format and other
  protected rich state. It must exclude only the proven new widgets;
  it must account for orphaned children or mappings as well as visible
  content. The caller captures expected evidence with its base revision;
  stale evidence rejects before sidecar creation. Do not provide an
  empty or constant placeholder in production.
- `place record`, `owns record`, `remove record` are fixed trusted
  local hooks. Each record holds a generated local widget name, exact
  canonical native boundary, original ordinal, logical ID and local
  sidecar path. No remote raw Tk index, widget name or path.
- Before mutation, all targets are resolved against one clean snapshot,
  and all IDs/content are checked before sidecar writes. Sort by native
  widget comparison; insert at descending native boundaries, with
  reverse ordinal at equal boundaries so receipt order and actual
  display order agree. Expected old/new ordered media at exact source
  offsets are computed independently before mutation.
- After every placement, re-read exact named source bytes and logical
  widget text, prove complete media order and offsets, verify original
  protected-rich evidence and actual ownership. Commit sidecars only
  after all placements are proven. Result contains request-order IDs
  and a **local-only** record list (never return local paths over SIP).
- If placement throws and prior state can still be proven, roll back
  in reverse placement order, proving exact owned window before and
  exact expected state after each removal. Delete only verified staged
  files after all widget references are gone. If a callback partially
  mutates, proof fails, source drifts or removal fails, retain all
  potentially referenced files and draft. A modified sidecar remains
  recoverable even if the widget rollback succeeded. A stage explicitly
  transferred to recovery cannot later roll back in its destructor.
- `spectral_sip_tk_native_notes.tcl` provides the candidate fixed
  actual Tk hooks: local child-name validation, direct Button creation,
  fixed list-form note display callback, direct Text window creation,
  supplied local HLT filename mapping, proof of exactly one zero-source
  embedded window at its native index, and removal of only that window.
  No legacy interpolated window -create or remote Tcl execution.
  Hostile local process races and re-entrant application event delivery
  are outside the proof; the hooks may not process events.

The native fixture extends the earlier real Text/window/image test
with actual candidate native hooks, multiple same-anchor note inserts,
literal callback content and a clean fail/rollback. It uses a
fixture-specific protected evidence callback, not complete application
rich revision. Full production HLT serialization/reopen, identity
persistence, selection/modified state, Undo and real application
integration remain unresolved. No native Tk server/UI or Save grant
is enabled. The Tcl session/loopback tests still use a trusted mock.
Current cloud lacks a display, so run `node check-spectral.cjs --tk`
on a native environment before enabling this endpoint.

Headless transaction test: `tclsh test_sip_tk_transaction.tcl`.
Independent scalar/unit widget models, hard-coded expected media order
and Unicode offsets, same-boundary note ordering, exact BOM/CRLF
source, literal note bytes, stale generation, duplicate ID/invalid
target, clean refusal rollback, partial/wrong placement, style drift,
source drift, sidecar drift, ownership mismatch and failed removal.

### Candidate protected-rich snapshot (not a live endpoint)

`spectral_sip_tk_protected_state.tcl` is a trusted local provider for
the transaction's `inspect excludedNewNames` hook, not another
wire command. It requires the ordinary named-source save guard to
have an exact verified open binding (source and HLT) and a locally
supplied document-open generation. A candidate still refuses BOM
files (native loader and SIP anchor differ), source larger than 1 MiB
or retained HLT larger than 8 MiB.

The full Tk `dump -all` including sentinel newline is checked against
exact logical source. Canonical native position boundaries are
translated into a protected coordinate that counts source Tcl units
and each pre-existing rich atom, but gives only the exact locally
owned provisional windows zero width. It preserves the order and
positions of original images/windows even when they share a source
anchor. This lets a tag on an old note remain distinguishable from
one on adjacent text or another note. Projected zero-width tag
ranges are dropped and adjacent ranges coalesced *only* when they
differ by the new windows. It compares tag priority, configuration,
ranges and literal bindings, mark position and gravity, and current
Text widget options. It refuses missing coordinates, malformed or
unordered dump content, duplicate/unmaterialized atoms and any
difference from exact source. All window/image names and direct
native children must be accounted for; unknown/orphan windows are a
conservative refusal, not an excuse to ignore them.

The trusted caller supplies the general filename, image filename,
sound filename arrays in that order, plus auxiliary mappings
(e.g. comment tags/checksums, verifier/generator and hyperlink
metadata). All array keys/values, including orphan records, are
retained; only the new names in the general filename mapping are
excluded. Existing attachments must have exactly one appropriate
mapping and a bounded regular local file. Their exact bytes and
identity/parent identity are compared, even if the mapped path
stays unchanged. Raw retained file and live rendered photo evidence
share an 8 MiB budget; a live photo may have at most 1,048,576
pixels. The candidate supports existing materialized Tk Button
windows and photo images, recording window/image options, button
options, literal bind scripts/bindtags, and actual PNG bytes as data.
It never invokes a button or evaluates a lazy creation script.
Lazy/unmaterialized, unsupported or ambiguous old media fail closed.
It does not read external hyperlink targets simply because a tag
mentions one. Relative media references are resolved only against
the named source directory; an unproved legacy CWD/extension
fallback is refused.

The caller passes fixed local widget, map and generation values.
The optional inspector arguments are test-only dependency injection;
never take them from received messages. No application endpoint has
been enabled. The transaction already validates generated new names,
their absence in the original widget, exact placement, source and
ownership independently; a caller must not use this exclusion
mechanism to hide any old rich atom. Full application-generation
binding, precise native Tk behavior (including existing legacy lazy
windows, real HLT serialization/reopen and dirty/undo states),
normalizing source BOM semantics, same-current-name Save proof and
mutual exclusion from the legacy eval server are still required.
Global Tk named-font contents/class bindings, arbitrary embedded
widget classes, external link targets and local adversarial process
races are not certified by this candidate. It does not claim native
GUI parity.

Tests: `tclsh test_sip_tk_protected_state.tcl` exercises the actual
provider and candidate transaction with independent headless cell
model and real disposable files: all native insertion boundaries,
old media and tag range preservation, mark gravity, mapping and
attachment-byte drift, tag config/priority/binding, photo/button
evidence changes, orphan/lazy refusal, source/HLT/generation drift,
successful insertion, clean rollback and uncertain recovery.
`tclsh test_sip_tk_native_protected_state.tcl` is the optional real
Tk fixture with actual Button, image, tags/marks and native note
hooks. It is included in `node check-spectral.cjs --tk`; in the
current cloud it stops at package require Tk because there is no
display. Run on Windows or a real/Xvfb display before activation.

### Guarded document lease and composite ctext layout

The ordinary source guard now provides
`::spectral_tk_source_guard::bindingGeneration trustedPath`. It is a
process-local monotonic identity, not an authentication token or a
content hash. It changes on clear, invalidation, identical-file reopen
and a successful binding to a different Save As name; a verified
same-name source/rich save keeps the document generation, and exact
source/companion evidence detects revision changes separately.
Canceled or refused open, save and secondary HLT popup leave the
main generation unchanged. Standalone HLT and failed verification
do not expose a valid named-source binding.

`::spectral_tk_protected::Lease new trustedWidget trustedPath
trustedMapVars trustedPathGetter` is a local candidate evidence
lease, not an exposed command. Construct it only in a future explicit
local grant action. It captures the actual guard's verified generation
and a fixed local current-document path getter; its `inspect
excludedNewNames` method checks both before and after gathering
evidence. A path or generation mismatch observed by the lease
permanently revokes it. It must not be reused after reopening a
document, even if source and HLT bytes are identical. All exact source,
companion and rich protection still applies; the existing transaction
compares the expected complete revision before staging and after each
placement. The evidence remains private to the editor, never a remote
response. Fixed trusted inspector injection is only for fixtures.

Use the actual underlying native Text (Spectral's .t.t), not the
legacy .t wrapper that can route text deletion through broader undo
and selection behavior. This permits legacy materialized .t.* sibling
buttons as well as newly owned .t.t.sip_* direct children: the
candidate `ctextChildren` inventory includes both levels and
exempts only the actual native Text and its known .t.l structural
Text/Canvas line map. Only recognized Frame/TFrame/Ctext containers
are accepted. The ordinary inventory comparison still requires every
other child to be an actual embedded window. Unknown sibling
widgets, unsupported ctext variants, or orphaned children refuse
rather than expanding command authority. The optional actual Tk test
now builds this composite structure including old sibling and new
direct note buttons. No native app menu/server integration has been
enabled; actual display/Windows testing, lazy media compatibility,
HLT persistence and dirty/undo remain prerequisites.

### Authenticated candidate editor adapter (headless end-to-end proof)

`spectral_sip_tk_adapter.tcl` connects the strict Tcl SIP/1 Session's
two fixed callbacks to a trusted local widget; it does not start
a server or grant access. The local constructor receives the actual
widget/path, fixed map names, current-file getter, place/owns/remove
hooks, a dirty-marker callback and one trusted portable sidecar
folder name (default .spectral). It creates its own guarded Lease
against the same widget and named document. The separately created
Session may use `[list $adapter getState]` and
`[list $adapter insert]`, with positionKinds
`{editor-edge source index}`. Native local opt-in UI has not been
enabled; these are application adapter APIs, **not wire commands**.

The adapter has a random local opaque document identity and a
monotone local revision (not a source hash). It independently captures
the exact named source/digest/native anchors between two full rich
evidence reads and verifies current state. Changed observed evidence
gets a fresh revision, even if the user later changes it back.
The public Session response exposes only allowed document basename,
opaque revision/document handle and typed receipt; never local
evidence, attachment paths, raw source, native names, or credentials.
The Session is separately bound to the exact source digest.
An old identity/reopen, changed named file or uncertain evidence
causes refusal/revocation, not a fallback to evaluation.

The candidate accepts only literal typed notes, source/index/edge
positions and an exact current revision. It reserves local capacity
before staging: at most 64 notes per batch (the wider web schema can
allow more), at most 1 MiB of literal UTF-8 data per batch, remaining
8 MiB retained file/photo evidence budget, 512 overall media atoms,
mapping capacity and conservative native dump/tag/map headroom.
These are candidate limits, not a global protocol schema change.
Unmappable target or proven unchanged refusal returns typed error;
local ID reuse within a session is rejected. IDs are not persisted
across editor opens. The subfolder is a fixed locally selected single
ASCII path component, not a remote field; traversal, separators,
spaces, trailing dots and Windows DOS-device names such as NUL or
COM1.txt are refused. A local CSPRNG nonce chooses each filename.

After transaction commit, a separate complete rich evidence capture
must prove every new named embedded window, exact generated attachment
path and exact literal payload bytes independently of the previous
stage read. Exact source and HLT remain unchanged. The fixed trusted
dirty callback is invoked only after proven commit and returns 1 on
verified local marking. Re-read full evidence afterward; a failed
marker, source/rich/payload drift or unproven rollback revokes the
adapter/Session and reports STATE_UNCERTAIN, leaving potentially
referenced sidecars for local recovery. This candidate does not
certify production dirty/undo behavior or silently save either file.
A failure after staging but before placement now explicitly verifies
rollback and reports uncertainty if a changed staged file must stay.

`tclsh test_sip_tk_adapter.tcl` is a real authenticated Session and
real localhost TCP transport, operating against the independent
headless rich widget model and actual disposable source/HLT/media
files. It exercises source-neutral typed indexed note batches,
literal Unicode/Tcl metacharacters, configured local folder, exact
bytes/revision, replay, duplicate/stale IDs, forbidden Save/eval,
unmappable target, capacity refusal, local edit/revert revision,
reentrant call refusal, exact clean rollback, uncertain retention,
source/HLT/identity drift and post-commit marker/payload failures.
The optional native Text/candidate fixture also exercises these
same callbacks with actual Button and Text modified flag. It still
needs a real Tk display: no actual native UI or live grant has been
certified. Actual HLT save/reopen, undo/recovery and application dirty
behavior remain gates before a native listener can be enabled.


### Candidate notes through the actual HLT and local Save path (29 Dec)

The existing native candidate hook uses the same ordinary mapped Button
shape as the actual HLT serializer: a general_filenames entry and
materialized Button with literal N label and fixed show callback. The actual
editor's markTextModified procedure used to call updateModifiedStatus,
which calls update and may dispatch nested events. This is **not suitable**
inside a protected SIP transaction. The app now separates
paintModifiedStatus (synchronous configure operations) from the unchanged
ordinary updateModifiedStatus event pump. The fixed local
spectralMarkSipNoteDirty .t.t namedCanonicalPath openGeneration checks
actual Text identity, the bound name/generation, Save and programmatic/
pending-clean transition status; sets ordinary app modified flag, paints
orange, and rechecks eligibility without update, update idletasks, a modal
dialog or any event loop. No wire access, no listener activation. Only the
trusted local candidate adapter may call it after a verified transaction.
On inability to confirm the dirty marker, the candidate reports uncertainty
and retains its sidecars; it does not auto-save.

The new test_sip_tk_persistence_bridge.tcl connects the actual authenticated
Session, Adapter, protected Lease/transaction, Stage and fixed native
Notes hooks to real shipped hlt:save/restore, get_current_filename,
spectralMarkSipNoteDirty, saveAll/saveFile and source guard, using an
independent native Text/Button cell model and actual disposable files.
A local unmodified CRLF source retains exact bytes and mtime; literal
new Unicode/Tcl metacharacter sidecars are materialized in order beside an
old note, rich HLT remains unchanged until actual local Save. Remote Save
remains forbidden. Actual local Save writes portable relative sidecar
references; same-name saved state advances observed revision and stale
pre-Save revision refuses. Strict actual HLT reopen restores ordered button
and payload bytes for referenced and embedded forms; same-path reopen
changes the app generation and revokes old grant. External companion
replacement refuses local Save and retains the annotated draft. Actual app
dirty preflight also refuses other widget/generation/name, Save or pending
clean/programmatic transition, without event pumping. Existing local save
behavior and ordinary legacy repaint event processing are unchanged.

The optional test_sip_tk_native_persistence.tcl runs the same proof using
real native Text .t.t, underlying Frame and Buttons, and actual application
Save/restore/paint procs without loading the full app or enabling a server.
It explicitly guards update during protected transaction. It needs an actual
display; the cloud Tcl/Tk library fails package require Tk without DISPLAY.
The headless test is not proof of native Tk placement/undo, GUI or local PC
correctness. No production activation, no remote Save or new protocol
permission. Native undo for inserted window atoms is still a separate gate;
the main editor's normal text/history specializations cannot be assumed
to capture insertion-only rich transactions.

### Explicit local latest-note undo (29 Dec)

The candidate Adapter now retains one bounded verified inverse of its most
recent successful note batch (prior protected evidence and exact anchor
snapshot, committed revision/evidence/snapshot, actual local ordered
placements and transaction plan). The transaction's local-only undo record
is internal to the trusted adapter; the SIP Session receives only the
fixed public insert receipt. There is **no wire undo/delete command**,
and the main editor's ordinary text Ctrl+Z is not invoked or altered.

A trusted local action may call the Adapter's undoLastNotes method. It
first refreshes the named document binding and complete evidence. If any
observed revision differs (including local edit-and-revert or local Save),
it refuses stale and performs no widget/file mutation. Before deletion
it proves the exact original protected state excluding just this batch,
full placement and ownership. Only fixed native remove hooks are invoked,
in reverse application order; after each exact removal the transaction
rechecks source, old rich elements, placement and ownership of all
remaining new windows. Finally it must reconstruct the prior exact
protected evidence and source anchor snapshot; ordinary app dirty marker
must succeed without pumping and preserve this state. The opaque revision
advances. Previously committed sidecars are deliberately retained, even
after a later local Save, because they may be needed for recovery or
referenced elsewhere. Never automatically unlink them. Failed/uncertain
partial removal revokes the candidate and refuses to claim success; retain
draft and files for inspection. Used logical IDs remain consumed, and
idempotent replay remains a historical receipt, not reinsertion.

This is a single latest-batch operation, not general text undo/redo or an
undo stack. In the current candidate there is no live menu/startup grant.
The actual real-loopback adapter tests prove newest batch only, exact old
source/rich state, extra sidecars remain, local observed ABA refused, old
wire revision/ID refused, remote undo rejected, preflight ownership and
companion failure, partial owned removal failure and dirty-marker
uncertainty. The actual app persistence bridge also verifies local
undo of candidate-created mapped native-hook notes, literal retained
sidecar bytes, non-pumping dirty flag, exact source, and a subsequent
ordinary application Save with exactly the prior HLT stream (no deleted
note references). The optional native display fixture includes the exact
inverse and fresh-ID reinsert, with no assumption that ordinary Tk Ctrl+Z
records embedded-window actions. Native display remains unavailable here.


### Experimental local-only opt-in lifecycle (29 Dec)

The guarded candidate is now connected to a default-hidden **SIP
(experimental)** menu in the actual barebones editor. No listener starts
when the editor launches or when the environment flag is set. Before
launch, an operator may explicitly set SPECTRAL_EXPERIMENTAL_TK_SIP=1
for a disposable workspace, then choose Start authenticated note-only
session from the menu and separately accept its local confirmation. The
controller is lazy loaded; ordinary editor startup is unchanged when
disabled. Native display verification remains pending; not a production
security or native GUI certification.

The controller fixes the actual widget .t.t, verified local named source
and open generation, actual app mappings, trusted ordinary showFile and
non-pumping dirty callback. It preflights exact bound disk source/
companion and editor operation state, rechecks the same path/generation
after the modal and before and after copying a random token to clipboard.
It starts the existing bounded Session and random 127.0.0.1 Loopback only
after consent, refuses concurrent legacy/other listeners. No save/source/
staged asset/other media permissions or general received evaluator. Native
note buttons use the actual app's normal appearance and fixed
spectral_note_menu_for_widget %W right/middle-click dispatch; no note
payload or pathname interpolated into an executable binding.

Stop note session revokes credentials, closes transport, retains the
latest locally guarded inverse while the same exact binding exists
(no live token/socket); Undo latest SIP note batch (local) may be used
after Stop if verified, not ordinary Ctrl+Z. Failed/stale/uncertain undo
does not fall through to text history. A separate watcher tracks app
document generation, explicit opt-in and session revoke/expiry; the
real app closes/discards controller when approved document close or exit
begins. Old token cannot address a new local session. An explicit local
Save stays ordinary guarded application Save and advances revision;
reopening invalidates old local grant. Clipboard failure closes the
candidate transport; no credential in status dialogs.

Test test_sip_tk_local_control.tcl is actual controller/Session/Adapter/
Loopback with real TCP and application-protected local hooks/model and
simulated clipboard/consent (not browser or local PC). Refusal of disabled,
declined, changed-document or stopped-during-consent, legacy conflict,
idempotent already-active start, old credentials, remote Save, clipboard failure, verified
literal annotation+fixed binding, stop actual port/release, local undo
after stop and reopen/expiry cleanup. Optional actual Tk
test_sip_tk_native_persistence.tcl now also exercises the controller with
real native Text/Frame and mocked local consent/clipboard. Cloud lacks
DISPLAY; no actual display test claimed. Keep disabled in ordinary
product releases pending native Windows/GUI verification; never fall back
to executing received JS/Tcl.
