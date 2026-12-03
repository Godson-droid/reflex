/* RECORD OF THE ORIGINAL RUN — retained as evidence, not a portable tool.
   This is the proof script exactly as run on 3 Dec 2026. Its absolute paths
   refer to the author's own environment, including the project owner's key
   file, so it will not run from a fresh clone. It is published so the proof
   steps can be read and audited, not re-executed. */
/* Continuous guard live proof — the firings (3 Dec 2026).
   Drives the fresh pair with ordinary owner swaps only:
     Phase A: price 3,000 -> ~2,450 (below the 2,700 floor)  => firing 1
     Phase B: price back to ~3,000 (inside the band)          => guardian re-arms ITSELF
     Phase C: price -> ~2,450 again                           => firing 2
     Phase D: price back to ~3,000                            => guardian re-arms itself again,
                                                                 system left standing watch
   No transaction is sent to the guardian or the callback by anyone in this
   script after deployment: the only owner transactions are token transfers
   and pair swaps. Owner nonces on both chains are recorded around Phase B so
   the absence of any re-arm transaction is itself part of the evidence.
   Keys are never printed. Progress is saved incrementally to run-state.json. */
const fs = require('fs');
const path = require('path');
const { ethers } = require('/home/hatch/workspace/reactive-omni/reflex/web/node_modules/ethers');

const DIR = '/home/hatch/workspace/reactive-omni/continuous-guard';
const STATE = path.join(DIR, 'run-state.json');
const ENV = fs.readFileSync('/home/hatch/workspace/reactive-omni/stopguard/.env', 'utf8');
const PK = (ENV.match(/^PRIVATE_KEY=(.+)$/m) || [])[1].trim();
const BASE = 'https://sepolia.base.org', BASE_LOGS = 'https://base-sepolia-rpc.publicnode.com', LASNA = 'https://lasna-rpc.rnk.dev/';

const rec = JSON.parse(fs.readFileSync(STATE, 'utf8'));
const WETH = rec.steps.tokens.weth, USDC = rec.steps.tokens.usdc;
const PAIR = rec.steps.pair.pair, VAULT = rec.steps.vault.vault;
const GUARDIAN = rec.steps.guardian.guardian, CALLBACK = rec.steps.callback.callback;
const sellToken0 = rec.steps.pair.sellToken0;

const baseP = new ethers.JsonRpcProvider(BASE), baseLogs = new ethers.JsonRpcProvider(BASE_LOGS), lasnaP = new ethers.JsonRpcProvider(LASNA);
const ownerBase = new ethers.Wallet(PK, baseP), ownerLasna = new ethers.Wallet(PK, lasnaP);
const OWNER = ownerBase.address;
const art = (p) => JSON.parse(fs.readFileSync(path.join(DIR, 'out', p), 'utf8'));
const gArt = art('ReflexGuardianContinuous.sol/ReflexGuardianContinuous.json');
const cArt = art('ReflexCallbackContinuous.sol/ReflexCallbackContinuous.json');
const vArt = art('ReflexPositionVault.sol/ReflexPositionVault.json');
const ERC = ['function balanceOf(address) view returns (uint256)', 'function transfer(address,uint256) returns (bool)'];
const PAIRABI = ['function getReserves() view returns (uint112,uint112)', 'function swap(uint256,uint256,address)'];
const weth = new ethers.Contract(WETH, ERC, ownerBase);
const usdc = new ethers.Contract(USDC, ERC, ownerBase);
const pair = new ethers.Contract(PAIR, PAIRABI, ownerBase);
const guardian = new ethers.Contract(GUARDIAN, gArt.abi, lasnaP);
const callback = new ethers.Contract(CALLBACK, cArt.abi, baseP);
const vault = new ethers.Contract(VAULT, vArt.abi, baseP);
const gIface = new ethers.Interface(gArt.abi), cIface = new ethers.Interface(cArt.abi);
const TRIGGERED_T = gIface.getEvent('Triggered').topicHash;
const AUTOREARM_T = gIface.getEvent('AutoRearmed').topicHash;
const EXECUTED_T = cIface.getEvent('Executed').topicHash;
const f = (v) => Number(ethers.formatEther(v));
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
function save() { fs.writeFileSync(STATE, JSON.stringify(rec, null, 2)); }
function log(...a) { console.log(...a); }
rec.proof = rec.proof || {};

async function priceNow() {
  const [r0, r1] = await pair.getReserves();
  return sellToken0 ? f(r1) / f(r0) : f(r0) / f(r1);
}
function outFor(amountIn, rIn, rOut) { const a = amountIn * 997n; return (a * rOut) / (rIn * 1000n + a); }
/* Solve the sell-side (WETH in) input that lands the price at target. */
async function solveSell(target) {
  const [r0, r1] = await pair.getReserves();
  const [rSell, rBuy] = sellToken0 ? [r0, r1] : [r1, r0];
  let lo = 1n, hi = rSell * 3n;
  const priceAfter = (inn) => { const o = outFor(inn, rSell, rBuy); return Number(rBuy - o) / Number(rSell + inn); };
  for (let i = 0; i < 200; i++) { const mid = (lo + hi) / 2n; if (priceAfter(mid) > target) lo = mid; else hi = mid; if (hi - lo <= 10n ** 12n) break; }
  const inn = (lo + hi) / 2n; return { inn, out: outFor(inn, rSell, rBuy), priceAfter: priceAfter(inn) };
}
/* Solve the buy-side (USDC in) input that lands the price at target. */
async function solveBuy(target) {
  const [r0, r1] = await pair.getReserves();
  const [rSell, rBuy] = sellToken0 ? [r0, r1] : [r1, r0]; // sell=WETH, buy=USDC
  let lo = 1n, hi = rBuy * 3n;
  const priceAfter = (inn) => { const o = outFor(inn, rBuy, rSell); return Number(rBuy + inn) / Number(rSell - o); };
  for (let i = 0; i < 200; i++) { const mid = (lo + hi) / 2n; if (priceAfter(mid) < target) lo = mid; else hi = mid; if (hi - lo <= 10n ** 12n) break; }
  const inn = (lo + hi) / 2n; return { inn, out: outFor(inn, rBuy, rSell), priceAfter: priceAfter(inn) };
}
async function swapTo(target, mode) {
  const priceBefore = await priceNow();
  const s = mode === 'sell' ? await solveSell(target) : await solveBuy(target);
  let transferTx, swapTx;
  if (mode === 'sell') {
    transferTx = await weth.transfer(PAIR, s.inn); await transferTx.wait();
    swapTx = sellToken0 ? await pair.swap(0n, s.out, OWNER) : await pair.swap(s.out, 0n, OWNER);
  } else {
    transferTx = await usdc.transfer(PAIR, s.inn); await transferTx.wait();
    swapTx = sellToken0 ? await pair.swap(s.out, 0n, OWNER) : await pair.swap(0n, s.out, OWNER);
  }
  const rc = await swapTx.wait();
  return { mode, target, priceBefore, priceAfterSolved: s.priceAfter, priceAfter: await priceNow(), amountIn: f(s.inn), amountOut: f(s.out), transferTx: transferTx.hash, originTx: swapTx.hash, originBlock: rc.blockNumber };
}
async function waitLasnaLog(topic, fromBlock, timeoutMs, label) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const head = await lasnaP.getBlockNumber();
    for (let from = fromBlock; from <= head; from += 2000) {
      const to = Math.min(from + 1999, head);
      try {
        const logs = await lasnaP.getLogs({ address: GUARDIAN, topics: [topic], fromBlock: from, toBlock: to });
        if (logs.length) return logs[0];
      } catch (e) { /* range too wide or transient: keep polling */ }
    }
    log('  ...waiting for', label, `${Math.round((Date.now() - t0) / 1000)}s`);
    await sleep(10000);
  }
  throw new Error('timeout waiting for ' + label);
}
async function waitBaseLog(topic, fromBlock, timeoutMs, label) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const head = await baseLogs.getBlockNumber();
    try {
      const logs = await baseLogs.getLogs({ address: CALLBACK, topics: [topic], fromBlock, toBlock: head });
      if (logs.length) return logs[0];
    } catch (e) { /* keep polling */ }
    log('  ...waiting for', label, `${Math.round((Date.now() - t0) / 1000)}s`);
    await sleep(10000);
  }
  throw new Error('timeout waiting for ' + label);
}
async function snapshot(label) {
  const [r0, r1] = await pair.getReserves();
  return {
    label,
    guardianState: Number(await guardian.state()),
    fireCount: Number(await guardian.fireCount()),
    autoRearmCount: Number(await guardian.autoRearmCount()),
    guardianLastPrice: f(await guardian.lastPrice()),
    guardianBalanceLREACT: ethers.formatEther(await lasnaP.getBalance(GUARDIAN)),
    callbackStatus: Number(await callback.status()),
    executionCount: Number(await callback.executionCount()),
    vaultWETH: ethers.formatEther(await vault.balance()),
    vaultUSDC: ethers.formatEther(await usdc.balanceOf(VAULT)),
    vaultStandingAllowance: ethers.formatEther(await vault.standingAllowance()),
    pairReserves: [f(r0), f(r1)],
    price: sellToken0 ? f(r1) / f(r0) : f(r0) / f(r1),
    ownerBaseNonce: await baseP.getTransactionCount(OWNER),
    ownerLasnaNonce: await lasnaP.getTransactionCount(OWNER),
    at: new Date().toISOString(),
  };
}

(async () => {
  const TIMEOUT = 8 * 60 * 1000;
  rec.proof.startedAt = new Date().toISOString();
  rec.proof.before = await snapshot('before');
  save(); log('BEFORE', JSON.stringify(rec.proof.before));

  // ---------- Phase A: crash through the floor -> firing 1 ----------
  const lasnaFromA = await lasnaP.getBlockNumber();
  const baseFromA = await baseP.getBlockNumber();
  const swapA = await swapTo(2450, 'sell');
  log('PHASE A swap', JSON.stringify(swapA));
  const trigA = await waitLasnaLog(TRIGGERED_T, lasnaFromA, TIMEOUT, 'Triggered #1');
  const trigAParsed = gIface.parseLog(trigA);
  const execA = await waitBaseLog(EXECUTED_T, baseFromA, TIMEOUT, 'Executed #1');
  const execAParsed = cIface.parseLog(execA);
  rec.proof.firing1 = {
    triggerSwap: swapA,
    reactiveTx: trigA.transactionHash, reactiveBlockLasna: trigA.blockNumber,
    triggeredEvent: { kind: Number(trigAParsed.args[0]), price: f(trigAParsed.args[1]), originTxHashMatches: trigAParsed.args[2] === BigInt(swapA.originTx) },
    callbackTx: execA.transactionHash, callbackBlock: execA.blockNumber,
    latencyBlocksBase: execA.blockNumber - swapA.originBlock,
    executedEvent: { kind: Number(execAParsed.args[0]), observedPrice: f(execAParsed.args[1]), executedPrice: f(execAParsed.args[2]), amountIn: f(execAParsed.args[3]), amountOut: f(execAParsed.args[4]) },
  };
  rec.proof.afterFiring1 = await snapshot('afterFiring1');
  save(); log('FIRING 1', JSON.stringify(rec.proof.firing1, null, 2));

  // ---------- Phase B: recovery into the band -> self re-arm ----------
  const lasnaFromB = await lasnaP.getBlockNumber();
  const noncesBeforeRecovery = { base: await baseP.getTransactionCount(OWNER), lasna: await lasnaP.getTransactionCount(OWNER) };
  const swapB = await swapTo(3000, 'buy');
  log('PHASE B recovery swap', JSON.stringify(swapB));
  const rearmLog = await waitLasnaLog(AUTOREARM_T, lasnaFromB, TIMEOUT, 'AutoRearmed #1');
  const rearmParsed = gIface.parseLog(rearmLog);
  const noncesAfterRearm = { base: await baseP.getTransactionCount(OWNER), lasna: await lasnaP.getTransactionCount(OWNER) };
  rec.proof.rearm1 = {
    recoverySwap: swapB,
    autoRearmTx: rearmLog.transactionHash, autoRearmBlockLasna: rearmLog.blockNumber,
    autoRearmedEventPrice: f(rearmParsed.args[0]),
    ownerNoncesBeforeRecovery: noncesBeforeRecovery,
    ownerNoncesAfterRearmObserved: noncesAfterRearm,
    ownerBaseTxsBetween: noncesAfterRearm.base - noncesBeforeRecovery.base, // exactly the recovery transfer + swap
    ownerLasnaTxsBetween: noncesAfterRearm.lasna - noncesBeforeRecovery.lasna, // zero: the re-arm was not ours
  };
  rec.proof.afterRearm1 = await snapshot('afterRearm1');
  save(); log('REARM 1', JSON.stringify(rec.proof.rearm1, null, 2));
  if (rec.proof.afterRearm1.guardianState !== 1) throw new Error('guardian not Watching after re-arm 1');

  // ---------- Phase C: out of the band again -> firing 2 ----------
  const lasnaFromC = await lasnaP.getBlockNumber();
  const baseFromC = await baseP.getBlockNumber();
  const swapC = await swapTo(2450, 'sell');
  log('PHASE C swap', JSON.stringify(swapC));
  const trigC = await waitLasnaLog(TRIGGERED_T, lasnaFromC, TIMEOUT, 'Triggered #2');
  // waitLasnaLog returns the FIRST match from lasnaFromC; ensure it is the second Triggered overall.
  const execC = await waitBaseLog(EXECUTED_T, baseFromC, TIMEOUT, 'Executed #2');
  const trigCParsed = gIface.parseLog(trigC);
  const execCParsed = cIface.parseLog(execC);
  rec.proof.firing2 = {
    triggerSwap: swapC,
    reactiveTx: trigC.transactionHash, reactiveBlockLasna: trigC.blockNumber,
    triggeredEvent: { kind: Number(trigCParsed.args[0]), price: f(trigCParsed.args[1]), originTxHashMatches: trigCParsed.args[2] === BigInt(swapC.originTx) },
    callbackTx: execC.transactionHash, callbackBlock: execC.blockNumber,
    latencyBlocksBase: execC.blockNumber - swapC.originBlock,
    executedEvent: { kind: Number(execCParsed.args[0]), observedPrice: f(execCParsed.args[1]), executedPrice: f(execCParsed.args[2]), amountIn: f(execCParsed.args[3]), amountOut: f(execCParsed.args[4]) },
  };
  rec.proof.afterFiring2 = await snapshot('afterFiring2');
  save(); log('FIRING 2', JSON.stringify(rec.proof.firing2, null, 2));
  if (rec.proof.afterFiring2.executionCount !== 2) throw new Error('executionCount != 2 after firing 2');

  // ---------- Phase D: restore the price; leave the system standing watch ----------
  const lasnaFromD = await lasnaP.getBlockNumber();
  const swapD = await swapTo(3000, 'buy');
  log('PHASE D restore swap', JSON.stringify(swapD));
  const rearm2Log = await waitLasnaLog(AUTOREARM_T, lasnaFromD, TIMEOUT, 'AutoRearmed #2');
  rec.proof.rearm2 = { restoreSwap: swapD, autoRearmTx: rearm2Log.transactionHash, autoRearmBlockLasna: rearm2Log.blockNumber };
  rec.proof.final = await snapshot('final');
  rec.proof.completedAt = new Date().toISOString();
  save(); log('FINAL', JSON.stringify(rec.proof.final, null, 2));
  if (rec.proof.final.guardianState !== 1 || rec.proof.final.callbackStatus !== 0) { console.error('NOT STANDING WATCH'); process.exit(2); }
  log('PROOF COMPLETE: two firings, two self re-arms, system standing watch');
})().catch(e => { console.error('ERR', e.message.slice(0, 600)); save(); process.exit(1); });
