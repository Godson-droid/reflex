# Reflex Unichain leg — live run completed 1 December 2026

Adds Unichain Sepolia (chain 1301) as a second Reflex destination chain beside
Base Sepolia: the same ReflexPair, ReflexGuardian and ReflexCallback contracts,
a guardian on Reactive Lasna watching a Unichain pair and delivering its
callback on Unichain. Everything is testnet. The live run completed on
1 December 2026, from a fresh wallet, with one command (`run.cjs`, this
folder): one stop loss loop fired end to end, both contracts were rearmed,
and the guardian was left Armed and watching the Unichain pair. The run is
summarised below under "The live run", and the full machine readable record
sits beside this file in `evidence.json`. The planning sections written
before the run (funding table, faucet routes, run instructions) are kept
unchanged, as history.

## Callback proxy for Unichain Sepolia — found and verified

**`0x775c9B990ADe401060B78D0e98684eEf8d2466C1`**

Source: Reactive Network's official documentation, "Origins & Destinations"
(dev.reactive.network/origins-and-destinations), Testnet Chains table, row
"Unichain Sepolia — chain ID 1301 — Callback Proxy
0x775c9B990ADe401060B78D0e98684eEf8d2466C1". The same table gives the known
good Base Sepolia proxy 0x476F44b11F5C942c58f4c8E3d0300E5710743585 that the
live Reflex deployment already uses, which anchors the table's reliability.

On chain verification (Unichain Sepolia RPC https://sepolia.unichain.org,
1 December 2026, block 69,299,470):

- `eth_getCode` at the address returns 218 bytes of code — nonempty, and
  exactly the same size as the Base Sepolia proxy's code (218 bytes): both
  are the same minimal proxy shell.
- The proxy configuration getters from Reactive's Economy docs answer as a
  callback proxy should: `_gasPriceCoeffPer1000()` = 1100 (identical to Base
  Sepolia's proxy), `_extraGas()` = 80,000, `_maxChargeGas()` = 50,000.
- One false lead was checked and rejected: a third party project page lists
  0x9299472A6399Fd1027ebF067571Eb3e3D7837FC4 as a "Callback Proxy" for
  Unichain Sepolia. That address holds 6,312 bytes of code, a different
  contract entirely; it is not the address in Reactive's own table and is
  not used here.

Conclusion: a Reactive callback proxy exists for Unichain Sepolia, so the
route is viable. There is no proxy blocker.

## What the run does (run.cjs, mirroring the campaign driver)

From one fresh wallet (same key on both chains, supplied through the
`UNICHAIN_LEG_PRIVATE_KEY` environment variable, never printed or stored):

1. Unichain Sepolia: deploy MockERC20 "WETH" and "USDC"; deploy ReflexPair;
   mint mocks to the wallet; seed the pair with 100 WETH / 300,000 USDC
   (price exactly 3000, as the main deployment); the script reads the pair's
   token order and sets `sellToken0` accordingly.
2. Lasna: deploy ReflexGuardian (origin 1301, pair, destination 1301) with
   0.5 lREACT of value — its constructor subscribes to the pair's Sync
   events — sent as a legacy type 0 transaction at 110 gwei, as Lasna
   requires.
3. Unichain Sepolia: deploy ReflexCallback naming the Unichain callback
   proxy above and the guardian, funded with 0.001 ETH at deployment
   (callback delivery is billed to the recipient in the destination chain's
   native token).
4. Wire: guardian `setCallback`, guardian `configure` (sell WETH, stop loss
   2700, take profit 3300), owner approves the callback for 100 WETH.
5. Fire ONE stop loss trigger swap (solved to land the price at 2440–2450,
   at the 2450 target, below the 2700 floor), find the guardian's `Triggered` event on Lasna,
   wait for the callback on Unichain, and verify from chain reads:
   callback status Executed, `lastExecution` kind 1 with 10 WETH in, and
   the owner's balances reconciling exactly (trigger output + execution
   output in USDC; trigger input + 10 WETH out in WETH).
6. Rearm both contracts so the leg is left live, and write `evidence.json`
   in this folder with every transaction hash (deploys, seed, wiring,
   trigger, reactive, callback, rearms).

The script refuses to send anything unless its funding gate passes, and
`node run.cjs check` runs the gate alone.

## The live run, completed 1 December 2026

Contracts: pair `0x83f3dAe3F2F689171bfc12cDFd7250bf8028bf99` on Unichain Sepolia, seeded at a price of
exactly 3000; guardian `0x55fE691c94F137B1E98d3EfBE61a183C0D509383` on Reactive Lasna; callback
`0x14e4dCeba829c63f7f0b8E79388d698697A838e2` on Unichain Sepolia, naming the callback proxy above.
Owner wallet `0x71E94707D89114aF6F89d644C564CF78BAF6Aa18`.

The loop: a trigger swap `0x22e4c11abea14beaa20b76b85bf5dea41347907e0de4aa349c11362386836a37` landed the pair price at
2450.0000079, through the 2700 stop floor. The guardian fired on Lasna in
reactive transaction `0x9ef93c91dac4afffac2af6af357cc1e968099d624b81021817cf06d81006ef8a`, and the callback executed on
Unichain Sepolia in transaction `0x917049f3d04b054bf111b2013dfddb3dc5d6d44d2761cb9470c20807c0c61f25`: a stop loss
sale of 10 WETH for 22,407.876 USDC. Both contracts were then rearmed
(callback rearm `0xca2c8d3cc4bd57a05bd93efb5901d142d0c5c4e85ed269f7966d9e9e4e00a163`, guardian rearm
`0x1cebb8ee67f13a450a2b387dc60f3daba4abdfcf2b82db2a26880249b5cbfeb9`), leaving the guardian at state 1 (Armed) with
0.4684424 lREACT remaining and the callback at status 0 (Armed). The leg is
left live and watching the Unichain pair.

## Funding table (fresh wallet, one loop)

Gas prices observed 1 December 2026: Unichain Sepolia 0.0015 gwei (an OP
Stack chain; gas is dust, and the totals below survive a hundredfold rise);
Lasna 100 gwei, with all Lasna sends priced at 110 gwei legacy.

### Unichain Sepolia ETH

| Step | Est. gas | Notes |
|---|---|---|
| Deploy MockERC20 × 2 | ~900,000 | ~450k each (1,767 byte runtime) |
| Deploy ReflexPair | ~800,000 | 3,593 byte runtime |
| Mint mocks × 2 | ~110,000 | |
| Seed transfers × 2 | ~100,000 | |
| Pair `mint` (seed) | ~130,000 | |
| Deploy ReflexCallback | ~1,150,000 | 5,221 byte runtime |
| Callback deployment value | — | 0.001 ETH paid into the callback for delivery fees (two deliveries on Base cost ~0.0000034 ETH in total; this is ~300× one delivery) |
| Owner `approve` | ~50,000 | |
| Trigger transfer + swap | ~210,000 | |
| Callback `rearm` | ~85,000 | |
| **Total** | **~3.54M gas ≈ 0.000005 ETH at the observed price, plus the 0.001 ETH callback value** | |

**Script minimum: 0.01 ETH** in the fresh wallet on Unichain Sepolia
(roughly ten times the all in need; also the size of a typical faucet drip).

### Lasna lREACT

| Step | Est. cost |
|---|---|
| Guardian deployment transaction | 952,672 gas measured for this exact bytecode × 110 gwei ≈ **0.105 lREACT** |
| Guardian deployment value | **0.5 lREACT** paid into the guardian: covers the constructor subscription and reaction fees (one firing measured ≈ 0.0264 lREACT all in during the campaigns; ~19× margin) |
| `setCallback` | ~50k gas ≈ 0.006 lREACT |
| `configure` | ~90k gas ≈ 0.010 lREACT |
| Guardian `rearm` | ~50k gas ≈ 0.006 lREACT |
| **Total in wallet** | **≈ 0.63 lREACT** |

**Script minimum: 1.0 lREACT** in the fresh wallet on Lasna; 1.5 lREACT
recommended so the leg can be re-run or topped up without a second funding
round.

## Faucet routes for Unichain Sepolia ETH

Per Uniswap's official Unichain developer docs (Faucets page) and the
providers' own pages:

1. **Superchain Faucet** (Optimism's faucet, console.optimism.io) — the
   route Uniswap's docs name for Unichain Sepolia ETH. Requires signing in
   (GitHub) and passing its checks; drips testnet ETH directly on Unichain
   Sepolia. No mainnet balance requirement. Best first route for a fresh
   wallet.
2. **Bridge from Ethereum Sepolia** — claim Sepolia ETH from the Google
   Cloud Web3 faucet (the route the Reflex campaigns already use daily),
   then bridge it to Unichain Sepolia with the Superchain testnet bridge
   (Superbridge testnet UI). No mainnet balance needed; takes a few minutes
   to relay. Best fallback, and it reuses an already proven path.
3. **Alchemy Unichain Sepolia faucet** — 0.1 ETH every 24 hours, no account
   needed, BUT the claiming wallet must already hold at least 0.001 ETH on
   Ethereum Mainnet. A brand new wallet fails this; usable only if the
   wallet is seeded with a trace of mainnet ETH first.
4. **QuickNode Unichain Sepolia faucet** — one drip per 12 hours, free, but
   likewise requires a small mainnet balance on the claiming wallet.
5. **thirdweb Unichain faucet** — one drip per 24 hours; check its current
   eligibility terms at claim time.

For lREACT, the route is the one the campaigns already use: call
`request(wallet)` on the Reactive faucet contract on Ethereum Sepolia,
0x9b9BB25f1A81078C544C829c5EB7822d747Cf434, paying Sepolia ETH (0.1 SepETH
returned ~10.5 lREACT in November). The call names the recipient, so the
campaign's existing wallet can fund the fresh wallet's lREACT directly; the
fresh wallet does not need its own Sepolia ETH for this leg.

## Run instructions

```bash
cd ~/workspace/reactive-omni/unichain-leg
export NODE_USE_ENV_PROXY=1
export UNICHAIN_LEG_PRIVATE_KEY=<fresh testnet wallet key, never committed>
node run.cjs check   # funding gate only: balances, chain IDs, proxy code
node run.cjs         # full deploy + one verified stop loss loop + rearm
```

Output: a running log on stdout and `evidence.json` in this folder,
written incrementally after every transaction, ending with the final
armed state (guardian state 1, callback status 0) and both contracts'
remaining funds.

## Status after the run

Nothing blocked the live run. The pre run assessment stands as written at
the time (proxy verified on chain, contracts compiling with no source
modified, script staged and gate tested), the fuel was allocated to the
fresh wallet, and the run completed on 1 December 2026 as recorded under
"The live run" above and in `evidence.json`. Both contracts were rearmed
afterwards, and the leg stays live: guardian state 1 (Armed), callback
status 0 (Armed).
