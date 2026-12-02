# Reflex — Static Security Analysis and Coverage, 1 December 2026

Scope: the frozen, deployed Reflex contracts in `stopguard/src/` — ReflexGuardian.sol,
ReflexCallback.sol, ReflexPair.sol, PriceMath.sol, MockERC20.sol (plus the two interfaces).
Analysis only: no contract, test or config file was modified for this report, and no on-chain
transaction was made. Raw outputs are in `security-analysis-2026-12-01/`.

## Tools, versions and commands

| Tool | Version | How obtained | Command (run in `stopguard/`) |
| --- | --- | --- | --- |
| Slither | 0.11.6 | Installed with uv into a dedicated venv (`security-analysis-2026-12-01/.venv`) | `slither . --json slither.json` and a second pass `slither . --exclude-dependencies --json slither-src-only.json`, with forge 1.9.0 on PATH |
| Aderyn | 0.6.8 | **Built from source** — see note below | `aderyn . --output aderyn-report.md` |
| Forge test | forge 1.9.0, solc 0.8.29 | Project toolchain | `forge test` |
| Forge coverage | forge 1.9.0 | Project toolchain | `forge coverage --report summary`, plus `--report lcov` for per-function detail |

**Aderyn availability note (stated plainly):** Cyfrin has retired Aderyn. The official
installer for the latest release (v0.6.8) prints "Aderyn has been retired and is no longer
maintained. Official CLI installation and update downloads have been withdrawn" and exits
without installing anything. Older releases carry no prebuilt binaries either, and there is
no `aderyn` crate on crates.io. Aderyn was therefore built from the official v0.6.8 source
tarball (GitHub release asset `source.tar.gz`) with cargo 1.100.0 / rustc 1.100.0
(`cargo build --release -p aderyn`), and the resulting genuine Aderyn 0.6.8 binary produced
the report triaged below — no other tool's output has been substituted for it. The build log
is `security-analysis-2026-12-01/aderyn-build.log`; the binary is preserved as
`security-analysis-2026-12-01/aderyn-binary`. Two build incidents are recorded for honesty:
the first attempt filled the sandbox's 512 MB `/tmp` tmpfs ("No space left on device") and
was moved to the home filesystem; a runtime restart later interrupted the build while it was
compiling the final crate, and it was resumed incrementally to completion.

## Tests

`forge test`: **31 passed, 0 failed, 0 skipped** — exactly the expected 31 of 31.

## Coverage (forge coverage)

Per contract (src/ only), as printed by forge:

| File | % Lines | % Statements | % Branches | % Functions |
| --- | --- | --- | --- | --- |
| src/MockERC20.sol | 100.00% (26/26) | 100.00% (20/20) | 60.00% (3/5) | 100.00% (6/6) |
| src/PriceMath.sol | 100.00% (13/13) | 100.00% (16/16) | 90.00% (9/10) | 100.00% (3/3) |
| src/ReflexCallback.sol | 84.91% (45/53) | 88.00% (44/50) | 44.44% (12/27) | 71.43% (5/7) |
| src/ReflexGuardian.sol | 84.44% (38/45) | 90.20% (46/51) | 78.57% (11/14) | 62.50% (5/8) |
| src/ReflexPair.sol | 87.04% (47/54) | 88.41% (61/69) | 60.00% (21/35) | 85.71% (6/7) |
| **src/ subtotal (computed)** | **88.48% (169/191)** | **90.78% (187/206)** | **61.54% (56/91)** | **80.65% (25/31)** |
| Project total incl. test files | 82.97% (190/229) | 86.92% (206/237) | 61.54% (56/91) | 71.43% (30/42) |

Functions with zero test hits (from the lcov report): `ReflexCallback.rescueToken`,
`ReflexCallback.coverDebt`, `ReflexGuardian.disarm`, `ReflexGuardian.coverDebt`,
`ReflexPair.sync`. In plain terms: the uncovered code is concentrated in the peripheral
admin and recovery paths (disarm, debt covering, token rescue, forced reserve sync). The
core protective flow — guardian `react`, callback execution, abort on price recovery,
kind-mismatch abort, skip when not armed, and re-arm after execution — is covered. Branch
coverage is the weakest metric (61.54%), driven mainly by ReflexCallback's guard branches
(12 of 27).

## Slither — raw counts

Full project run (15 contracts, including the vendored Reactive library under `lib/`):
**14 findings — High 2, Medium 2, Low 4, Informational 5, Optimization 1.**

Project contracts only (`--exclude-dependencies`, the five src/ contracts and interfaces):
**8 findings — High 1, Medium 2, Low 4, Optimization 1.**

### Slither triage (every finding)

| # | Detector (severity) | Location | Verdict | Reasoning |
| --- | --- | --- | --- | --- |
| 1 | arbitrary-send-erc20 (High) | ReflexCallback.executeGuard, transferFrom at line 154 | **False positive in context** | The flagged pattern is a `transferFrom` whose `from` is the immutable `owner`, whose amount is the contract's configured `amount`, and whose recipient is the immutable pair. The entry point is authenticated twice (`onlyServiceProvider` plus `onlyCallbackSender` on the network-injected guardian address), requires Armed status, and flips status to Executed before the pull. No caller can choose the sender, recipient or amount, so nothing about the transfer is arbitrary. |
| 2 | arbitrary-send-eth (High) | lib/reactive-lib AbstractPayer._pay | **Known property of vendored library code** | This is Reactive Network's own library, not project code. `_pay` is the documented mechanism by which a reactive contract pays the network service for callbacks; it is internal and invoked by the library's payment functions, not exposed with a user-chosen recipient in this system. |
| 3 | incorrect-equality (Medium) | ReflexPair.mint, `totalLiquidity == 0` | **False positive** | This is the standard Uniswap V2 first-mint test applied to an internal counter that starts at 0 and only ever increases inside `mint`. It is not a comparison against an externally influenced balance, so strict equality is exact and safe here. |
| 4 | reentrancy-no-eth (Medium) | ReflexPair.swap | **Known and accepted design property, with a stated caveat** | The pair deliberately copies Uniswap V2: outputs are transferred before reserves update, and the constant-product (K) check on final balances is the invariant guard — the contract's own comments say so, and note it assumes plain ERC-20s without transfer hooks (the tokens used are the project's own MockERC20). With hookless tokens there is no reentry callback to exploit. The caveat is real: a production pair intended to hold arbitrary hook-bearing tokens would need an explicit reentrancy guard. That does not apply to this testnet price-origin pair with its own mock tokens. |
| 5 | missing-zero-check (Low) | ReflexGuardian constructor, `pair_` | **Real but minor** | The guardian constructor does not zero-check `pair_` (the callback constructor does check its addresses). `pair` is immutable and set once by the deployer; a zero address would make the guardian silently never fire — a deployment-time footgun, not a runtime exploit. The deployed instance was constructed with the real pair. |
| 6 | reentrancy-events (Low) | ReflexPair.swap | **False positive in substance** | Same V2 structure as #4: only event emission (Swap, Sync) follows the transfers. No state is written after the external calls except the reserve update that precedes the events, and the K check has already validated final balances. |
| 7 | reentrancy-events (Low) | ReflexGuardian.react | **False positive in substance** | State is set to Triggered *before* the external `requestCallback` call, exactly as checks-effects-interactions requires (the code comments call this out). Only the `Triggered` event is emitted after the call, which is an event-ordering note, not a reentrancy window. |
| 8 | reentrancy-events (Low) | ReflexCallback.executeGuard | **False positive in substance** | `status` and `lastExecution` are written before the `transferFrom` and `swap` calls ("Effects before interactions", per the code comments). A reentrant call would observe Executed status and return without swapping. Only the `Executed` event follows the interactions. |
| 9 | low-level-calls (Informational) | lib/reactive-lib AbstractPayer._pay | **Accepted; necessary** | Sending native token to pay the Reactive service requires a low-level call; the result is checked. Vendored library code. |
| 10–13 | naming-convention ×4 (Informational) | lib/reactive-lib ISystemContract / AbstractCallback / AbstractPayer | **Not project code; cosmetic** | The flagged names (e.g. `requestCallbackV_1_0`, `CallbackConfiguration_V_1_0`) mirror the Reactive system contract's own versioned API naming. Renaming them would misdescribe the external interface they bind to. |
| 14 | immutable-states (Optimization) | ReflexCallback.sellToken0 | **Real but trivial** | `sellToken0` is assigned only in the constructor (`rearm` changes amount and band, not direction), so it could be `immutable` for a small gas saving. It cannot be applied to the frozen deployment in any case, since it would change the bytecode. |

## Aderyn — raw counts

Aderyn analyses `src/` only (7 files, 396 nSLOC): **10 issue categories — High 2, Low 8 —
42 instances in total** (H-1: 2, H-2: 4, L-1: 7, L-2: 2, L-3: 5, L-4: 2, L-5: 7, L-6: 3,
L-7: 4, L-8: 6).

### Aderyn triage (every issue)

| # | Issue (severity) | Verdict | Reasoning |
| --- | --- | --- | --- |
| H-1 | ETH transferred without address checks — `coverDebt()` in ReflexGuardian and ReflexCallback (2 instances) | **False positive** | `coverDebt` is permissionless by design, and it can only ever pay the contract's *own* debt to the Reactive system contract, via the library's `_coverDebt`. The caller selects no recipient and cannot divert funds; the code comments document exactly this reasoning, following the Reactive economy docs. Anyone calling it spends the contract's own balance on the contract's own debt, which is the intended revival path for a stalled guardian. |
| H-2 | Reentrancy: state change after external call — ReflexCallback.executeGuard (2 instances), ReflexPair.mint (2 instances) | **False positive** | The "external calls" preceding the state changes are view reads — `pair.getReserves()`, `pair.token0()`, `balanceOf` — on immutable, constructor-set contracts. In `executeGuard` the state change (`status = Executed`, `lastExecution`) in fact precedes every mutating external call (`transferFrom`, `swap`). In `mint`, balance-derived accounting is the V2 design: liquidity is computed from actual balances, and the tokens are the pair's own configured pair of plain ERC-20s. |
| L-1 | Centralization risk — 7 owner-only functions across both contracts | **Real; known and accepted design property** | One owner controls configure, rearm, disarm, setCallback and rescueToken. That is the documented trust model: one guardian protects one position belonging to that same owner, who is guarding their own funds, and the owner cannot reach anyone else's assets through these functions (the callback pulls only from the owner's own allowance, and proceeds are paid to the owner). For a multi-user production product this concentration would be a genuine design question; for this single-position demonstration it is the intended model, stated openly. |
| L-2 | Large numeric literal (2 instances) | **Cosmetic** | The flagged literals (`1_000_000`) already use underscore grouping; rewriting them in e-notation changes nothing at runtime. |
| L-3 | Literal instead of constant (5 instances) | **Cosmetic** | The flagged values (1000 and 3 in the pair's fee adjustment) are Uniswap V2's 0.3% fee formula transcribed literally, which aids comparison against the reference implementation. |
| L-4 | Missing inheritance (2 instances) | **Real but harmless** | MockERC20 and ReflexPair implement the surfaces of IERC20Minimal and IReflexPair without formally extending them (the callback consumes the pair through IReflexPair regardless). The only loss is compile-time conformance checking; there is no runtime effect. |
| L-5 | PUSH0 opcode (7 instances, one per file) | **Not applicable to this deployment** | Solc 0.8.29 emits PUSH0 (Shanghai). The deployment targets — Base Sepolia and Reactive Lasna — support Shanghai opcodes, which is settled empirically: these contracts are deployed and have executed over a thousand callbacks there. The warning would matter only for a pre-Shanghai chain. |
| L-6 | State variable could be immutable (3 instances) | **Real but trivial** | MockERC20's `name`/`symbol` (a test token) and ReflexCallback's `sellToken0` — the same point as Slither #14. Gas micro-optimisation only. |
| L-7 | Unsafe ERC20 operation (4 instances) | **Largely a false positive** | Every flagged call's boolean return value is checked with `require` (the transferFrom in executeGuard, rescueToken's transfer, and both swap transfers in the pair) — that check is precisely the failure mode SafeERC20 exists to guard for standard tokens. The residual caveat is tokens that return no value at all, which would fail ABI decoding; the system only ever operates on its own plain MockERC20 tokens, so this does not arise. |
| L-8 | Unspecific Solidity pragma (6 instances) | **Cosmetic for the deployed artifact** | The sources use `^0.8.29`, but `foundry.toml` pins solc to exactly 0.8.29, so the deployed bytecode comes from one known compiler version. |

## Honest summary

> Two established static analysers were run over the frozen Reflex contracts: Slither 0.11.6
> reported 14 findings across the whole project (8 in Reflex's own contracts: 1 High,
> 2 Medium, 4 Low, 1 Optimization) and Aderyn 0.6.8 reported 2 High and 8 Low issue
> categories in the project sources. Every finding was triaged against the code. None of
> them gives any third party a way to move funds or force an execution in the deployed
> system: the two Slither/Aderyn "High" items in Reflex's own code are pattern matches that
> do not survive contact with the actual access control — the callback's token pull is
> fixed to the immutable owner, a configured amount and the immutable pair, behind
> two-layer Reactive authentication and a one-shot status flip — and the permissionless
> `coverDebt` can only pay the contract's own debt to the Reactive system contract. The
> Medium pair finding is the deliberate Uniswap V2 swap structure, safe for the plain,
> hookless tokens this testnet pair uses. The genuinely real items are minor: a missing
> zero-check on one constructor argument, single-owner centralisation that is the system's
> documented trust model, and gas/style trivia. The test suite passes 31 of 31, with 88.5%
> line and 90.8% statement coverage over the project contracts; branch coverage is weaker
> at 61.5%, and the untested functions are the peripheral admin paths (disarm, coverDebt,
> rescueToken, pair sync), not the protective execution flow. Two things would deserve real
> attention in a production, real-money, multi-user version — an explicit reentrancy guard
> if the pair ever held arbitrary hook-bearing tokens, and the single-owner trust
> concentration — and neither is exploitable against this testnet demonstration as
> deployed: one owner, guarding their own position, in the project's own mock tokens.

## Files

Raw outputs in `security-analysis-2026-12-01/`:

- `slither.txt`, `slither.json` — full project Slither run
- `slither-src-only.txt`, `slither-src-only.json` — Slither with `--exclude-dependencies`
- `aderyn-report.md` — Aderyn's own generated report; `aderyn-run.log` — its console log
- `aderyn-build.log`, `aderyn-source.tar.gz`, `aderyn-binary` — Aderyn provenance
- `forge-test.txt` — full `forge test` output (31 passed)
- `forge-coverage.txt` — `forge coverage` summary output; `lcov.info` — per-function detail

## Addendum, 2 December 2026: test suite and coverage update

The figures in the body of this report were measured on 1 December 2026 against the 31 test suite then current. Later the same day the suite was expanded to 87 tests with the addition of contracts/test/ReflexCoverage.t.sol (commit 5bd8a087c336599dadcfd8dceca31d2aa1f3bcb2), covering the administrative paths, the constructor guards and the abort paths the first suite did not reach.

A fresh forge test and forge coverage run on 2 December 2026 against the current tree reports 87 tests passed and none failed, with coverage across the src contracts of 100 percent of lines (191 of 191), 100 percent of statements (206 of 206), 100 percent of branches (91 of 91) and 100 percent of functions (31 of 31). The raw outputs of both runs are preserved in this folder as forge-test-87.txt and forge-coverage-87.txt.

One disclosure stands against the clean figures. The implicit zero case in ReflexPair._sqrt, where the product y_ == 0, is unreachable by construction, because mint requires both amounts to be above zero. Forge does not count that case as a branch, so the measured 100 percent stands as reported. Strictly, though, that one defensive path is untested rather than tested.
