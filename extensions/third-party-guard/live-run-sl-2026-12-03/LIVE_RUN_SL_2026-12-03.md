# Third party guard demo, live run 2: STOP LOSS on the public WETH/NAPE pool

Run date: 3 December 2026 (completed 09:38 UTC). Testnet only (Base Sepolia and Reactive Lasna). No real funds.

This is the second live guard firing on a pair Reflex does not own. Run 1 (2 December 2026) fired the take profit side on the same pool. This run fired the stop loss side, from a fresh contract set, and the set was rearmed afterwards and left standing watch on the pool.

## The pool

Pair WETH/NAPE 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89 on Base Sepolia, on the community Uniswap V2 deployment (factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e, Router02 0x1689E7B1F10000AE47eBfE339a4f69dECd19F602). Token0 is the canonical Base Sepolia WETH 0x4200000000000000000000000000000000000006; token1 is NAPE 0x611770F3758ebd14D9dD29d9652e390d9EB9Ba50. Reflex did not deploy this pair and does not own its liquidity.

As in run 1, the submitted ReflexCallback cannot call a canonical V2 pair directly (its pair interface predates the V2 reserve and swap signatures), so a small adapter contract sits between the byte identical submitted callback and the real pair. The adapter is ours and is disclosed as ours. The callback deployed here has 5,221 bytes of code, the same as the campaign 1 callback.

## Contracts deployed for this run (fresh set)

Guardian (Reactive Lasna): 0x3ba4da9Da51758C63E9A5CCBAADd26E713937a65
Adapter (Base Sepolia): 0x9ec88F3c9e345545942caef82c59b514A4ED297c, realPair reads back as the public pair above
Callback (Base Sepolia): 0x9BbAB2E14d94D85c79a02DC1f5E5Ce7E51F66509
Position owner (demo wallet): 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3

Deployment transactions: guardian 0xb37e37739f395d66823da557757559e892ade16e838f881eec2cc28d3f24c737 (Lasna), adapter 0x4c369a6e13b8c92669eaa6d5f5a91198c5bfc3f831d7ed3d7b2750dd8aec3372 (Base), callback 0x0aea0c271d9f81453960872d351e6f396b6abda65f5a4e2adbcd8996d7edfdd5 (Base). Arming: setCallback 0x4b07a6edb7088caae44c3d77ea6921db452f529eb3fb5873176d90f2dd123a1e, configure 0x51d07f7fd50162fbe541ed73bc0c827d2bb1ef4e3403e3a4daa5e87f366cbed6, position approval 0x7b9b61a9eeb6a904ed974236ae859b00ba7037d58462a16185520d2b69ac2c9b (Base block 66,844,062). After arming, guardian state read 1 (Armed) and callback status read 0 (Armed).

## Position and band

Position: 4,000,000 NAPE, the same size as run 1, approved to the callback from the demo wallet.

The band was set from live reserves after a preparatory acquisition, following the run 1 convention. Reserves at the start of the run: 0.219905607622268281 WETH and 909,752,272.766140266580492805 NAPE, spot 241,720,316 (1e18 scale). Selling the wallet's whole NAPE balance from that spot could only reach 82.78 percent of spot, too close to a floor 20 percent below spot to also leave the 4,000,000 NAPE position in place, so the demo wallet first bought NAPE with 0.008 ETH through Router02 (transaction 0x5d7fe799bc0e0bc684889b5ea93d6315c6a4663db34c7a63dc1d13913fc16d54, Base block 66,843,954), receiving 31,841,903.360671527554362104 NAPE. Post acquisition reserves: 0.227905607622268281 WETH and 877,910,369.405468739026130701 NAPE, spot 259,600,086.

Band (1e18 scale): stop floor 207,680,068 (80 percent of spot), take profit ceiling 311,520,103 (120 percent of spot), spot inside the band at arming.

## The firing

Trigger: the demo wallet sold 106,741,307.257812161133321997 NAPE into the pool through Router02 (approval 0x99d6a4e42517dac9a014204bab4cbc76e85d039890a39baceb27348b83df57dc, block 66,844,070; swap 0x10bc7d826df42e26b47105f7977580bc5be4a22988375536e148e38cd86353a4, block 66,844,094), receiving 0.024640035217780671 WETH. Reserves immediately after the trigger (block tagged read): 0.20326557240448761 WETH and 984,651,676.663280900159452698 NAPE, spot 206,433,988, which is 0.6 percent below the stop floor, as designed.

Reactive delivery: the guardian fired on Lasna in transaction 0xb5345dc62fd3cc741c09fe8b8ff89aa1bb78693d220d0201d93b974c940329c8, Lasna block 9,844,647.

Callback execution: transaction 0x476d2111429424ce1cf2714817c36191cef67d94b88594c597d77d9e0d9ad210, Base block 66,844,097, three Base blocks after the trigger block. The callback's Executed event records kind 1 (stop loss), observed price 206,433,988, executed price 206,433,988, amount in 4,000,000 NAPE, amount out 0.000819937861977175 WETH. The transaction receipt carries the real pair's Swap and Sync events; the Sync reserves match the final reserves below to the wei.

Final reserves after the execution: 0.202445634542510435 WETH and 988,651,676.663280900159452698 NAPE, spot 204,769,424. Post firing states read back at the time: guardian state 2 (Triggered), callback status 1 (Executed), and the callback's stored lastExecution matches the event above.

## Rearmed and left standing watch

After the firing, the set was rearmed for the same 4,000,000 NAPE position: fresh approval 0x6701b944b38d8e66d01b26cc26f68861a65beff11e9ab72d5c0e1545d69a88f1 (block 66,844,134), callback rearm 0x374662efcb9fd08a20061fb2fb501ecd80aa8c20a211cd538a50a4a641b98a00 (block 66,844,158), guardian rearm 0xb802a2087ad89753e7a351c39bde78e432f2fadea79d939057f8e33c0da196ee (Lasna), and a 0.03 lREACT top up to the guardian 0x8a576e39b29091b0fd7f35fd714904b1c61e4fa1e6204e5941af46065fd8f2dc (Lasna).

Final states, verified by independent direct reads after the run (not from the run's own log): guardian state 1 (Armed), guardian pair reads back as the public pair, guardian lREACT balance 0.0324414; callback status 0 (Armed), callback code 5,221 bytes, allowance from the demo wallet to the callback exactly 4,000,000 NAPE. The set is live and watching the public pool now. Demo wallet balances after the run: 11,348,323.336719099840547302 NAPE, 0.026428210852454042 WETH, 0.008390788447066701 Base ETH, 0.053356912 Lasna lREACT. The pool has had no further traffic since the firing; reserves read identically on two independent RPC endpoints.

## Funding trail

All testnet. Owner wallet to demo wallet, 0.0022 SepETH on Ethereum Sepolia: 0xf14edd2b0ddc61fe596ea31baf1d9ccbd7a1e07d436847b6598fb3e1f47e7b44. Demo wallet converted 0.002 SepETH to 0.21 lREACT through the Reactive faucet contract: 0x33e9d8d84dede689b0899098b62bdfad17da976df72d25f03c97b6913ea57639. Demo wallet claimed 0.016 ETH on Base Sepolia from OpenFaucet against eight proof of work nonces: 0xe0c0e781bc75acb560f09dbe84350340fd37c56124b11b352f15429561ba8734. (The faucet's proof validation does not follow the documented Argon2 mapping; the accepted proofs were computed with the site's own parameters once identified: Argon2d, version 13, hex decoded password, and a pair wise sscanf style salt decoding. The server accepted the claim on that basis.)

## Honest limits

The guarded position is ours, held by the demo wallet, on a pool we do not own; the crossing was driven by our own trigger sale, as in run 1. What this run proves is the protection pattern working on a third party pool, on the stop loss side this time: a Reactive contract saw the public pair cross the floor and sold the position three blocks later with no keeper, bot or server in the loop, and the same set now stands rearmed on the same pool. It does not prove the pattern under organic market volatility, which a testnet pool does not have.

Machine readable record: evidence-sl-2026-12-03.json in this folder.
