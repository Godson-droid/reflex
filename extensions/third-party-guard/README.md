# ReflexV2Adapter: guarding a canonical Uniswap V2 pair

This folder of the repository holds the extension that lets the submitted,
unmodified Reflex contracts protect a position on a pair they were not
written for: a canonical Uniswap V2 pair, deployed by someone else.

## Why the adapter exists

The submitted ReflexCallback speaks the Reflex pair interface: it reads
reserves through a `getReserves` that returns two values, and it sells
through a `swap` that takes three arguments (two output amounts and a
recipient). A canonical Uniswap V2 pair speaks a slightly different
interface: its `getReserves` returns three values (the two reserves and a
block timestamp), and its `swap` takes four arguments (the same three plus
a bytes argument for flash swap data). The callback cannot call the real
pair directly; the signatures do not line up.

`ReflexV2Adapter` (source in `src/` in this folder) stands between the
callback and the real pair and translates:

- `token0` and `token1` pass straight through to the real pair.
- `getReserves` passes through and drops the timestamp, returning the two
  reserves the callback expects.
- `swap` works out which token is being sold (the one whose output amount
  is zero), forwards this adapter's full balance of that token to the real
  pair, then calls the canonical four argument swap with empty data and
  the proceeds addressed exactly where the callback directed.

The guardian side needs no adapter at all. ReflexGuardian never calls the
pair; it watches `Sync` events, and the Sync signature is identical on a
canonical V2 pair, so the guardian subscribes to the real pair directly.

Two size notes from the live deployment: the adapter's on chain runtime is
1,757 bytes, and the callback deployed behind it is 5,221 bytes, byte
identical to the campaign 1 callback. Nothing in the submitted contracts
was modified for this extension; the adapter and its tests are additive.

## The live run

On 2 December 2026 the full cycle ran live on Base Sepolia against the
community Uniswap V2 deployment's WETH and NAPE pair
`0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89`, a pair this project does not
own or control. The guardian
`0x6488A13A52386F301c43A7a73A263F17e150448E` watched the real pair, the
adapter `0x207a9cE49f8911420a3939Ea4C55A0D1aa17b1f8` fronted it, and the
unmodified callback `0x1C85a8235d2346B6E73cBa09cB93a090157eCDe4` sold the
guarded 4,000,000 NAPE for 0.000968237772696196 WETH when a trigger trade
pushed the price through the take profit ceiling, the callback landing six
Base blocks after the trigger. The full record, with every transaction hash
and an independent read only verification pass, is in
[live-run-2026-12-02/](live-run-2026-12-02/).

## The self serve proof

The same folder tree carries the self serve arming proof: a fresh wallet
deployed and armed its own guardian and callback through the same five
transactions the demo site's flow performs, and that guardian later fired
and sold its protected 1 WETH on a live price move. Record in
[self-serve-proof-2026-12-01/](self-serve-proof-2026-12-01/).

## Security note: the adapter swap is public, and the adapter must hold nothing

Read this before reusing the pattern. The adapter's `swap` entry point is
callable by any address, with no caller check. When called, it forwards the
adapter's entire balance of the input token to the real pair and settles
the swap with the proceeds addressed to whoever the caller names. In the
intended flow that is exactly right: the callback pulls the sold tokens
into the adapter and immediately calls `swap`, so the balance exists only
inside that one transaction.

That design is acceptable only because the adapter is built to hold no
balance between calls. Measured on Base Sepolia on 2 December 2026, after
the live run, the demonstration adapter
`0x207a9cE49f8911420a3939Ea4C55A0D1aa17b1f8` holds exactly zero of
everything: 0 WETH (`0x4200000000000000000000000000000000000006`), 0 NAPE
(`0x611770F3758ebd14D9dD29d9652e390d9EB9Ba50`) and 0 native ETH.

The consequence is plain: any tokens sent to an adapter of this pattern,
by accident, by donation or as a supposed deposit, can be moved by anyone
through a swap. The adapter must never be used as a store of value, never
be named as a recipient for funds, and never be left holding a balance. A
production deployment of this pattern should restrict `swap` to the paired
callback contract; the demonstration adapter keeps the submitted callback
byte identical and instead holds nothing, and this note is the disclosure
of that trade off.

That behaviour is now covered by an explicit test, testPublicSwapDrainsStrandedTokens_documentedBehaviour in test/ReflexV2AdapterDust.t.sol in this folder. The test strands tokens on the adapter outside the callback flow, has an unrelated third party call swap, and asserts the full drain and the caller chosen destination end to end. Measured as part of the full stopguard suite on 2 December 2026: 40 tests passed, 0 failed, 0 skipped.
