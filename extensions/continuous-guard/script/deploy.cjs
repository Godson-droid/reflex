/* RECORD OF THE ORIGINAL RUN — retained as evidence, not a portable tool.
   This is the deployment script exactly as run on 3 Dec 2026. Its absolute
   paths refer to the author's own environment, including the project owner's
   key file, so it will not run from a fresh clone. It is published so the
   deployment steps can be read and audited, not re-executed. */
/* Continuous guard live proof — deployment (3 Dec 2026).
   Deploys a FRESH ReflexPair with fresh mock tokens on Base Sepolia, the
   ReflexPositionVault, ReflexGuardianContinuous on Lasna and
   ReflexCallbackContinuous on Base Sepolia; seeds the pair at a price of
   3,000, funds the vault with a 30 WETH position (3 tranches of 10), wires
   everything and reads the armed state back from both chains.
   Keys are never printed. State is saved incrementally to run-state.json. */
const fs = require('fs');
const path = require('path');
const { ethers } = require('/home/hatch/workspace/reactive-omni/reflex/web/node_modules/ethers');

const DIR = '/home/hatch/workspace/reactive-omni/continuous-guard';
const ENV = fs.readFileSync('/home/hatch/workspace/reactive-omni/stopguard/.env', 'utf8');
const PK = (ENV.match(/^PRIVATE_KEY=(.+)$/m) || [])[1].trim();
const BASE = 'https://sepolia.base.org', LASNA = 'https://lasna-rpc.rnk.dev/';
const PROXY = '0x476F44b11F5C942c58f4c8E3d0300E5710743585'; // Base Sepolia callback proxy
const LASGAS = { type: 0, gasPrice: 102000000000n };        // Lasna legacy, as proven
const GUARDIAN_VALUE = ethers.parseEther('0.15');           // lREACT into the guardian (2+ firings)
const CALLBACK_VALUE = ethers.parseEther('0.00002');        // ETH into the callback (a delivery bills ~0.0000034, measured 2026-11-15)

const SEED_WETH = ethers.parseEther('100');
const SEED_USDC = ethers.parseEther('300000');              // price 3,000 USDC/WETH
const SL = 2700n * 10n ** 18n, TP = 3300n * 10n ** 18n;
const TRANCHE = ethers.parseEther('10');
const POSITION = ethers.parseEther('30');

const baseP = new ethers.JsonRpcProvider(BASE), lasnaP = new ethers.JsonRpcProvider(LASNA);
const ownerBase = new ethers.Wallet(PK, baseP), ownerLasna = new ethers.Wallet(PK, lasnaP);
const OWNER = ownerBase.address;
const art = (p) => JSON.parse(fs.readFileSync(path.join(DIR, 'out', p), 'utf8'));
const ERC = ['function balanceOf(address) view returns (uint256)', 'function mint(address,uint256)', 'function transfer(address,uint256) returns (bool)', 'function approve(address,uint256) returns (bool)', 'function allowance(address,address) view returns (uint256)'];
const rec = { startedAt: new Date().toISOString(), owner: OWNER, steps: {} };
const STATE = path.join(DIR, 'run-state.json');
function save() { fs.writeFileSync(STATE, JSON.stringify(rec, null, 2)); }
function log(...a) { console.log(...a); }
const f = (v) => Number(ethers.formatEther(v));

(async () => {
  log('owner', OWNER);
  log('Base ETH', ethers.formatEther(await baseP.getBalance(OWNER)), '| Lasna lREACT', ethers.formatEther(await lasnaP.getBalance(OWNER)));

  // 1. Fresh mock tokens.
  const mArt = art('MockERC20.sol/MockERC20.json');
  const wethFac = new ethers.ContractFactory(mArt.abi, mArt.bytecode.object, ownerBase);
  const wethC = await wethFac.deploy('Wrapped Ether (continuous guard)', 'CWETH');
  const wethTx = wethC.deploymentTransaction().hash; await wethC.waitForDeployment();
  const WETH = await wethC.getAddress();
  const usdcC = await wethFac.deploy('USD Coin (continuous guard)', 'CUSDC');
  const usdcTx = usdcC.deploymentTransaction().hash; await usdcC.waitForDeployment();
  const USDC = await usdcC.getAddress();
  rec.steps.tokens = { weth: WETH, wethDeployTx: wethTx, usdc: USDC, usdcDeployTx: usdcTx }; save();
  log('tokens', WETH, USDC);

  const weth = new ethers.Contract(WETH, ERC, ownerBase);
  const usdc = new ethers.Contract(USDC, ERC, ownerBase);
  let t = await weth.mint(OWNER, ethers.parseEther('10000')); await t.wait();
  const mintW = t.hash;
  t = await usdc.mint(OWNER, ethers.parseEther('5000000')); await t.wait();
  rec.steps.mints = { wethTx: mintW, usdcTx: t.hash }; save();

  // 2. Fresh pair, seeded at 3,000.
  const pArt = art('ReflexPair.sol/ReflexPair.json');
  const pairFac = new ethers.ContractFactory(pArt.abi, pArt.bytecode.object, ownerBase);
  const pairC = await pairFac.deploy(WETH, USDC);
  const pairTx = pairC.deploymentTransaction().hash; await pairC.waitForDeployment();
  const PAIR = await pairC.getAddress();
  const pair = new ethers.Contract(PAIR, ['function token0() view returns (address)', 'function token1() view returns (address)', 'function getReserves() view returns (uint112,uint112)', 'function mint(address) returns (uint256)', 'function swap(uint256,uint256,address)'], ownerBase);
  const token0 = await pair.token0();
  const sellToken0 = token0.toLowerCase() === WETH.toLowerCase();
  t = await weth.transfer(PAIR, SEED_WETH); await t.wait(); const seedWTx = t.hash;
  t = await usdc.transfer(PAIR, SEED_USDC); await t.wait(); const seedUTx = t.hash;
  t = await pair.mint(OWNER); const seedRc = await t.wait();
  const [r0, r1] = await pair.getReserves();
  const price = sellToken0 ? f(r1) / f(r0) : f(r0) / f(r1);
  rec.steps.pair = { pair: PAIR, deployTx: pairTx, token0, sellToken0, seedWethTx: seedWTx, seedUsdcTx: seedUTx, seedMintTx: t.hash, seedMintBlock: seedRc.blockNumber, reserves: [f(r0), f(r1)], startPrice: price };
  save(); log('pair', PAIR, 'sellToken0', sellToken0, 'price', price);
  if (Math.abs(price - 3000) > 0.001) throw new Error('seed price off: ' + price);

  // 3. Vault.
  const vArt = art('ReflexPositionVault.sol/ReflexPositionVault.json');
  const vaultFac = new ethers.ContractFactory(vArt.abi, vArt.bytecode.object, ownerBase);
  const vaultC = await vaultFac.deploy(WETH);
  const vaultTx = vaultC.deploymentTransaction().hash; await vaultC.waitForDeployment();
  const VAULT = await vaultC.getAddress();
  rec.steps.vault = { vault: VAULT, deployTx: vaultTx }; save();
  log('vault', VAULT);

  // 4. Guardian on Lasna, funded with lREACT.
  const gArt = art('ReflexGuardianContinuous.sol/ReflexGuardianContinuous.json');
  const gFac = new ethers.ContractFactory(gArt.abi, gArt.bytecode.object, ownerLasna);
  const gC = await gFac.deploy(84532, PAIR, 84532, { ...LASGAS, value: GUARDIAN_VALUE });
  const gTx = gC.deploymentTransaction().hash; await gC.waitForDeployment();
  const GUARDIAN = await gC.getAddress();
  rec.steps.guardian = { guardian: GUARDIAN, deployTx: gTx, fundedLREACT: '0.15' }; save();
  log('guardian', GUARDIAN, gTx);

  // 5. Callback on Base Sepolia, funded with a little ETH.
  const cArt = art('ReflexCallbackContinuous.sol/ReflexCallbackContinuous.json');
  const cFac = new ethers.ContractFactory(cArt.abi, cArt.bytecode.object, ownerBase);
  const cC = await cFac.deploy(PROXY, GUARDIAN, PAIR, VAULT, sellToken0, TRANCHE, SL, TP, { value: CALLBACK_VALUE });
  const cTx = cC.deploymentTransaction().hash; await cC.waitForDeployment();
  const CALLBACK = await cC.getAddress();
  rec.steps.callback = { callback: CALLBACK, deployTx: cTx, fundedETH: '0.00002' }; save();
  log('callback', CALLBACK, cTx);

  // 6. Wiring: guardian -> callback, band; vault tranche + callback; position deposit.
  const gc = new ethers.Contract(GUARDIAN, gArt.abi, ownerLasna);
  t = await gc.setCallback(CALLBACK, LASGAS); await t.wait();
  rec.steps.setCallbackTx = t.hash; save(); log('setCallback', t.hash);
  t = await gc.configure(sellToken0, SL, TP, LASGAS); await t.wait();
  rec.steps.configureTx = t.hash; save(); log('configure', t.hash);

  const vault = new ethers.Contract(VAULT, [...vArt.abi], ownerBase);
  t = await vault.setTranche(TRANCHE); await t.wait();
  rec.steps.setTrancheTx = t.hash; save(); log('setTranche', t.hash);
  t = await vault.setCallback(CALLBACK); await t.wait();
  rec.steps.vaultSetCallbackTx = t.hash; save(); log('vault setCallback', t.hash);
  t = await weth.approve(VAULT, POSITION); await t.wait();
  rec.steps.approveVaultTx = t.hash; save();
  t = await vault.deposit(POSITION); await t.wait();
  rec.steps.depositTx = t.hash; save(); log('deposit', t.hash);

  // 7. Read back the armed state from both chains.
  const gcR = new ethers.Contract(GUARDIAN, gArt.abi, lasnaP);
  const ccR = new ethers.Contract(CALLBACK, cArt.abi, baseP);
  const vR = new ethers.Contract(VAULT, vArt.abi, baseP);
  rec.armed = {
    guardianState: Number(await gcR.state()),              // 1 = Watching
    guardianCallback: await gcR.callbackContract(),
    guardianFireCount: Number(await gcR.fireCount()),
    guardianAutoRearmCount: Number(await gcR.autoRearmCount()),
    guardianBalanceLREACT: ethers.formatEther(await lasnaP.getBalance(GUARDIAN)),
    callbackStatus: Number(await ccR.status()),             // 0 = Armed
    callbackExecutionCount: Number(await ccR.executionCount()),
    callbackBalanceETH: ethers.formatEther(await baseP.getBalance(CALLBACK)),
    vaultBalanceWETH: ethers.formatEther(await vR.balance()),
    vaultStandingAllowance: ethers.formatEther(await vR.standingAllowance()),
    band: { sellToken0, stopLoss: '2700', takeProfit: '3300', trancheWETH: '10', positionWETH: '30' },
    readAt: new Date().toISOString(),
  };
  save();
  log('ARMED', JSON.stringify(rec.armed, null, 2));
  if (rec.armed.guardianState !== 1 || rec.armed.callbackStatus !== 0) { console.error('NOT ARMED'); process.exit(2); }
  log('DEPLOY COMPLETE');
})().catch(e => { console.error('ERR', e.message.slice(0, 600)); save(); process.exit(1); });
