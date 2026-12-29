# Tcl/Tk guarded source and HLT clipboard
**Ctrl+C / Ctrl+X** in the barebones editor and its secondary text panes
retain the two existing formats: literal STRING source and HLT rich
data. The old multi-cut captured and deleted each range in forward order
and appended the final HLT representation only afterward. That could
shift later ranges, lose rich data on a clipboard failure, and cut the
main .t instead of the selected popup.

The revised workflow captures widget-specific ordered ranges, checks
plain source against HLT T records and verifies all selected embedded
image/window records before publishing. Tk's synthetic terminal newline
is excluded from source and deletion bounds. Actual source final newlines
are retained. The HLT serializer has a specific clipboardCopy option: it
does not serialize temporary selection tags and need not remove selection
from the live widget. A single media M record is prefixed with a valid
empty T token so it cannot be mistaken for the existing M multi-range
clipboard wrapper. Both clipboard formats are written with literal values
and read back before any cut. Clipboard failure or changed source, rich
content, selection, widget identity, or read-only target refuses deletion.
Explicit Ctrl+Alt+C still copies source only.

A verified cut retains one complete latest source/HLT capture in memory
(no raw content logs, no new disk writes). It deletes ranges from the
correct widget in descending order, checks unchanged remaining ranges
and independently verifies exact expected source and ordered embedded
item identities after each removal. If native deletion fails, stops or
is not verified, it reports the number of verified deletions and retains
the recovery data. **Edit → Recover last cut to clipboard** recopies
that latest capture so it can be pasted locally even after the system
clipboard changed. References in HLT still require their referenced
local sidecar files; the recovery is in-memory, not a durable archive.
No native rich undo/atomic rollback guarantee. Existing native undo
separator attempts remain, with actual Tk behavior still to verify.
No added SIP command, remote Save or source privileges.

Headless tests exercise the actual production commands and HLT serializer
with a disposable independent widget/clipboard model, including terminal
sentinel, literal text, known/missing embedded records, wrong-widget
regression, clipboard failure/readback, stale selection and partial
deletion recovery. Native Windows clipboard ownership and real Tk
text/window undo still require desktop tests.

```powershell
node check-spectral.cjs --tk --optional-only
```
The default full core also includes the new model tests. Actual native
Tk GUI prerequisites remain unavailable in the development cloud.

## Explicit Copy To Spectral / Paste From Spectral

The legacy menu commands still use exactly one STRING representation
containing Tcl-list HLT data, not executable Tcl or the ordinary HLT
multi-selection wrapper. Copy captures all selected source and rich
records first, joins disjoint ranges with a literal T newline, checks
the source projection, restores the previous embedding flag even on
failure, and verifies one clipboard publication. Full-document
background/font settings and temporary selection tags are not copied.
A failed capture leaves the original editor and existing clipboard
unchanged; an OS clipboard publication failure may have cleared or
partially replaced the clipboard, but never modifies the editor.

Paste is now **insertion at the caret**. If there is a selection,
clear it and place the caret explicitly before pasting; it will not
implicitly replace source or rich content. Empty/unavailable input
never deletes a selection. This conservative rule remains until
native rich replacement and atomic undo are verified. Plain text is
inserted literally; recognized HLT data must pass complete structural
and embedded-payload preflight before restore. Ambiguous plain text
starting with an HLT token can be pasted literally with Ctrl+Alt+V.
Malformed HLT, referenced external files, global document settings,
external hyperlink mappings, external bitmap styles, and active
generator/verifier controls are refused rather than partially
restored; use the appropriate deliberate local editor/file workflow
instead. Inline text, compatible styles, notes/comments, embedded
images, audio and file attachments remain supported. Existing
destination style definitions must agree exactly so that pasted
styles cannot silently change earlier content.

A rich restore is strict. There is no fallback to plain text after
a restore has started. The editor identity, caret, source and ordered
glyph inventory are checked before insertion; the result is checked
against the expected literal source and surrounding embedded item
identities/count. The caller restores its previous update-frozen state,
and the restore skips its final event pump in this narrowly scoped
mode. This does not certify all native Tk callbacks or a transaction
rollback. If mutation or readback fails, review the possibly partial
result before saving. **Edit → Recover last paste input** recopies the
original STRING input from memory. Newly allocated embedded sidecars
are recoverable, not deleted on failure. No canonical file write,
remote grant or native undo guarantee is added.

The new headless test loads real copy/paste, HLT preflight, restore,
serializer and sidecar writer against a deterministic model and local
disposable files; native clipboard, Tk layout and undo remain separate
Windows checks.

## Ordinary Ctrl+V and multi-selection paste

Ctrl+V remains HLT-first, Ctrl+Alt+V remains literal STRING-first
(with existing fallback to HLT only when STRING is empty/unavailable).
A nonempty but invalid rich stream is now refused before mutation,
never silently retried as plain text or image. Complete HLT records
and all subrecords of the legacy M multi-selection wrapper are
preflighted before insertion. A valid individual M media reference is
recognized as a single record, not a multi-selection. Ordinary HLT
references must be existing absolute local sidecars; obvious UNC,
home-relative, Windows device/stream paths and unsupported active
controls/external mapping/style records are refused. Reference mode
retains existing links to sidecars; it is not a promise that external
sidecar bytes cannot later change. Native mapped-drive identity is
not independently certified. Use Copy To Spectral for portable embedded
content where supported.

The actual editor identity/caret/source/embedded inventory and
selection are captured before the clipboard read. HLT is restored
strictly and literal source and surrounding item order/count are
checked after each insertion. A partial or unverified rich insertion
stops immediately; no plain/image fallback and no deletion. Recover
the captured input through **Edit → Recover last ordinary paste input**.
This reconstructs the literal source representation from the captured
HLT where applicable; it preserves the complete original HLT stream.

For a legacy M multi-row clipboard, the editor verifies that each
single-line item has an existing row and column before any insert.
Multiline records within a multi-row payload or missing destination
columns are conservatively refused instead of auto-padding unrelated
source or inserting into earlier pasted text. Paste these individually
at the intended carets. Ordinary multi-selection paste reads the
clipboard once, checks the editor again after the selection dialog,
and inserts the same single captured item at the original disjoint
selection starts in descending order. It does not replace selections.
Multi-row HLT/image payloads at multiple selections are refused for
now; use one caret or explicitly paste items separately. A changed
document or partial/uncertain mutation stops the remaining insertions.
The previous update-frozen state is restored. Source and item count
proof is logical Tk text, not native undo/atomic rollback.

Only absent/empty HLT and STRING can reach the existing local image
helper. Its editor state and resulting source/item count are checked;
native clipboard image acquisition/desktop callbacks still need
Windows testing. Existing Vim-style p/pn commands additionally move
the caret or add a newline and repeat paste; these are not yet
certified by the ordinary clipboard transaction guard.

Cloud headless tests now use an independent line.column model including
newline and embedded cells and the actual strict HLT restore. Native
Tk editing, selection/index geometry and undo remain distinct checks.

## Legacy quick commands yy/dd/p/pn/yp

The quick command palette's yy and dd now share the verified rich
range capture and reverse-cut machinery used by Ctrl+C/Ctrl+X. They
do not change the native selection merely to serialize explicit
ranges. No argument (or 0) means the current logical line. A positive
count includes that many lines starting at the caret; a negative
count includes the preceding count and the current line. For explicit
pairs, integer line endpoints are inclusive; canonical
line.column/line.end and literal end specify character
boundaries (exclusive end), with integer endpoint shorthand retained.
Ranges must be ordered, disjoint and within the document. Mixed
whole-line/character pairs in one request, malformed numbers, or
unavailable lines/columns are refused instead of clamped silently.
The real terminal LF is retained if selected; Tk's synthetic newline
is excluded. Empty terminal selection does nothing.

Whole-line copy/cut concatenates its actual selected HLT records and
source text, including actual line separators only. It publishes a
separate additive SPECTRAL_LINEWISE clipboard type with a versioned
process-local nonce and stores the exact matching HLT and STRING in
memory. The nonce is a binding, not an authorization or cryptographic
security token. HLT and STRING formats are unchanged and both must
read back exactly, as must the marker, before any cut. On Windows
the clipboard freshness wrapper also gates that custom type on
native ownership. If the platform cannot verify the custom type, a
linewise cut is refused, not downgraded. Multi-range character copy
preserves the ordinary M wrapper/STRING representation. The same
last-cut recovery menu preserves linewise intent where applicable.
Clipboard publication might overwrite/clear contents on failure, but
never deletes source before verification. Partial native deletion is
reported and the full captured rich/plain data remains recoverable.

Quick p/pn use one captured clipboard input, and apply line-after
placement only if the local exact HLT/STRING and current marker agree.
Ordinary Ctrl+V always ignores the marker and inserts at the caret.
Unmarked data (even when ending in LF) also uses caret insertion in
quick p. An unverified/foreign marker or unavailable matching marker
refuses quick paste; Ctrl+V remains available for explicit caret
insertion. This avoids guessing intent from the second-last character
or adding an invisible sentinel to source. Cross-process marker
verification is deliberately not claimed. At EOF or for a copied line
without final LF, the necessary intentional separators are part of
one verified insertion plan, including repeat operations. No
preparatory newline, clipboard reread per repeat, or fallback after
partially failed HLT restore. The count is 1–128 with a 16 MiB proof
budget; repeat of a multi-row character envelope is refused rather
than guessed. yp only pastes after verified yy success. Partial
paste keeps the original captured input and its linewise intent in
the ordinary paste recovery menu, not a reconstructed failed repeat.
No automatic Save or new SIP capability.

Native OS custom clipboard type/clipboard ownership, true Tk
line.column/embedded item geometry and native undo remain Windows
checks; the cloud tests execute actual production procedures and HLT
serializer/restore with an independent multiline Text model.

## Direct (non-yank) deletion and line filters

The direct quick-palette commands del, delline, dellines, keeplines
and delete_empty_lines now use the same verified reverse range
deletion as cut, but **do not read or write the OS clipboard**.
The original source projection and rich HLT capture are held in
a separate last-direct-deletion memory recovery. The explicit Edit →
Recover last direct deletion to clipboard command recopies that data
only when requested, including linewise intent for complete lines;
the prior last-cut recovery remains independent.

- del: selected original ranges, or current line when no selection;
  positive explicit line count, zero no-op, negative direct count
  refused (use explicit ranges or dd for backward linewise cut).
  Canonical line/index pairs must be ordered, disjoint and within
  actual source. Delete in descending positions, never shifting a
  later requested range into unrelated source.
- delline regex: remove only matching logical rows touched by selection,
  deduplicate repeated same-row selections. Empty/invalid regex refused.
- dellines: selected logical rows or explicitly listed valid rows,
  deduplicate and sort. A half-open selection ending at column zero
  does not include the next row.
- keeplines: retain the requested/selected rows and remove the
  complement of real source logical rows. No requested/selected rows
  means refuse, not delete everything. Explicit invalid row means
  refuse the entire request.
- delete_empty_lines: remove whitespace-only source lines without
  embedded rich glyphs. A blank source line containing a note, image
  or media is not an empty editor line and remains. Report skipped
  rich-bearing lines. The synthetic Tk terminal newline is never
  included; an existing selected real separator is retained in
  recovery. Whole-line operations use bounded row/range proof budgets.

All targets are planned and preflighted before deletion. Verify exact
editor/caret/selection/source and glyph capture again before any
mutation, including after starting the undo boundary; check remaining
range evidence and exact post-source/item inventory after each native
reverse deletion. If native mutation is incomplete or unverified, stop
and retain the full input. No automatic restore, Save, or remote SIP
privilege. Native Tk undo/selection/tag behavior remains a separate
desktop check. Search-delete and destructive case transformations
are not changed by this checkpoint.
