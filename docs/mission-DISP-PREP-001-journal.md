# DISP-PREP-001 validation journal

Date: 2026-09-14
Operator: dispatch-02 / NRC023499
Canonical base: `092cd82a900cce9c8b7b981dacce9cb7bc9f22ad`

## Delivered source files

- `fst-verify.txt`
- `prep-catalog.json`
- `scripts/lab-vm/run-fst-verify-remote.txt`
- `scripts/lab-vm/run-fstupdate-remote.txt`

The transmitted hashes matched before execution. All PowerShell sources parse
with zero AST errors, `prep-catalog.json` parses successfully, and no target
address is stored in a versioned file.

## C1 - local read-only verification

Execution host: NRC023499

- JSON parsed: PASS
- domain: `ds.nrc.ca`
- partOfDomain: true
- winget.functional: true (Boolean)
- winget.version: `v1.29.290`
- mutationsPerformed: empty
- JSON SHA-256:
  `606AF6935CFC27BA9540BD9926614831B4F05F07A527140EDBDCBDE3963FD4EC`

## C2 - remote read-only verification

Target: NRC052228
Execution identity: `NT AUTHORITY\SYSTEM`

- PsExec PowerShell exit: 0
- JSON parsed: PASS
- domain: `ds.nrc.ca`
- partOfDomain: true
- winget.functional: true
- winget.version: `v1.29.290`
- mutationsPerformed: empty
- remote and retrieved JSON SHA-256: MATCH
- JSON SHA-256:
  `8AAABD45858D205AE68F8F4E13E7ACDB076CEC5093F6FF352397DE3305AF1109`

The runner staged only `fst-verify.txt` and `prep-catalog.json`. It did not run
`fstupdate.txt`.

## C3 - local UI path

An isolated local listener served Dispatch v0.7.0.

- UI contains separate preparation verification and execution controls.
- `POST /prep/verify` with `DRYRUN-LOCAL`: HTTP 202.
- Job type: `prep-verify`.
- Final state: `success`.
- Result JSON host: NRC023499.
- Result mutationsPerformed: empty.
- `POST /prep/run` with `DRYRUN-LOCAL`: HTTP 400.
- Direct guard tests reject `DRYRUN-LOCAL`, dispatch-01, dispatch-02,
  NRC023499, the current computer name, and address-shaped machine values.

No preparation runner or installer was started by C3.

### Follow-up instrumentation

The elapsed job duration is operationally valuable for D-SIG reliability and
field diagnosis. A future schema revision should emit server-derived duration
fields rather than scrape the UI counter. It should distinguish total job
duration, remote process execution, and finalization/artifact retrieval. This
is an explicit follow-up and is not silently inferred as part of the current
D-SIG score.

## Defects found and corrected

1. `Test-WingetFunctionalBounded` originally allowed native `winget source
   list` output into `Receive-Job`. The captured value became an array rather
   than one exit code, so `winget.functional` was not Boolean. The job now
   discards native output and returns a single integer exit code.
2. Remotely read log lines retained PowerShell ETS/remoting properties.
   `ConvertTo-Json -Depth 8` recursively serialized those properties and
   produced an unusably large artifact. Log summaries now cast every retained
   line to a plain string before serialization. The invalid generated artifact
   was removed locally and remotely and replaced by the validated 5370-byte
   JSON above.

## Safety result

- `run-fstupdate-remote.txt` was never executed.
- No DISM, Windows Update, driver, vendor-tool, or application mutation was
  initiated by this mission.
- Remote activity was limited to staging verification sources, executing the
  read-only verifier, retrieving its JSON, and removing its invalid generated
  artifact after the serialization defect was isolated.
- No credential or runtime connection address is recorded.
