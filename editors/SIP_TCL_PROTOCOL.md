# SIP/1 Tcl protocol validation foundation

**Experimental, headless parser, client and authenticated loopback session; not yet attached to the actual Tcl/Tk editor.**
The schema and intended client wire format are shared with the active
VS Code implementation. See the [complete insertion protocol](../spectral-protocol/Spectral-Insertion-Protocol-v1.md)
and [AI operator guide](../spectral-protocol/Spectral-AI-Command-Client-Guide.md).
The existing legacy `spectral_cmd_server.tcl` still evaluates received
Tcl; it is not the secure SIP listener. No JSON request should be
sent to that evaluator.

## New module

`spectral_sip_protocol.tcl` is dependency-free Tcl code. Loading it
defines procedures, not sockets, message dispatch or editor actions.
The adjacent `sip-v1.schema.json` is a byte-identical copy of the
shared published schema and the VS Code mirror. Keep all three equal.
This local, trusted schema is read lazily, never chosen by a request.

The binary-mode loopback listener passes exactly one frame of
**bytes** (with the NUL terminator removed), not an already-decoded
Tcl string:

```tcl
source spectral_sip_protocol.tcl
# bytes is the frame from a binary-encoding binary-translation channel
set request [::spectral_sip::parseRequest $bytes]
set op [::spectral_sip::data [::spectral_sip::field $request op]]
# The future application must switch on a fixed allowlist of op values,
# verify session token/grants/document/revision/content, then invoke
# fixed internal adapter procedures. Never evaluate $op or request data.
```

Parser result is an explicitly tagged pair `{kind data}`:

| kind | data |
|---|---|
| object | dict of decoded keys to tagged nodes |
| array | Tcl list of tagged nodes |
| string | literal Tcl Unicode string |
| integer | canonical safe integer spelling |
| boolean | 0 or 1, tagged boolean |
| null | empty value, tagged null |

This prevents the dangerous ambiguity between, for example, JSON
`"1"`, `1`, `true`, `"{}"`, an empty object and an empty array.
`field`, `kind`, and `data` operate on trusted parser-produced typed
trees, not arbitrary list-shaped text from a client. `readJson` first
validates original UTF-8 bytes (Tcl's decoder alone is permissive),
then parses strict JSON; max 1 MiB, depth 32, 50,000 value nodes.
Overlong/invalid UTF-8, NUL (including escaped NUL), BOM prefix,
unpaired Unicode surrogates, decoded duplicate keys, noncanonical
numbers (decimal/exponent/negative zero/leading zeros), unsafe
integers and trailing data fail closed. Scalar length accounts for
Tcl 8.6 surrogate pair internals; valid escaped supplementary
characters equal their direct UTF-8 representation. Tested Tcl
8.6.16 here; Tcl 9 and native Windows runtime remain unverified.

`parseRequest` additionally rejects unknown protocol version,
commands, fields and bad types/constraints in the shared schema. It
returns only a shape-validated tree, **not an authorized command**.
`isResponse` checks a parsed typed response. `canonical` deterministically
encodes a parser or locally constructed typed tree as JSON, with
sorted object keys (valid SIP keys are ASCII); use explicit
`encoding convertto utf-8` for wire bytes. The parser uses no
`eval`, `subst` or `uplevel` of received data. Interpolation-looking
content such as `[exec ...]` and `$variable` is literal data.
Malformed requests report Tcl errorcode `{SIP BAD_JSON}`,
`{SIP BAD_REQUEST}`, `{SIP BAD_VERSION}` or `{SIP LIMIT}`.
Unexpected local schema/runtime error must fail closed, not be
reinterpreted as a legacy script or exposed to the peer.

## Tests

From JMWrap:

- `node test_sip_protocol.cjs`: actual Tcl parser vs actual Node
  parser/validator/encoder; 5660 exact outcomes and canonical
  frames, 484 valid/5176 rejected, 44 published directions,
  recursive missing/extra/type mutations, invalid UTF-8/surrogate,
  scalar length, familiar indexes, explicit complexity boundaries,
  and literal Tcl-script-looking content. Uses test-only hex
  record driver `test_sip_protocol_driver.tcl`, not a listener.
  Included in `node check-spectral.cjs` as one additional core suite.
- `python audit_sip_tcl_utf8.py`: independent Python strict UTF-8
  decoder/JSON string reader checks all one/two-byte string bodies
  plus selected boundary combinations for every three/four-byte
  lead class: 103,662 exact results, 12,973 accepted, 90,689 refused.
- `../SpectralHtmlEditor/Spectralweb_vscode/test/audit-sip-schema.py`
  compares 5,056 request/response shapes with the independent
  Python Draft 2020-12 validator, Node, and Tcl.

No tcllib `json` or `sha256` needed at this stage; both unavailable
in the cloud. The new headless session and one-frame-per-connection loopback
modules are documented in SIP_TCL_SESSION.md. They implement a strict
authenticated note-only foundation through a trusted mock adapter.
Actual Tk widget transaction rollback/recovery, local opt-in UI,
confirmed Save and production activation remain pending. Never silently
fall back to the legacy evaluator. Both dedicated Node and Tcl clients
speak the existing VS Code listener and the headless Tcl fixture.
See COMMAND_CLIENT.md and the AI operator guide.

Tk native note creation needs a separate source-integrity review.
The prototype `insert_note_button` writes sidecar files and constructs
a widget `-create` script using string interpolation. A new adapter
must use locally generated bounded paths and fixed list-form widget
commands, not arbitrary remote paths/scripts; stage changes and prove
source projection and undo/recovery before enabling any grant.
Current-name Save must use only the bound named document and normal
companion, never Save As or an arbitrary path. Test core logic
headlessly and add actual Tk host tests where available.

## Dedicated client conformance (updated 17:00 pass)

`sip_client.tcl` is implemented for the actual live note/diagram/styled-explanation/Save subset;
`node test_sip_tcl_client.cjs` exercises 50 child-process cases on real TCP
and reruns four actual VS Code host/VM-webview adapter tests with the Tcl CLI,
including mixed SVG/notes/styled explanations and verified clean-source Save/reopen. This is
additional to the strict protocol conformance group. Local template paths
are normalized before Tcl open (never the raw pipeline syntax), sizes
bounded, and on Unix local open uses NONBLOCK. Local input files must be
trusted; native Windows file replacement and native GUI remain unverified.
No arbitrary requests, fallback, or retries. Any unmatched, malformed,
secret-bearing or semantically inconsistent receipt after a write yields
uncertainty rather than success.


### Ordinary source protection prerequisite (18:00 pass)

The local application source/HLT Open, Save and Save As now uses
spectral_tk_source_guard.tcl for exact opened source and companion
byte binding, unchanged byte no-op, deliberate raw EOL/BOM preservation,
external drift refusal, protected local staging/readback and honest
partial outcome. See TK_SOURCE_SAVE.md for the exact supported subset,
limits and portable rename race caveat. This is an important gate
before actual native Tk SIP insertion and a current-name Save grant.
The tested headless transaction is still not an activated Tk editor
listener; real native widget/HLT verification, local grant, protected
rich dump, revision and recovery must be implemented separately.
