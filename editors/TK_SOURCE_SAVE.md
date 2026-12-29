# Tcl/Tk ordinary source save integrity

A small but critical ordinary-save defect in spectral_on_barebones.tk
was independently reproduced against its actual saveToTextFile proc
with a headless Tk text-sentinel model and disposable file bytes.
The Tk Text widget contributes a mandatory final newline at index end,
even when the source file has no final newline. Saving get 0.0 end
therefore added an unintended newline, potentially rewriting an
otherwise unchanged file's line endings. The prior comparison also
used Tcl numeric-coercing !=, not exact string ne; numeric-looking
source such as 01 and 1 can compare equal despite deliberate edits.

The actual saveToTextFile now obtains 1.0 end-1c, excluding *only* the
widget sentinel and retaining real source whitespace/newlines.
It uses literal string inequality for comparing loaded file text.
When widget source equals current disk logical source, it does not
open the source for writing. It thus retains the exact original BOM,
CRLF/LF/mixed line endings, Unicode, true terminal newline or its
absence, trailing whitespace and modification time on unchanged
source, even when rich notes are edited.

test_tk_source_save.tcl extracts and tests the actual trusted editor
procedure without loading the whole Windows GUI. Before correction
23 of 25 assertions failed. After correction the headless tests must
pass, including deliberate numeric lexical edits and actual terminal
newline insertion/removal. The optional --native argument uses a real
Tk Text widget with two embedded note buttons; check-spectral.cjs
runs that as an additional --tk group. This is not actual GUI
certification unless the optional suite runs.

## Exact opened-source and rich companion guard (subsequent pass)

The ordinary application Open, Save, Save As and rich HLT save paths
now use spectral_tk_source_guard.tcl. Obtain exact raw bytes and
regular-file identity of both named source and normal source.hlt
before load, compare again after the actual load/legacy HLT merge and
overview, and verify the widget's logical source excludes only the
mandatory sentinel and equals the loaded source bytes' EOL projection.
If source/companion changed during open, load failed, projection differs
or source is unsupported, ordinary Save is disabled; a distinct
explicit local Save As can preserve the draft. The GUI must not mark
a failed save clean or close/reload/exit the only recoverable draft.
The older saveToTextFile helper retains the no-op/string-equality
correction; the ordinary Ctrl+S path now uses the stronger guard.

- Exact raw bytes (plus regular-file and real parent-directory identity where available) are
  compared to the opened or last verified saved version, even when
  same-size and same-mtime external edits occur. A pure timestamp
  change is not a source edit. Refuse before source or companion
  write on detected external drift, including a changed or newly
  created HLT. Recheck both immediately before local stage commit.
- Source stays untouched if its logical text is unchanged. Intentional
  edit planning finds exact common logical prefix and suffix without
  splitting a supplementary scalar; retain the original decoded raw
  prefix/suffix and exact UTF-8 bytes. Equal changed-middle EOL counts
  reuse old separators; a homogeneous changed-middle separator
  retains its style when count changes. New LF with no old separator
  inherits nearest predecessor, then successor, then LF. A changed
  middle with mixed separator count change is refused rather than
  guessed. Distinct local Save As can explicitly confirm normalization
  to LF, leaving original source alone. The current editor retains
  source BOM as literal leading character; unchanged BOM is preserved.
- Strict UTF-8 with no NUL, roundtrip checks, source <=16 MiB, HLT
  companion <=64 MiB; protected saver rejects nonregular/symlink
  final components and unsupported source. Stage locally with an
  exclusive sibling temporary file, verify exact bytes, preserve
  Unix file permissions, recheck original/companion and original parent
  directory identity even for newly named targets, rename and
  reread exact saved bytes. Never delete unproven temporary ownership.
  Windows parent/file identity and ACL/rename behavior are not certified.
  Portable Tcl rename
  is not an atomic compare-and-swap against an adversarial concurrent
  writer; the final recheck narrows but cannot eliminate that race.
- Source and HLT are two guarded local file commits, not a single
  filesystem-atomic pair. Existing trusted HLT serializer used with
  the verified named-file relative path base. If source succeeds
  but HLT fails or source drifts during HLT generation/replace,
  report source status and incomplete companion, keep editor modified
  and bound to the verified source result where available. Do not
  silently discard the draft. Actual no-op source write remains
  skipped. A sibling media path sharing a folder-name prefix stays
  absolute, not incorrectly truncated into a relative path.
- Save As to the same current name cannot bypass drift. A distinct
  native Save As destination is explicit local authorization; if its
  normal HLT exists, require separate local confirmation. On canceled
  or failed save, close/open/reload/exit guard preserves the current
  modified draft. Standalone HLT is not a named authoritative source:
  use explicit Save HLT File or distinct Save As; popup HLT loading
  does not rebind or incorrectly mark the main editor clean.

Tests: test_tk_source_guard.tcl (real files, exact byte/EOL/revision
plans, no-op and late/source/companion drift, Save As recovery,
partial uncertainty) also accepts --native for a real Text widget
with embedded note window. test_tk_source_guard_app.tcl exercises
the actual shipped local dispatch procedures with trusted headless
widget/dialog/HLT shims and real disposable files. Independent
audit_tk_source_guard.py validates strict UTF-8 outcomes and exact
mixed-EOL/BOM/astral edits against independent Python expectations.
No new network listener, no arbitrary remote Save or evaluation.
Native Tk GUI and actual Windows filesystem/HLT/media round-trip
require separate native verification; the native secure note
transaction and UI have not yet been activated.

The guard also maintains a process-local document generation for
future trusted note-session leases. Clearing, invalidating or
reopening the same named file changes this identity even when bytes
are identical; successfully selecting a distinct Save As target
also changes it. Same-name verified Save/Save As keeps the document
generation while exact source/HLT evidence records revisions.
A canceled or refused actual open or a secondary HLT popup does not
change the current generation. Standalone HLT cannot supply a
verified named-source generation. This adds no save or remote grant
authority; `bindingGeneration` is strictly an internal document
identity. Actual shipped dispatcher procedures have headless
regressions for these cases.

### HLT attachment integrity on save and reopen

Actual `hlt:save` previously converted an absolute mapped attachment
to a relative serialized reference, then used that relative filename
to **read** its embedded bytes. This could silently embed a different
same-name file from the process working directory. It now keeps the
actual mapped filename independent of reference formatting, normalizes
the read pathname, and embeds those bytes for N/C/V/G/F/M. Relative
reference mode is unchanged. Existing legacy relative mappings still
use their prior local path semantics; storing a resolved absolute map
is preferred, especially across Save As.

Actual `insertGeneralFile` (used by HLT restore for notes, attachments,
comments, verifiers and generators) uses a directly materialized
Button and fixed list-form `showFile` command. Literal path/symbol
characters never become a lazy script. It allocates a unique unused
local button name with bounded attempts, cleans only that new button
if placement fails, preserves the existing sidecar, and binds its
context menu immediately. This also makes materialized restored
notes compatible with the candidate protected-state inspector.
Embedded generator EG now restores its G label instead of C.

Actual embedded HLT file restoration (EN/EC/EV/EG/EF/EM) uses
exclusive fresh sidecar creation under the locally configured
folder, validates the archive-controlled extension as a bounded
single ASCII component, retries generated-name collisions without
overwriting any existing attachment, and compares exact binary
readback. Failed I/O/readback leaves the new file recoverable.
Embedded photo EI is still a separate legacy path, not covered by
this file extraction fix.

Main named/standalone HLT load now requests strictRestore: missing
referenced files/images, invalid/unrecognized or incomplete token
pairs, actual tag configuration/read/placement failures propagate
rather than merely logging status and marking the rich draft clean.
Safe interpreter/frozen state are cleaned on either outcome. A
partial main load stays dirty/unverified; ordinary source Save
cannot overwrite its original companion. Legacy paste/overview/
secondary popup still use their existing lenient restoration policy.
This is a fail-closed guard, not a new HLT format or a claim that all
legacy tag/media behavior is verified. Actual production GUI tests
remain necessary; unknown token data is preserved in the original
companion rather than silently committed away.

Regression `tclsh test_tk_hlt_note_persistence.tcl`: real shipped
serializer, restore, embedded extraction and button procs with
independent headless cell/widget model and real files including CWD
decoys, literal metacharacters and binary/Unicode note bytes,
reference/embedded roundtrip, generator identity, collision, safe
extension, strict refusal, exact source projection. Existing real
open/save dispatcher fixture additionally proves incomplete strict
HLT restore invalidates main binding and blocks ordinary Save.

For embedded F/M attachments the serializer now produces a portable
extension accepted by the extraction helper (extensionless files use
`bin`; an unsupported suffix refuses embedded Save rather than
writing an unreopenable record). Reference mode remains available.

### Literal attachment UI callbacks and new local notes

An actual Tk binding expands percent substitutions even inside a Tcl
list, and a delayed script constructed with an arbitrary path can
interpret brackets, quotes, dollars or semicolons when it runs.
Attachment filenames are therefore not present in the binding
scripts at all: note/media menu events identify only the actual
widget with Tk's fixed %W substitution. The handler reads the current
trusted local filename mapping, and actual menu entries capture
literal list-form arguments (including clipboard, editor/open,
explorer, note type, verifier/generator and trusted registered
context extensions). Healer replaces the old unsafe binding.
The tooltip lifecycle stores literal text by live widget, uses
fixed event and after commands, cancels stale deliveries and checks
a per-widget generation before showing or hiding; Destroy removes
the local text/timer. Recycled names cannot receive stale text.
A local path read resolves an absolute filename before Tcl open,
and Explorer launch uses a fixed executable with one selection
argument rather than a filename-interpolated pipeline.

Actual ordinary file and media insertion, text notes, the note dialog,
and legacy read-aloud media-button placement now use the same
materialized local note/media Button helpers. Unique names have
bounded collision checks; only a newly owned failed placement is
removed. Mapped paths are normalized, and the fixed Button click
commands and context menus use literal arguments. New actual notes
use exclusive fresh file creation and exact UTF-8 binary readback;
old note collision never silently overwrites existing content.
An existing note deliberately edited through its local dialog
retains the existing edit behavior, but its path is one literal
argument and normalized before open. Further stale-note edit/save
transactional protection remains a future task.

The multiline input dialog now calls a fixed locally selected
callback with a single literal clientdata value (or no value when
empty), matching all existing built-in callers. It no longer
interpolates clientdata into the OK button's script. For external
local plugin authors, pass a scalar clientdata value; multiword Tcl
script fragments are not implicitly evaluated as arguments.

`test_tk_literal_callbacks.tcl` uses actual shipped procs with
headless Tk stubs, real disposable note files, literal
brackets/dollar/quote/semicolon/percent/Unicode paths, delayed
delivery cancellation and recycled widget names, actual note/media
menus and registered callback dispatch, direct restored/local
buttons, collision/recovery, real dialog callback shape and
literal note read/edit and Explorer argv. Windows Explorer/native
tooltip/menu behavior still requires an actual GUI verification;
no native SIP grant has been enabled. Legacy explicitly user-run
verifier/generator functionality remains separate from typed note
commands and is not remotely granted.

### Strict literal HLT style, hyperlink and embedded data

Actual HLT P/E style records are now parsed as Tcl **list data**,
not sanitized and evaluated as Tcl script even inside a safe
interpreter: the widget receives one literal tag name and only the
known serializer style-option pairs. Malformed, unsupported and
duplicate options fail strict main restore; lenient older paste/
overview skips invalid style and logs it, never evaluates it.
Serialization uses literal list values and emits a style record at
the first tag start/end (including spans reaching the end), with
exact tag-name comparison. The shipped legacy P/E demonstration
files preflight successfully; unrepresentable malformed old records
are preserved by strict refusal rather than guessed. The adjacent
legacy STXT format is a separate path, not claimed hardened here.

HLT hyperlink bindings contain only a fixed event command with
actual widget and mouse coordinates, not an arbitrary tag name.
The handler resolves the topmost current hyperlink tag and passes
its target as one literal local navigation value; the event then
stops further dispatch. Explicit user link navigation is unchanged.

Strict main HLT opens preflight the complete token stream (known
token types, pair/metadata shapes, literal style, bounded portable
attachment extensions, canonical embedded base64 and actual named
reference paths) before widget restoration or attachment extraction.
Standard ASCII spaces/tabs/line breaks in base64 are accepted,
then strict decoding and exact standard re-encoding prove the
embedded payload, including zero bytes/empty payload. Corrupt or
noncanonical padding and discarded characters refuse, not
silently truncate. Legacy lenient non-main decode remains compatible.
No actual HLT restore safe-interpreter script/alias evaluator
remains. Missing doc-relative references fail even if a same-name
file exists in the process CWD; the actual HLT load folder takes
priority over the main document, and only media has the documented
document-local omitted .mp3 suffix fallback. Absolute regular file
references remain supported. External links are not fetched during
preflight. On successful embedded EI photo restoration, verified
rendered PNG bytes use the same exclusive local sidecar allocator,
so an image collision cannot overwrite another image; the actual
native photo and shrunk image are mapped only after placement.

Tests: real shipped headless HLT entrypoints, legacy P/E fixtures,
literal style/metadata and strict invalid token/base64/refusal,
CWD-decoy reference, named popup context, exact note/photo
collision/readback and projection, 256 literal tag/style cases.
Independent `python audit_hlt_base64.py` compares actual shipped
Tcl decoder against Python strict canonical re-encode oracle (3019
deterministic cases). Optional `tclsh test_tk_native_hlt_literal.tcl`
uses actual Tk Text/Button/photo plus roundtrip and invalid-data
preflight; blocked in current cloud at Tk load (no DISPLAY).
No actual native SIP grant or remote Save yet; native GUI proof
and uncertain local draft/undo integration remain required.

### Existing local plain note editing

The **Edit Note** context menu retains the exact byte revision and
regular-file/parent identity of the note as it opens the modal local
editor. It also binds the absence of a rich companion. If the note has
a rich companion, use **Open Note on Spectral**, not the plain-note
dialog. The existing dialog edits only the bound note. It excludes
Tk's synthetic terminal newline, so unchanged notes preserve their
exact bytes and timestamps, including UTF-8 BOMs, original line
endings, and absence of a final newline. For an explicit edit the
ordinary source-save byte planner reuses original separators; ambiguous
mixed-line-ending changes are refused rather than guessed.

An external edit, deletion, replacement or rich companion appearing
while the dialog is open prevents Save. The same conditions and the
live draft are checked again immediately before the verified local
sibling-temp replacement. The dialog remains open on refusal, with
your draft intact. Copy the draft before closing and reopening the
changed note. An unconfirmed replacement is reported as such, and
that dialog's save token is revoked rather than automatically retrying.
The source guard is bounded, strict UTF-8 regular local files only;
a final concurrent race cannot be fully excluded using portable Tcl
rename (the same boundary as ordinary source Save). No remote edit
or Save permission has been added.

Core regression: test_tk_local_note_guard.tcl drives the actual
dialog callback with real disposable files. The optional
test_tk_native_local_note_guard.tcl uses an actual native Tk Text
widget with a test modal driver and is included in --tk. The native
Windows display and replacement behavior require native testing.

### Legacy STXT archive versus HLT and live HTML export

The older STXT archive uses a Tcl list of triples. It is no longer
evaluated as Tcl code. Existing command-shaped tag configuration
and mark-gravity triples are parsed strictly as literal list data
using the same style-option allowlist as HLT. Duplicate conflicting
definitions, unsupported commands, invalid/out-of-range indices,
unknown records, file-backed bitmap stipples, and unsupported
rich navigation reject the import before the live editor changes.
Tag values/names are not stripped of brackets, quotes or backslashes.
A disposable, unmapped native Text first verifies contiguous text,
styles, ranges and marks (including legitimate overlapping ranges).

STXT persists **plain text, literal styles and marks** only. Old
window/image records name live Tk objects, not self-contained media.
They cannot be safely reconstructed from a file. Use the portable
HLT workflow for multimedia, notes and rich navigation; an STXT
archive containing old live handles is refused intact, not silently
stripped. A live HTML export still gets the original compatible
tag/style triples and live media handles from text:save; it no
longer emits embedded-window creation scripts. This pass does not
claim a comprehensive HTML presentation/escaping audit.

A new STXT archive excludes Tk's terminal sentinel. Existing old
archive text is reproduced as stored: old archives may contain an
extra terminal newline and there is no safe way to infer whether
that newline was intentional. Archive Save checks portability
before writing, requires a separate file rather than the current
named compiler source (including aliases), captures the output
revision at selection, and uses the verified local sibling-temp
guard. The source editor is not rebound by an archive Save.

For a main-editor STXT import, preflight precedes the existing
Save Modifications? confirmation. Cancellation keeps the current
text and source binding. On acceptance the old compiler-source
binding is revoked and the imported STXT is an untitled, dirty
draft. Ordinary Save therefore asks for a new filename instead
of silently overwriting the old compiler source. A compatible
previous plain/style draft is staged for rollback on an unexpected
live-toolkit error; a secondary rich editor with no portable
rollback is refused. A main import after explicitly accepting
replacement cannot guarantee a native atomic widget swap; if
live restore and rollback fail, the draft stays untitled/dirty
and the old disk file remains untouched.

Core test_tk_stxt_literal.tcl uses actual shipped procs, a headless
Text model, and disposable archive files. Optional native
test_tk_native_stxt_literal.tcl validates actual Tk Text behavior
under --tk, independently of the full native application runtime.

### Legacy Tcl HTML plain-text and ordinary style projection

An exported compiler-source character remains text, even if it
looks like an HTML entity or markup. Literal ampersands, angle
brackets and CR are encoded once; no template whitespace is
introduced at the beginning or end of the plain/style editor
projection. A comment prevents the HTML PRE leading-newline rule
from stripping the first real source newline. NUL is refused
rather than silently replaced.

Ordinary style classes have an injective safe identifier mapping.
Familiar safe identifiers remain the same; punctuation, spaces,
leading digits and reserved encoding-prefix names map to a
distinct UTF-8 hex-based class. The CSS rule, span class and
comment/generator/verifier style-selection reference use the same
mapping. Native tag priority is retained in the recorded order
and each export starts with a fresh style table. Font-family
strings, numeric dimensions and supported colour/decoration
values are serialized in constrained CSS; unsupported native
style options (including elide) do not crash the exporter or hide
compiler source. Default font/colours and document title are
also safely serialized in their respective contexts.

The actual full legacy exporter test and independent HTML parse
cover literal source plus ordinary styles, including adversarial
style labels and font values as data. This is not a comprehensive
rich HTML security audit: legacy navigation/link/inline handler,
media path and note markup contexts still need dedicated escaping
and source-projection review. No Windows/browser GUI result is
claimed from the headless cloud test.

### Legacy HTML rich navigation and literal URLs

Code under a direct link tag is now still the original code.
A valid HTTP(S) URL is clickable without substituting the word
"link" for its text. Invalid, oversized, credential-bearing or
otherwise unsupported URLs, and link ranges containing nonportable
media, retain literal source as inert styled spans. Intersecting
link ranges do not produce nested HTML anchors or pick a winner:
overlap is marked inert and unambiguous fragments remain linked.

Target names are literal data; familiar safe IDs are retained,
while unsafe/reserved names receive an injective encoded ID.
Crossing ordinary styles and targets use grouped target fragments
with one anchor ID, and the fixed selection handler compares
literal group attributes. Duplicate target ranges for the same
name are ambiguous and get no active anchor; a missing/invalid
local reference remains visible as inert source. Local grep-line
navigation validates a positive decimal line and uses grouped
line fragments without inserting new source characters.

External navigation uses quoted/escaped attributes and a fixed
handler with data attributes. Relative and absolute local file
paths are URL encoded; network schemes/UNC and unsafe metadata
paths are inert. A walkthrough embeds only referenced local
files, keyed by a safely serialized JavaScript string in a
null-prototype map. Embedded source grep preview uses DOM text
rather than an interpolated program. For navigation behavior in
older documents with unsafe target IDs, re-export the referenced
document using the same version.

Tests exercise the actual full legacy exporter, literal URLs,
unsafe attributes, overlapping/split targets, existing/missing/
duplicate IDs, local/foreign grep, exact source and a generated JS
contract in an isolated local VM (not a browser GUI). This scope
does not yet fully secure all legacy media filenames, HTML note
popups or embedded external HTML execution: the old walkthrough
HTML popup still executes existing embedded scripts, although
the selected tag is no longer interpolated into executable code.
Treat untrusted rich external HTML as untrusted until that
separate viewer/asset audit is complete.

### Source-neutral multimedia and inert local note previews

Legacy Tcl HTML export represents each note and media attachment as
an inline noneditable rich atom, not actual text inserted into the
underlying code. Labels shown with CSS and accessible aria-label/title
are not text children. The media index is outside the editor. Actual
web-compatible note-button + data-message carries the original
base64 note bytes; spectral-attachment carries typed media or inert
download data. Image elements accept recognized raster signatures;
unsupported/invalid raster (including SVG in this legacy path) and
non-UTF8/binary payloads preserve exact bytes as explicit downloads,
rather than attempting lossy text decode or unsafe active markup.

Each local asset is read as an exact verified regular file, not a
Tcl open pipeline. Embedded MIME is from a fixed type map rather than
an arbitrary extension string. External copies use safe generated
content-keyed filenames; length/CRC is only a filename hint, with
exact bytes checked before reuse and a distinct suffix on collision.
Copies must not overwrite existing files; exact existing asset is
reused unchanged. Original names remain literal escaped download
labels. External HTML notes receive inert binary download paths,
not active HTML navigation. No media or note handler contains raw
payload, filename or script interpolation.

HTML note and external walkthrough popups no longer evaluate embedded
scripts or put arbitrary markup in a live DOM. A detached template
parses data; the popup builds a bounded allowlist of ordinary text,
table and static media elements, with safe class/ID/group attributes
and restricted style properties. Original scripts, events, forms,
frames, remote resources and interactive embedded controls are not
executed; the popup states that it is read-only and offers an exact
download of the original embedded bytes for explicit trust review.
Embedded raster/audio/video data can be displayed safely in typed
elements; unsupported or remote media is visibly omitted in preview,
not erased from the original. Target range selection is retained on
mapped IDs. TSV cells use literal textContent rather than HTML.
Browser-side source/media dispatch validates encoded data and only
allows typed data URI or generated local asset URL.

This is legacy Tcl exporter/viewer hardening, not a claim that every
other historical HTML rendering path is secured. Tests drive the
actual exporter, isolated generated JS with an independent inert
DOM model, and the active web semantic reviewer. Independent parsed
embedded and external rich outputs retain exact compiler source.
Native visual popup behavior, Windows replacement/download behavior
and browser CSP limitations still require real platform testing.
