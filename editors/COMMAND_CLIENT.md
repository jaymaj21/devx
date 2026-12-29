# Spectral Tcl/Tk command client — status and roadmap

The existing spectral_on_barebones.tk command server is an opt-in prototype that evaluates received Tcl. It is not a production security boundary. Use only trusted local input; never expose it remotely.

The proposed shared SIP/1 revision 2 replacement is documented in [the insertion protocol](../spectral-protocol/Spectral-Insertion-Protocol-v1.md). [The AI command client guide](../spectral-protocol/Spectral-AI-Command-Client-Guide.md) is intended to accompany the Node and Tcl clients and be handed directly to an AI. The structured Node client is implemented in the active VS Code extension (sip_client.cjs), and the new dedicated Tcl client is implemented in this directory for the live VS Code subset. The authenticated headless Tcl loopback session is tested with a mock adapter; actual Tcl/Tk editor integration remains pending. Do not send SIP requests through legacy Tcl -c/-f modes. No fallback to arbitrary script evaluation will be part of the safe production protocol.

## 28 Dec checkpoint: strict Tcl reader and schema validation (not a listener)

[`SIP_TCL_PROTOCOL.md`](SIP_TCL_PROTOCOL.md) describes the new
independent Tcl 8.6 protocol parser and conformance checks. It is a
data-only foundation and is not yet wired into the application or a
command listener. The legacy evaluator remains a separate prototype:
do not send structured requests or arbitrary untrusted data to it.

## Dedicated structured Tcl command client

```text
tclsh sip_client.tcl <port> --json <request.json>
tclsh sip_client.tcl <port> --json - [--timeout-ms N]
```

Set `SPECTRAL_SESSION_TOKEN` through a trusted local environment. Templates
contain no token field. The client validates strict typed JSON before opening
a socket; only hello, native notes/static SVG/styled explanations at proven source indexes or
true editor edges, and current-name Save are supported. The listening editor
retains authority for each grant. Only loopback SIP/1; no retries, legacy
fallback, arbitrary commands or remote paths. The local exit codes are
0 matching success, 2 matching error, 3 before sending, 4 uncertain after
sending. See the self-contained AI guide above for copyable templates.

The Tcl client has been exercised through real TCP against the actual Node
SIP session and actual extension host/VM-webview adapter including verified
Save/reopen. Windows and native GUI remain unverified, and this does NOT
start or enable a Tcl/Tk listener.

## 13:30 checkpoint: authenticated Tcl loopback foundation

[`SIP_TCL_SESSION.md`](SIP_TCL_SESSION.md) describes the new local-only
headless session/transport, real Node/Tcl CLI interoperability, strict
mutation proof and resource limits. It is not wired to the actual Tk
editor; do not start the test fixture as a normal editor command server.
The user-facing supported endpoint remains the experimental VS Code listener.
