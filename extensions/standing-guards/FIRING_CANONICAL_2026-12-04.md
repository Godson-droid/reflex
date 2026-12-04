# An independent guard fired on the canonical WETH and USDC pair, 4 December 2026

Written from Muse's own chain reads on 2026-12-04. The operator's own report of
this run was relayed to the project the same morning; every load bearing figure
in it was re read from chain before this record was written, and the figures
below are the chain reads.

## The set

- Pair: the canonical WETH and USDC pair on the community Uniswap V2 factory,
  0x0b9ab53880be6ff805ebf8fbce515e5715cce1be. USDC is Circle's testnet
  deployment (0x036CbD53842c5426634e7929541eC2318f3dCF7e); WETH is the canonical
  Base WETH (0x4200000000000000000000000000000000000006). The pair already
  existed with third party liquidity; no liquidity was added by this run.
- Operator wallet: 0x77d371e48166036b16cb5a89771Bf358A24E88AE. This is the same
  wallet whose NAPE trade fired the project's tight band guard earlier the
  same morning and which then armed a guard of its own on the NAPE pool (see
  FIRING_2026-12-04.md). Who operates the wallet is not claimed.
- Position: 0.005 WETH, acquired by wrapping 0.005 ETH at the canonical WETH
  contract, transaction 0x94b73a0d4eb946c5f731a5c64339e5832ba7b95a8da22298e87e20cc3aa104d2,
  Base Sepolia block 67,260,302.
- Guardian (Reactive Lasna): 0x5dd1286f3af8a3ff9401b5dce6fc3b8a0f8e675d, funded
  with 0.55 lREACT. Adapter (Base Sepolia): 0x8c97a1f864a05bc36a539368288bb0d97704add5.
  Callback (Base Sepolia): 0x8bb5ee4ac3535f517d3ee952541cdb030a184a39, 5,221
  bytes, the submitted ReflexCallback code; its owner reads as the operator
  wallet above.
- Configuration: selling WETH for USDC, protected amount the full 0.005 WETH.
  Spot at arming 8,031,971,418; band floor 6,425,577,134 (80 percent) and
  ceiling 9,638,365,701 (120 percent), identical on the guardian and the
  callback as read directly. Arming completed with the approval at Base
  Sepolia block 67,260,442.

## The firing

- Five blocks after the arming completed, the Reflex project's own demo wallet
  bought its set C position on the same pair: transaction
  0x837f40bd557df1d139faf84eeb340c86e6d48c6da434239cc72fe22e3605391f, Base
  Sepolia block 67,260,447, selling 0.01 WETH through Router02 for 60.112373
  USDC. The purchase was made for the project's own guard, with no knowledge
  of this set: the project's deployment record initially read this set's
  execution as an unrelated wallet's swap, and that record has been corrected.
- The trade took the pair's WETH price from about 8,032 to about 4,522 USDC,
  through this guard's floor.
- The callback executed seven blocks after the trigger swap, transaction
  0xf25a91755ce907fc700b5cd354b51f7034650f01101760bb6f7e80bca91b2722, Base
  Sepolia block 67,260,454, selling the full protected 0.005 WETH for
  20.047804 USDC to the operator wallet.
- Read backs after the firing, all direct: guardian state 2 (Triggered),
  guardian lREACT 0.5184414 (about 0.0316 spent on the firing), callback
  status 1 (Executed), callback amount 0.005 WETH, allowance consumed. Pair
  reserves after both trades: 160.931287 USDC and 0.045016474343163943 WETH,
  which are the reserves the project's set C then armed against.

## What this is

An independent holder armed a guard on the standard pair, over the standard
assets, and the next real trade through the pool fired it. The trade happened
to be the project's own position purchase for a different set; it was not made
to fire this guard, and the project did not know the set existed. This is the
second organic firing of 4 December 2026, on a second pool, and the first
firing of a guard the project does not own.
