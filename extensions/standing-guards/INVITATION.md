BRIEF: stand a Reflex guard on your own position in a community pool

What this is

Reflex is a stop loss and take profit guardian that lives inside a Reactive smart contract, entered in the Reactive Omni Buildathon on DoraHacks (build 51175, track Every Second Counts). On 3 December 2026 the project deployed five guard sets of its own onto community Uniswap V2 pools on Base Sepolia that it does not own, and left them standing armed. Every one of those sets protects a position the project bought for the purpose, and the records say so plainly. What would take the picture further is a guard in the same pools protecting a position that belongs to someone else: yours.

The ask

Using your own wallet and your own testnet funds, take a position in one of the community pools below (or another live WETH pair on the same factory), arm a Reflex guard on it through the published contracts, and leave it standing. Then return the evidence listed at the end. Nothing about the run should pass through the project: no funds from project wallets, no project keys, no project transactions. If any step seems to require project help, stop and say so instead, because that itself is a finding.

The pools

The community deployment is the Uniswap V2 factory 0x7Ae58f10f7849cA6F5fB71b7f45CB416c9204b1e on Base Sepolia, with Router02 at 0x1689E7B1F10000AE47eBfE339a4f69dECd19F602. The five pools the project already guards, any of which you are welcome to join:

1. WETH/NAPE, pair 0xB450E2eb164cBAEA5BE52Ec2fE8cdCe8280Efa89, token 0x611770F3758ebd14D9dD29d9652e390d9EB9Ba50
2. WETH/cbvcvb, pair 0xc0aea756b9e6d8af1966d4a70f691cf0e1f6e9fb, token 0xa39a33829857126240020740bac18f7d9e8f6972
3. WETH/bby1, pair 0x044f95a83549a51ca164c5d689d34bc1b6dc8d3d, token 0xc1f7231a64134dcc02ecb65527199fa4b24ff71e
4. WETH/xxx, pair 0xae685c6667c948c2db55bfe106c1f4dfb1c86ee9, token 0xa4ddf772630900f5952053b79ab91148e82e9b2c
5. WETH/BADO, pair 0x5f235fd13052921f4c8f814888452f734c0f38ca, token 0xf1fcf16005ca5b002c399f1c2415c28e0247b75f

Any other live pair from the same factory is equally acceptable; the scan of all 11,216 pairs is in the repository, in the standing guards folder under extensions.

Where the working documents live

Project repo: https://github.com/Godson-droid/reflex
The adapter runbook, which is the flow for guarding a canonical Uniswap V2 pair, is in the repository under the public pool records, and the five project sets are documented set by set in extensions/standing-guards, including a final verification script that reads every set back from the chain. The guardian and callback contracts are the submitted ones, unchanged; the callback is the same 5,221 byte contract in every set. A canonical V2 pair needs the small adapter contract described in the runbook, because the callback speaks to the pair through it.
Submission page, for context only: https://dorahacks.io/build/51175

What you need

1. A wallet you control, able to work on Base Sepolia and on Reactive Lasna.
2. A small amount of Base Sepolia ETH, from any public faucet, for gas, the position itself, and the 0.00005 ETH the callback contract is funded with.
3. lREACT on Lasna for the guardian. Send a little Ethereum Sepolia ETH to the Reactive faucet contract 0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 and lREACT arrives on Lasna at the same address. The project sets carry 0.55 lREACT each, which covers the subscription and one firing with room to spare.

The run

1. Acquire your position: swap a small amount of ETH through Router02 for the pool token, in your own wallet. The size is yours to choose.
2. Deploy the adapter and the callback on Base Sepolia, and the guardian on Reactive Lasna, following the runbook.
3. Set your band, a stop loss floor and a take profit ceiling either side of the spot price at arming time, in the price terms the runbook uses. A band of 80 to 120 percent of spot matches the project sets, but the choice is yours.
4. Approve the protected amount from your wallet to your callback, configure the guardian, and arm both contracts.
5. Read the result back with your own tooling: the guardian state on Lasna should read Armed, the callback status on Base Sepolia should read Armed, and the allowance should equal the protected amount.
6. Leave it standing. Do not drive the price to fire it; a firing is welcome if the market provides one, but standing armed is the whole ask. If it does fire before the deadline, include the firing hashes in your evidence.

Evidence to return

1. Your wallet address.
2. The pool and token, and the swap hash for the position you acquired, with the amount.
3. The guardian, callback and adapter addresses.
4. The band you set, as floor and ceiling, and the spot at arming.
5. The deployment and arming transaction hashes.
6. The guardian state, callback status and allowance you read back after arming.
7. One or two sentences in your own words on how the flow felt to use, including anything that confused you or failed along the way. Friction reported honestly is as valuable as a clean run.

Terms

Testnet only. No real funds exist anywhere in this system and none are asked for. Lasna takes legacy transactions at a gas price of about 102 to 120 gwei. Please complete the arming before Saturday 5 December 2026, 21:00 West Africa Time if you can; sooner is better, because the evidence closes with the submission window.

What happens with it

Your set will be verified independently against the chain records, the same way the project verifies its own, and added to the standing guards records in the repository. If it checks out, it may be cited on the submission page, described exactly as what it is: an independent holder standing a Reflex guard on their own position in a community pool. Your wallet address and hashes would be printed as part of that citation. If you would rather not be cited, say so when you return the evidence and it will be used only as a private check.
