# Reflex Continuous Guard — design

An extension of Reflex, built 2026-12-03. The submitted contracts
(`contracts/src/ReflexGuardian.sol`, `contracts/src/ReflexCallback.sol`) are one-shot by
design: the guardian fires once and waits for the owner to re-arm it; the
callback executes once and latches until the owner re-arms it. That is the
right semantics for a single protective exit, but it reads as a demonstration
rig rather than a standing product: a guard that needs a human transaction
after every firing is only ever one firing deep.

This extension makes the guard **continuous**: it fires once per band exit,
re-arms itself when the price re-enters the band, and fires again on the next
exit — with no owner transaction to either contract in between. It is an
extension, not a replacement: nothing under `contracts/` is modified,
and the continuous contracts are deployed as
a separate, additional system. Live proof: `LIVE_PROOF_2026-12-03.md` and
`evidence.json` in this folder.

## Components

| Contract | Chain | Role |
|---|---|---|
| `ReflexGuardianContinuous` | Reactive Lasna | Edge-triggered watcher; fires once per excursion, auto-re-arms on re-entry |
| `ReflexCallbackContinuous` | Base Sepolia | Executes one tranche per firing, then resets itself to Armed |
| `ReflexPositionVault` | Base Sepolia | Holds the position; grants the callback a standing one-tranche approval; receives the proceeds |

Shared code is reused unchanged (local copies, byte-identical to the
submitted tree): `PriceMath.sol`, `ReflexPair.sol`, `MockERC20.sol`,
`interfaces/`. Pricing, band evaluation and swap math are therefore exactly
the submitted system's — a trigger means the same thing on both sides.

One compatibility limit travels with that reuse. `PriceMath` prices from
raw reserve ratios and its swap math hardcodes the 0.3% Uniswap V2 fee
(the 997/1000 formula); it does not normalise token decimals and does not
adapt to other fee tiers. The pairs demonstrated here and in the submitted
system fit those assumptions; a pair that does not would need the math
adjusted first.

## ReflexGuardianContinuous — differences from ReflexGuardian

The subscription (pair `Sync` topic0), payload format
(`executeGuard(address,uint256,uint8)` with the network-injected sender),
callback gas limit (1,000,000), and threshold agreement with the callback side
are identical. The differences are confined to the state machine:

1. **States.** `GuardState` is `{Unconfigured, Watching, Fired}`. The enum
   values are unchanged from the submitted guardian (0/1/2), so tooling that
   reads `state()` numerically sees the same numbers: 1 = armed and watching,
   2 = has fired.
2. **Edge triggering.** The submitted guardian fires on the first breach and
   then ignores everything until re-armed. The continuous guardian keeps
   pricing while `Fired`:
   - a `Sync` that is still outside the band is recorded (`lastPrice`) but
     never fires again — one firing per excursion, so a falling market cannot
     make the guard sell the position tranche after tranche on every tick;
   - a `Sync` that lands back **inside** the band flips the state back to
     `Watching` from inside `react()` and emits `AutoRearmed(price)`. That
     transition is the self re-arm: no owner transaction exists for it.
   - an excursion that crosses the whole band to the other side without
     resting inside (stop-loss excursion straight into take-profit territory)
     does **not** re-arm — the price never re-entered, so it is still the
     same excursion.
3. **Surface.** `configure`, `setCallback`, `disarm`, `coverDebt` are
   unchanged. `rearm()` is kept as a manual owner override (Fired → Watching)
   for recovery; the continuous flow never uses it. New diagnostics:
   `fireCount`, `autoRearmCount`, and the `AutoRearmed` event.
4. **Arming semantics of `configure`** are unchanged: the guard starts
   Watching, and if the first observed price is already outside the band that
   is an exit and it fires.

## ReflexCallbackContinuous — differences from ReflexCallback

Authentication (callback proxy + network-injected guardian address), live
re-pricing from the pair's reserves at delivery, and the abort behaviour are
identical: if the price is back inside the band, or the trigger kind no
longer matches the re-derived price, the execution aborts with an
`ExecutionAborted` event and nothing is pulled. The differences:

1. **Self-reset.** The submitted callback latches into `Executed` after a
   swap. This variant records the execution (`lastExecution`,
   `executionCount`) and returns `status` to `Armed` in the same transaction,
   emitting `SelfReset(executionCount)`. The resting status enum is therefore
   `{Armed, Disarmed}`.
2. **Position source.** The submitted callback pulls from the owner's wallet
   under a per-arming allowance. This variant pulls from a
   `ReflexPositionVault`: the constructor's position holder is the vault
   contract, proceeds are paid to the vault, and the pull amount is the fixed
   tranche. Before each pull it calls `vault.refreshAllowance()`, and after
   each execution it calls it again, so the standing approval is whole at
   rest.
3. **Admin.** `rearm(amount, SL, TP)` and `disarm()` are kept for owner
   recovery and band changes; the continuous flow never calls them. The admin
   key is the vault's owner (the human position owner).

## Idempotency — an assumption, not a mechanism

The callback payload is `executeGuard(address,uint256,uint8)`: it carries
no unique firing identifier, and the callback keeps no record of processed
requests (`lastExecution` describes the most recent execution; it is not a
replay registry). The design therefore assumes Reactive Network's callback
delivery is at most once per reactive transaction — one guardian reaction
produces one callback delivery.

Every delivery is checked: the caller must be the callback proxy
(`onlyServiceProvider`), the network-injected sender must be the
configured guardian (`onlyCallbackSender`), the callback's status must be
`Armed`, and the price re-derived from the pair's reserves must still sit
outside the band with the same trigger kind. Those checks reject a stale
delivery whose moment has passed. They do not reject a duplicate of a
delivery that already succeeded: if a succeeded callback were delivered
again after the callback has reset itself to `Armed`, and the price still
satisfied the trigger, a further tranche would execute.

The guardian side cannot double-fire on its own: it marks itself `Fired`
before requesting the callback and stays there until the price re-enters
the band, so one excursion produces exactly one reaction. The assumption
is entirely about delivery between the two chains.

Precondition, stated plainly: before this extension guards real funds,
either the at-most-once delivery guarantee must be established from the
protocol, or firing identifiers must be added to the payload and rejected
on replay. Neither is in place here.

## ReflexPositionVault — why it exists

A continuous guard cannot ask the owner for a fresh ERC-20 approval after
every firing, and an unlimited approval to the callback would break the
submitted design's "exactly one protected amount" discipline. The vault is
the middle point:

- The owner deposits the sell token once and sets a fixed **tranche**.
- The vault grants the paired callback a standing approval of **exactly one
  tranche**. `refreshAllowance()` — permissionless, and called by the
  callback itself around each execution — tops the allowance back up to the
  tranche whenever it has been drawn down. It can never raise the allowance
  above the tranche, and it can only ever benefit the one configured
  callback, so letting anyone call it is safe.
- Each firing therefore moves at most one tranche out of the vault: the
  callback's pull per execution is capped at one tranche. The cap is per
  execution, not lifetime — across successive band excursions the guard
  can sell the entire remaining vault position, one tranche per excursion.
- Proceeds of every protective swap land back in the vault, next to the
  unsold remainder of the position. The owner can withdraw any token at any
  time (`withdraw`); standing watch never locks the owner out.
- If the vault's balance falls below one tranche, the callback's pull
  reverts and the delivery fails loudly — the submitted design's failure
  philosophy (never a silent partial protection), preserved.

**Operating rule.** While the guard is armed, keep at least one full
tranche of the sell token in the vault. `withdraw` is unrestricted, so
disarm the guardian before withdrawing below one tranche; a firing that
arrives while the vault is underfunded reverts at the pull and that
excursion goes unprotected. Recovery needs no contract repair: the
reverted delivery rolls back whole, so the callback is still Armed with
its records unchanged, and the guardian is simply left Fired for that
excursion. Refund the vault to at least one tranche (`deposit`, or a
plain transfer), then either wait for the price to re-enter the band —
the guardian re-arms itself — or call the guardian's `rearm()` once the
vault is whole again; a manual re-arm while the price is still outside
the band fires again on the next `Sync`.

## The continuous loop, end to end

1. Price exits the band on the origin chain → guardian fires (state
   Watching → Fired), Reactive Network delivers the callback.
2. Callback re-prices, refreshes the tranche allowance, pulls one tranche
   from the vault, sells it, pays the proceeds to the vault, resets itself
   to Armed.
3. Price re-enters the band → guardian re-arms itself (Fired → Watching,
   `AutoRearmed` event in a Reactive transaction).
4. Price exits again → guardian fires again. Repeat indefinitely; the only
   owner transactions in the loop are the market swaps themselves.

## Deliberate non-goals

- **No change to the submitted system.** The one-shot contracts remain the
  submission; this extension's claims rest only on its own deployment and
  proof.
- **No keeper, bot or server.** The re-arm is a state transition inside the
  reactive contract's own `react()`; nothing off-chain watches or nudges it.
- **No multi-position routing.** One guardian, one pair, one vault, one
  tranche size — the submitted system's one-guard-per-position discipline is
  kept.
