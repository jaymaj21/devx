# hltdiff User Guide

## Overview
`hltdiff` is a Tk-based visual diff and merge tool derived from `tkdiff` and extended to support Spectral HLT (`.hlt`) files.

When you compare `.hlt` files, `hltdiff`:
- restores rich HLT content for display in each pane
- computes diffs using a plain-text projection of that content
- lets you choose merge output per diff chunk

## Start hltdiff
Common invocations:

```bash
hltdiff.tcl FILE1 FILE2
hltdiff.tcl FILE
hltdiff.tcl -conflict FILE
hltdiff.tcl -rREV FILE
hltdiff.tcl -rREV1 -rREV2 FILE
hltdiff.tcl -a ANCESTORFILE -o MERGEOUTPUTFILE FILE1 FILE2
```

From this repository, the Windows build script is:

```bat
build_hltdiff.bat
```

## Main UI Model
- Left pane: file/revision 1
- Right pane: file/revision 2
- Current diff: highlighted chunk currently selected
- Diff navigation: First/Prev/Next/Last/Center
- Merge choice toolbar buttons:
  - `L` / `1`: take left chunk
  - `R` / `2`: take right chunk
  - `LR` / `3`: left then right
  - `RL` / `4`: right then left

Keyboard shortcuts in diff panes:
- `n` next diff
- `p` previous diff
- `f` first diff
- `l` last diff
- `c` center
- `1`, `2`, `3`, `4` merge choice

## Marking Diffs
Marking is a bookmark system for diff records.

How to mark:
- Move to the target diff.
- Click toolbar `Mark -> Set` (or menu `Mark -> Mark Current Diff`).

What you should see:
- A new marker button appears on the toolbar as `[N]` where `N` is the diff number.
- Clicking `[N]` jumps directly to that diff.

Clear marks:
- Clear current mark: toolbar `Mark -> Clear` or menu `Mark -> Clear Current Diff Mark`.
- All marks are cleared when a new diff computation is done.

## Merging Workflow
1. Navigate to a diff chunk.
2. Pick `L`, `R`, `LR`, or `RL` (toolbar or keys `1`..`4`).
3. Open merge preview if needed:
   - menu `Merge -> Show Merge Window`
4. Save merged result:
   - menu `Merge -> Write Merge File...` (or Save button in merge window)

Notes:
- Merge choices are per diff chunk.
- The merge preview is based on file 1 plus your selected per-chunk choices.
- If you provide `-o outputFile`, that output path is preselected.

## HLT-Specific Notes
- Files ending with `.hlt` are parsed as serialized rich text.
- Diffing uses a plain projection of HLT content so structural widgets/media do not break text diff.
- If an HLT stream is malformed, hltdiff falls back to raw text display and reports warnings.

## Troubleshooting
- "Mark button does nothing":
  - Ensure at least one diff exists (`status: X of Y`, with `Y > 0`).
  - Mark creates a `[N]` button in the toolbar; look for it near the right side.
- "Merge buttons do nothing":
  - They only apply when a current diff exists.
  - Open `Merge -> Show Merge Window` to inspect the resulting merged text.
  - Use `Write Merge File...` to persist the merge result.

## Lossless rich-atom review and merge projection

The rendered review now retains exact raw key/value evidence for
materialized rich atoms, separately from the rendered thumbnail or
decoded note and resolved local reference. Full rendered HLT save
and segment extraction use the same material-token exporter.
Image segments are included alongside text and embedded windows;
the Text widget's synthetic terminal newline is excluded from a
whole rendered save. An unmapped native window/photo that cannot be
verified refuses rendered serialization instead of silently vanishing.

Unknown record types, external-link metadata, corrupt embedded
payloads and missing/unreadable image references become visible
**Opaque** buttons (literal preview; full raw token retained).
No unknown payload executes. Canonical embedded base64 is required
to display the decoded content (ASCII wrapping whitespace allowed);
invalid records stay opaque, and valid records retain the exact
original raw base64 and metadata for export. Existing local file
references preserve their literal original token in same-folder
exports; an explicit different output target rebases known
references from their original document folder, never from a
sibling directory with a similar prefix. Raw left/right merge
choices preserve the original side's path provenance and rebase
again only when writing to the explicitly selected output folder.
Opaque unknown types are not interpreted or rewritten.

Review placeholders include a compact payload-aware identity.
CRC/length is only a grouping aid; an exact in-memory evidence
table disambiguates even actual collisions and is shared across
the sides of each comparison. Different embedded payloads now
produce different review markers even when surrounding code is
identical. Known relative references include document context
without fetching external file contents simply to compare them.
The label contains no extra source newlines. This synthetic
projection is not compiler-visible code and is never write-back
authority: retained exact raw tokens are. A reference-content
change at the same unchanged path is not detected by this
projection; raw serialization-only differences may be visible.
Style-only comparison and crossing-span handling still need
further semantic review work.

The headless `test_hltdiff_semantic_view.tcl` exercises actual
shipped diff/restore/save/segment and raw merge choice procs with
real disposable files and a native-cell model, including a real
CRC collision, image/opaque exact roundtrip, invalid payload,
reference origin and output rebase, missing image, no sentinel
and refusal of unmapped material. Optional native wish fixture
`hltdiff_tests/test_hltdiff_semantic_view_native.tcl` tests actual
Text/photo/window roundtrip. Cloud without wish/display cannot
certify it; run the existing native HLT diff test runner on a
real Tk installation. Actual diff-renderer P/E legacy style
script evaluation is a separate pending hardening step, not
certified by these material-token tests.

### Literal styles and overlapping ranges

The independent HLT diff renderer now parses P/E style records as
literal Tcl lists with the same 20 supported tag-option names as
the main editor, not as sanitized executable scripts. Duplicate
options, malformed lists or unknown options refuse a verified
render. Whole rendered save writes exact list-form style attributes
at the first tag transition and closes active spans at true source
end without adding the synthetic Text newline. Tk supports
overlapping tag ranges: a fully closed A-start, B-start, A-end,
B-end sequence is legitimate, not an HTML-nesting error. The
validator tracks exact active tag identities. On legacy input a
range continuing to end is valid in the renderer; canonical
output closes it. Healing only adds unambiguous final closures,
never trims an unknown odd token, invents missing openers or
shortens a legitimate crossing range.

The line diff now uses a style-aware **review projection** with
literal effective tag-configuration markers at the actual tag
range start/end. Native material-only/source projection remains
separate and exact. Identical source with a changed highlight or
tag style is detectable in review; ordering equivalent option
pairs alone is not a visual change. To prevent a raw merge from
globally applying an incompatible last definition to an unrelated
earlier range, conflicting values for the same tag option across
selected fragments refuse merge output before destination write.
Resolve the conflicting style explicitly in the retained raw
evidence. This is not yet automatic multi-side style synthesis;
global BG/DF/default changes, distinct definitions of disjoint
options and full style provenance need further review support.

Invalid raw/style render is marked unverified. The raw source can
be displayed for inspection but cannot be silently converted into
a replacement HLT by rendered Save. An unverified source side
blocks merge output; a successful verified render clears the flag.
Headless real-proc tests cover literal style values, crossing/end
ranges, safe refusal, style-only review markers and an actual
conflicting merge that preserves an existing destination. The
optional real native fixture now checks overlapping Text tag
ranges and literal styles too; native wish/display remains
unavailable in the current cloud. No source file is modified by
review projection and no HLT style script is evaluated in the
actual HLT diff renderer.

### Raw merge is the reviewed result, not a disposable preview

The left-hand raw merge pane is authoritative when writing HLT.
You can correct style conflicts or edit a literal/opaque token
there, then Save. Save never rebuilds the automatic choices,
heals an invalid draft, or silently substitutes a rendered
fallback. Invalid span/style structure blocks Save and leaves
the raw draft in place. In the same directory, the entire raw
pane is written (without Tk's synthetic final newline); a
different output directory rebases known file references.
An empty valid HLT stream is an intentional empty result.

The right-hand rendered pane is independently editable. An
exact semantic serialization of the verified rendered preview
is compared before Save, refresh, or choice changes. If it has
unsynchronized edits, use **<--** (rendered to raw) before Save.
A clean rendered pane never overwrites newer raw corrections.
**-->** refreshes from raw. If both panes have changes, explicit
sync offers a default-No choice about which draft to replace;
copy the other draft first if needed. Rendered-to-raw sync is
a deliberate native reserialization, not a byte-identical raw
round trip; use the raw pane for metadata not represented on
screen. Invalid rendered fallback is read-only.

Changing a left/right/both choice after manual raw edits asks
before replacing the reviewed draft; cancellation also keeps
the prior choice. Rediff, a new comparison, and ordinary Exit
confirm discarding unsaved review edits. Save & Exit only exits
after a successful write, not after a cancelled chooser or
invalid raw draft. This pass does not yet guard the output file
against external modification or give an atomic stale-target
write guarantee; that protection is a separate next step.

### Review revisions and safe output in HLT/mixed comparisons

An HLT comparison now captures the exact local bytes and regular
file/parent identities of left, right, and any ancestor before
review. It builds choice chunks from those captured bytes and
rechecks the current files before accepting a choice or writing.
The external diff sees a temporary copy of captured raw input
where needed, not a later on-disk revision. If an input changes
outside Spectral, the reviewed draft remains available; recompute
the comparison before saving. Keep/copy deliberate draft edits
before abandoning the review.

For an HLT output choose a distinct **.hlt** file, never a
compiler-visible ordinary source or an alias of a compared input.
A fixed output specified with the comparison is captured before
review; a Save chooser binds a newly selected destination. A later
external edit, deletion/replacement or absent-to-created collision
refuses Save. Selecting a different output is allowed; choosing
the stale same path again does not reset its revision. A fresh
comparison can establish a fresh baseline. Symlink/nonregular
output and hardlink aliases of compared files are refused.

Guarded writes stage and independently check exact candidate
bytes in a private sibling temporary file, recheck inputs, live
draft and destination, then replace locally and verify the
result. An identical candidate is a true no-op, not a rewrite.
Portable Tcl rename is not an OS-level atomic compare-and-swap:
a race in the final interval is not mathematically excluded.
Unconfirmed replacement revokes the review; keep the draft open
and inspect the local files instead of blindly retrying.

In a mixed comparison ordinary code is imported as literal T
text, never parsed as Tcl list/HLT tokens. Side Save in plain, HLT,
or mixed review checks every captured exact input revision and uses the
same protected local commit. An unedited native HLT side retains
the original raw bytes even if the renderer's serializer would
normalize unused style metadata/whitespace. A plain source side
uses the main editor's exact UTF-8/BOM/EOL planner. Successful
changed side Save invalidates old merge choices until recompute.
This guard intentionally requires bounded, exact UTF-8 regular
local files (no NUL); unsupported inputs are refused rather than
rewritten by guesswork. The guard now applies to plain-only, HLT
and mixed comparisons. Native Windows ACL/rename/display
behavior has not yet been independently exercised in cloud.
Unsaved edits in the left or right review side also block merge
choice generation and output, since those choices refer to the
captured inputs rather than the edited side. Explicitly save the
side, then recompute. Leaving the comparison prompts about unsaved
side drafts along with other review changes.

### Literal native comparator invocation

The two-file and both three-way ancestor comparisons now pass the
configured local comparator and filenames as literal process
arguments, not Tcl command strings. The General preferences diff
command and ignore-blanks options are Tcl lists. For example, a
trusted executable path containing spaces can be one braced list
element followed by ordinary options. Do not include a shell,
pipeline, redirection or background operator. File operands are
normalized absolute arguments; legal quotes, brackets, braces,
semicolons and spaces in filenames cannot become Tcl code.
The local comparator is still a trusted executable, not a sandbox.

The normal comparison protocol requires status 0 with no
differences/output or status 1 with complete standard normal-diff
hunks, no stderr, and bounded ordered line ranges within the
effective inputs. Unified/binary/brief/truncated or failed output
does not authorize a review. Captures are owned local temporary
files with bounded reads (128 MiB stdout, 1 MiB stderr); input
operands are bounded to 128 MiB/two million logical LF records
and at most 250000 hunks. These read limits do not limit the
trusted child process's own CPU, elapsed time or disk usage.

All three comparisons must succeed before a three-way review can
be sealed. A failed comparison invalidates prior choices and
blocks side/merge writes. Raw HLT rendering warnings likewise do
not authorize writing. The GUI remains open with an explicit
failure instead of treating a tool failure as no difference.
Revision retrieval also uses its own literal-argument boundary (see below).

The core test uses actual local subprocesses, literal filenames and
real normal diff when installed in PATH, plus an independent
headless driver of the actual rediff procedure. Windows GUI
operation and packaged comparator configuration need native checks.

### Revision retrieval without executable command strings

The legacy revision adapters now construct literal local argv lists
and use the same owned output-capture process boundary as the actual
comparator. The obsolete string-evaluated run-command/die-unless
path was removed. Revision arguments are literal and cannot become
leading options or Tcl exec operators. The selected executable is a
trusted local tool. Nonzero status never writes partial output into
a revision input; successful raw bytes are checked and committed
only to the previously allocated empty owned comparison temp.
Existing comparison identity is not rebound on failure. Successful
VCS diagnostics on stderr are kept separate from revision bytes.
Previously allocated failed-attempt temps remain registered for
cleanup.

Local Git detection supports nested directories and worktree .git
markers, independent of process cwd. BASE/default means the index
(as before); explicit revision means a single repo-relative Git
blob specification. Git show uses no pager/external diff/textconv,
and output stays exact binary bytes (including CRLF, Unicode, NUL
and missing final LF). No checkout, add, commit, push or branch
switch is performed by revision retrieval. Hg/SVN local markers
also use their literal repository/operand paths; literal SVN @
filename gets an empty peg suffix. Explicit SVN URL and Perforce
depot references retain existing user-selected functionality,
not a cwd network probe. ClearCase predecessor lookup compares
literal history paths; explicit ClearCase revision retrieval is
refused instead of mislabeling the predecessor.

CVS/SCCS/RCS/PVCS/BK/Perforce/AccuRev/legacy revision backends retain
their command shapes as data. Their argv was tested with local
fixture specs, not live services. PVCS's historical CR-CR-LF repair
changes only that exact sequence, preserving other bytes and final
newline state. Real local Git and literal child tests verify actual
retrieval and unchanged index/working tree/HEAD. Windows packaged
tool paths, other real VCS backends and native GUI need platform
validation. Historical HLT captures now preserve rich document type; a
suffixless backend predecessor is classified by its explicitly
bound original locator, not a temporary filename or a title.
The original locator, requested revision and backend are captured
with the exact review; drift or ambiguous provenance refuses.
Default merge filename derives from the original basename.

Self-contained historical HLT (embedded images/notes/media and
material text/style) can be reviewed and merged to a distinct HLT
output. External file references (I/M/N/F/C/V/G/EXT) in a historical
HLT are deliberately **unresolved**: the current working tree and
the capture directory are not evidence of the historical attachment.
The exact raw revision is shown; neither source or merge preview
will restore or dereference these external references. Review/merge
and side write are refused until a future explicit historical asset
resolution workflow. Ordinary current document references retain
their established local provenance behavior. This does not retrieve
any additional VCS data or re-anchor historical files automatically.

### Plain source and merge fidelity

Plain comparisons now read exact captured source snapshots. The
normal diff receives logical UTF-8 LF records (CRLF, LF and bare CR
map to logical newlines) so coordinates agree with the Text widget.
Both HLT projections and plain temporary operands use logical UTF-8 LF
regardless of native text translation. Their exact temporary identity and
bytes are rechecked before review sealing.
Physical newline-only differences are not presented as code changes;
unchanged input bytes remain intact. Alignment blanks are tagged UI
placeholders, never material source. If they are deleted or contain
anything other than their expected LF count, Side Save refuses and
keeps the draft. Genuine empty lines remain material. Unedited HLT
sides with alignment padding no-op exactly; for now, changed padded
HLT Side Save refuses until material exclusion is independently
verified natively. Use a reviewed HLT merge or the rich editor instead.

Plain merge choices now use the original captured physical line
records, not padded screen coordinates. The left-only automatic
result is the exact left input. A chosen right hunk uses exact right
records; unchanged logical lines retain the left physical spelling
(including when ignore-blanks is enabled). Left+Right or Right+Left
choices keep both sets of records in order without synthetic spaces
or terminal LF. If an unterminated record is followed by a separate
record, an explicit LF is inserted at the boundary. A CR-ending
record followed by a separate LF-empty record receives one extra LF
to prevent those two logical newlines collapsing into one CRLF.
A BOM remains literal source text; review any compound selection
that includes a BOM in a noninitial position.

The plain preview contains exactly the logical draft, with a separate
automatic physical byte baseline. Manual edits use the exact-EOL
planner; ambiguous mixed-EOL edits may be refused rather than guessed.
Changing choices confirms replacing unsaved manual edits. Save uses
the reviewed draft, not a regenerated result, including intentional
empty output and no final newline. Select a distinct ordinary output
(no .hlt suffix, no symlink/hardlink alias of input); fixed/chooser
output binding, stale-input/output/draft checks, local byte-verified
staging, and unchanged no-op now apply to plain merges too. Save a
changed source side explicitly, then recompute before merging.

The plain merge preview shows only its editable plain pane, not HLT
synchronization controls. A native Tk guard regression is included in
run_hltdiff_tests.tcl and can be exercised on Windows with --tk.

Cloud verification executes actual Tk-facing procedures and real
local file operations via a headless Text model and actual GNU diff
when installed. It does not certify physical Tk display/index/undo
behavior or Windows ACL/rename behavior.

### Document-level HLT metadata review

Document settings (BG background, DF default font) and all P/E
style definitions, including unused definitions and their first
tag-creation priority order, have a distinct review channel.
Current material/line comparison still uses original source and
active style/attachment coordinates, without invented header lines.
If only document metadata differs, Merge Preview opens and the
comparison reports differences even with no material hunks. The
metadata row and Inspect Metadata show the captured left/right
and, where present, ancestor document settings read-only. P/E
option order is normalized for comparison; ordered original raw
records are preserved in chosen output. Conflicting source BG/DF
or tag definitions prevent verified review instead of last-wins.

The default is left metadata for ordinary two-HLT comparison,
or the rich side in a plain/HLT comparison. In a three-way review
with only one side changed relative to the ancestor, that side's
document metadata is chosen. Divergent changes leave a visible
conflict and provisional left preview; Save is refused until
explicitly resolved by Use Left Metadata, Use Right Metadata or
Accept Raw Metadata (after reviewing/editing the raw draft).
Changing a metadata choice asks before replacing manual raw edits,
and checks that no changes occurred during the confirmation.
The raw pane remains the reviewed save authority after resolution.

Whole-left choice preserves exact captured logical HLT stream
when choosing the same metadata, including metadata-only docs,
empty spans and opaque records. Partial material merges attach
chosen global definitions once, retain definitions needed by
selected material, and refuse a conflicting tag rather than
silently recoloring all spans. The right document metadata
choice can be selected independently of right material hunks.
Historical references still use the unresolved external asset
protection described above. Raw metadata changes are intentionally
not a fake source-code line. Rendered edits also preserve original
unused definitions and untouched literal document settings via
the guarded reconciliation described below. Native metadata
regression is included in the optional --tk runner, not yet cloud
GUI verified.

### Rendered document metadata fidelity

A fresh source or merge preview resets its previous document's
background/font and document-specific tag configurations before
restoring the new content; the local tool defaults apply when
BG/DF are absent. Internal navigation/alignment/attachment tags
and selection remain separate. The reserved sel and hltdiff_*
names cannot be declared as material HLT tag definitions/spans;
ambiguous input is shown raw instead of silently dropping styles.

Guarded rendered evidence includes every actual native document
tag configuration in native priority order, even if currently
unused, plus actual background/font. A material-only rendered
edit therefore preserves the original raw ordered metadata
records, including unused P/E style definitions and omitted
BG/DF defaults. On explicit rendered edits the before-raw,
before-native and edited-native states are compared; only actual
observed changed global settings or tag options replace the
corresponding raw definitions. Untouched raw option spellings
are retained, and native tag deletion/addition must be observed
(not inferred from presence or absence of text ranges). A native
priority reorder or an ambiguous placement of a newly configured
existing tag refuses rather than silently changing priority;
use explicit ordered raw metadata editing to resolve.

This proof applies to actual HLT side Save and explicit rendered
merge-to-raw synchronization. A changed padded HLT side remains
read-only in-place until visual padding exclusion is proven.
Unchanged side Save remains exact-byte no-op. After an intentional
rendered edit the material token serialization may be canonicalized;
unchanged metadata pair values/order and compiler text are retained.
The raw draft is still the final authority, and stale source/output
checks and dual-draft confirmation remain in force. Native evidence
is distinct from raw source; the snapshot is updated only after
verified synchronization. Both sync directions recheck raw/native
state after modal confirmation to protect newer edits. Expanded
optional native Tk regression covers these behaviors; latest cloud
results exercise actual production procedures in a headless model,
not a native Tk display.
