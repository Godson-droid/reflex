# Standing guards, 3 December 2026

Five new Reflex one shot guard sets were deployed, armed and verified on 3 December 2026, and left standing. Four guard positions in community Uniswap V2 pools on Base Sepolia that this project does not own (Part A); the fifth is a tight band set on the WETH/NAPE pool, placed so that any later firing is the market's own move (Part B). Every set follows the proven flow of the community pool runs of 2 and 3 December 2026 exactly: a ReflexGuardian on Reactive Lasna subscribed to the real pair's Sync events, a ReflexV2Adapter on Base Sepolia, and the unmodified ReflexCallback (5,221 bytes) holding the exit instruction. None of the five sets was triggered by us.

What these guards protect, stated exactly: each set protects a position in that pool held by the demo wallet 0xFeBfC6A860840B58C0179Acace684c887c8D2fd3, acquired on the open market through the pool's own router, sitting in the pool alongside everyone else's liquidity. That is the same shape as the earlier WETH/NAPE guard. Nothing stronger is claimed.

## Pool selection (Part A)

The whole factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e was scanned off chain (scan-result.json in the working folder): 11,216 pairs, 877 with live reserves, 138 live WETH pairs. The four chosen pools are the deepest live WETH pairs with distinct tokens, after the NAPE pair itself: cbvcvb (10.355 WETH in pool), bby1 (9.5), xxx (9.5) and BADO (3.7). Each candidate token's name, symbol and decimals were read on chain, and the four are genuinely different contracts. Several other top pairs share identical reserve patterns or the same token name across different contracts; the chosen four are distinct. Each token also passed the deployment script's own sanity checks: metadata reads, and a dust approve plus transferFrom self spend before the full approval, which is the same check that protects against fee on transfer or non transferable tokens.

## The five sets

Band figures are in PriceMath.spotPrice terms (the price of the sold token in WETH, scaled by 1e18), read from live reserves at arming time. Part A bands are a floor at 80 percent of spot and a ceiling at 120 percent. Every guardian holds exactly 0.55 lREACT, every guardian reads state 1 (Armed), every callback reads status 0 (Armed), and every allowance equals its protected position, all confirmed in one independent final pass after all five deployments (verification-final.json).

### B-nape-tight (Part B, WETH/NAPE)

- Pair 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89; token NastyPEPE (NAPE), 0x611770F3758ebd14D9dD29d9652e390d9EB9Ba50.
- Position: 23,759,405.735975958816811306 NAPE, acquired for 0.005 ETH.
- Spot at arming 214,993,570; floor 208,543,762 (97 percent); ceiling 221,443,377 (103 percent).
- Guardian 0xe967F642e192D8Cb325686B23e5148F7bE33369A; callback 0x02fE3867e72122b8e722098B3251F75CA7FE9F36; adapter 0xfb5Cc8580c948Aa9ecfb9a4b7A1759F01A26a100.
- One caution was handled before arming. The earlier stop loss set on this pool (guardian 0x3ba4da9Da51758C63E9A5CCBAADd26E713937a65, floor 207,680,068) was already armed, and the live spot (204,769,424) sat below its floor; it had not fired only because no Sync had occurred since its rearm. The Part B acquisition was preflighted by exact simulation: the 0.005 ETH buy moved the spot to 214,993,570, inside that set's band, so the buy's own Sync did not fire it. Its state was re read after the deployment: still 1 (Armed), untouched. The first NAPE set (guardian 0x6488A13A52386F301c43A7a73A263F17e150448E) reads state 2: it fired during its own run on 2 December and was never rearmed, so it is not a standing guard; it was left exactly as it was.
- After this set was armed, no further swaps were made on the NAPE pair from any project wallet, and none will be. The pair's spot at the final verification was still 214,993,570, unchanged since arming.

### A1-cbvcvb

- Pair 0xc0aea756b9e6d8af1966d4a70f691cf0e1f6e9fb; token cbvcvb (cbvcvb), 0xa39a33829857126240020740bac18f7d9e8f6972.
- Position: 941,750.024578455393476974 cbvcvb, acquired for 0.02 ETH.
- Spot at arming 21,214,241,862; floor 16,971,393,489; ceiling 25,457,090,234.
- Guardian 0x5Fa13877BD26D4df297540cf3050D360BFCca56E; callback 0x92b4C60bD490aB80417dD6f810410ce4Ca5c733f; adapter 0x8F128463942c291F689824095E666eD5AE7B40d4.

### A2-bby1

- Pair 0x044f95a83549a51ca164c5d689d34bc1b6dc8d3d; token bby1 (bby1), 0xc1f7231a64134dcc02ecb65527199fa4b24ff71e.
- Position: 1,026,329.99787813788742366 bby1, acquired for 0.02 ETH.
- Spot at arming 19,469,350,977; floor 15,575,480,781; ceiling 23,363,221,172.
- Guardian 0xa4937Fb05eF6a0A52828294197E08096A18579A8; callback 0xED3549524fFDA9970195eDF754e5652a8b4568e0; adapter 0x0Af2508b69cb4E8147aE923a502B418BDc185C4e.

### A3-xxx

- Pair 0xae685c6667c948c2db55bfe106c1f4dfb1c86ee9; token xxx (xxx), 0xa4ddf772630900f5952053b79ab91148e82e9b2c.
- Position: 1,026,329.99787813788742366 xxx, acquired for 0.02 ETH.
- Spot at arming 19,469,350,977; floor 15,575,480,781; ceiling 23,363,221,172.
- Guardian 0xD04464Fd425121fa990aE10c5CF4B0816E66eBB0; callback 0x94A4651C2dEFBBa30935997e79700d84c05Dba41; adapter 0xb583A7200E956d65A5915a2737c87De8577f149a.
- A2 and A3's pools are templated pools with identical reserves (9.5 WETH against 490,000,000 tokens), so identical buys returned identical amounts and bands. The tokens are different contracts with different names, verified on chain.

### A4-bado

- Pair 0x5f235fd13052921f4c8f814888452f734c0f38ca; token bad omen2 (BADO), 0xf1fcf16005ca5b002c399f1c2415c28e0247b75f, a small supply token (106,500 total, 26,500 in the pool at selection time).
- Position: 142.047990021325337506 BADO, acquired for 0.02 ETH.
- Spot at arming 141,133,878,633,369; floor 112,907,102,906,695; ceiling 169,360,654,360,042.
- Guardian 0x7E85cBc58c2A24D9c4B7C243491Aef41F17f85bE; callback 0x0612F02f8CEe9070181890Ba4DD26C733C836BB2; adapter 0x550f8e4d7743a5EF2DE65f266dB6cB40d1dCc12c.

## Funding trail and balances

All spending was testnet and modest. lREACT came from the owner wallet by direct transfer (no faucet conversion was needed): 4.5 lREACT to the demo wallet, transaction 0x779fbc53da4a89a0413216045907a9437a8961fbbe42c0be82e2dac144e82cad. Base Sepolia ETH was topped up through OpenFaucet proof of work claims, the same public route the 3 December stop loss run used: 25 proofs claimed 0.05 ETH to the demo wallet (transaction 0xb4d88ef983ec09ca847d7da94f59d564e14ead1ff26b1ea396b3ce7c910215fa), the demo wallet's 0.026428210852454042 WETH was unwrapped to ETH (transaction 0xf7929537c3c9f5859b89280197edff484f162b49798dc9869d5945b411a3025e), and a second claim of 9 proofs paid 0.018 ETH to the owner wallet (transaction 0x015ba7513d2732c6c62543841d603451e81b34bd19bc956b8b062c0717914d4a), of which 0.0175 ETH was forwarded to the demo wallet (transaction 0x4f103330c97dd81cdbdc79388a5787cf689b994e411e4af15fb2810ef3582a02) to cover the final set.

Balances before the work (3 December 2026, at the start):

- Demo wallet: Base Sepolia 0.008390788447066701 ETH plus 0.026428210852454042 WETH; Lasna 0.053356912 lREACT; Ethereum Sepolia 0.000499999998754028 ETH.
- Owner wallet: Base Sepolia 0.000027272105258008 ETH; Lasna 42.977377491998752164 lREACT; Ethereum Sepolia 0.000299999982435896 ETH.

Balances after the work (final verification pass):

- Demo wallet: Base Sepolia 0.016484497075014511 ETH; Lasna 1.197763952 lREACT; Ethereum Sepolia 0.000499999998754028 ETH (unchanged).
- Owner wallet: Base Sepolia 0.000525143238911676 ETH; Lasna 38.475025491998752164 lREACT; Ethereum Sepolia 0.000299999982435896 ETH (unchanged).

## Verification

Each deployment script verified its own set by fresh reads, including a second Base Sepolia RPC, before reporting success: guardian state 1, callback status 0, allowance equal to the position, callback amount and band equal to the configured band, guardian callback and pair reads correct, adapter realPair correct, guardian lREACT at least 0.5, and pair reserves identical before and after arming. A separate final pass (verify-final.cjs, output verification-final.json) then re read all five sets cold, plus the two pre existing NAPE sets: all five new sets pass every check, the pre existing stop loss set is still armed, and the pre existing take profit set is still in its fired state. Per set records and machine readable evidence sit alongside this summary.
