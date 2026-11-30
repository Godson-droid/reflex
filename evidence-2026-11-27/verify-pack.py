#!/usr/bin/env python3
"""Reflex evidence pack verifier (2026-11-27 run; strengthened 2026-11-29).

Checks every row of evidence-pack.json against the chain receipts on
Base Sepolia and Reactive Lasna, and reports the headline totals as
the sums of the pack values that passed those checks. For every
recorded loop it checks: the trigger receipt (status, block, and both
the pair Sync and the pair Swap event), the guardian Triggered
receipt on Lasna (status, block, kind, and that it names the trigger
swap as its origin), and the callback receipt (status, block, and an
Executed event whose amount in is exactly 10 WETH and whose amount
out sits within 0.01 USDC of the recorded USDC amount). Fleet rows
are checked the same way against each position's own guardian and
callback contracts, and the shared fleet event origin receipt is
fetched and validated once (status, block, pair Sync and Swap) and
applied to every fleet row.

Two further Reactive Network side checks run for every row. The
network's own block record (rnk_getCallBackLogs for the reactive
block) must contain an entry for the row's reactive transaction whose
callback log names Base Sepolia (chain 84532), the row's guardian as
requester and the row's callback contract as destination. And the
system contract's getCallbacks(reactiveTxHash) record is queried for
every reactive transaction: any record returned must name the row's
guardian as the requesting sender, Base Sepolia (chain 84532) as the
destination chain and the row's callback transaction as the destination
transaction, and carry no error data.
Lasna currently retains no getCallbacks records for these November
2026 transactions (every query returns an empty array, which
Reactive's own documentation defines as "no callback has been
recorded yet", not a failed delivery), so the getCallbacks result is
reported as coverage rather than gated; delivery of every callback is
proven by its destination receipt and by the block record check above.

Finally, origin and callback block timestamps are fetched from Base
Sepolia and the elapsed seconds between them are reported (medians)
alongside the block counts.

Usage: python3 verify-pack.py [evidence-pack.json]
Exit code 0 means every gated check passed and the totals match the pack.
"""
import json, statistics, sys, time
import requests

BASE = 'https://sepolia.base.org'
LASNA = 'https://lasna-rpc.rnk.dev/'
PAIR = '0x1bC9aB7D74f12897A44717B9497478e2b01CE2D6'.lower()
GUARD = '0x057A04Ad09c9A1fD83088F9863E81b181f8a4D9A'.lower()
CB = '0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0'.lower()
SYSTEM = '0x8888888888888888888888888888888888888888'
GET_CALLBACKS_SELECTOR = '9f3186d5'  # getCallbacks(uint256)
BASE_CHAIN_ID = 84532
SYNC = '0x1c411e9a96e071241c2f21f7726b17ae89e3cab4c78be50e062b03a9fffbbad1'
SWAP = '0xd78ad95fa46c994b6551d0da85fc275fe613ce37657fb8d5e3d130840159d822'
TRIG = '0xe591eec20cfbb8fce2d26b7f7fd4673cc915a4bdbf07bf043fa67ebbe5c224f9'
EXEC = '0xd85b04e957801b15659f520e902c6ca58689fded0098fcea0a864cf29dec361d'
KIND = {'stop-loss': 1, 'take-profit': 2}

S = requests.Session()

def rpc(url, method, params):
    for attempt in range(4):
        try:
            r = S.post(url, json={'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': params}, timeout=30)
            d = r.json()
            if 'result' in d:
                return d['result']
        except Exception:
            pass
        time.sleep(1.5 * (attempt + 1))
    return None

def receipt(url, tx):
    return rpc(url, 'eth_getTransactionReceipt', [tx])

def words(data):
    return [int(data[i:i + 64], 16) for i in range(2, len(data), 64)]

_ts_cache = {}
def block_ts(block):
    if block not in _ts_cache:
        b = rpc(BASE, 'eth_getBlockByNumber', [hex(block), False])
        _ts_cache[block] = int(b['timestamp'], 16) if b else None
    return _ts_cache[block]

_rnk_cache = {}
def rnk_block(block):
    if block not in _rnk_cache:
        _rnk_cache[block] = rpc(LASNA, 'rnk_getCallBackLogs', [block])
    return _rnk_cache[block]

def check_rnk_callback(reactive_block, reactive_tx, guardian, callback):
    """The Reactive block record must tie this reactive transaction to a
    callback request naming Base Sepolia, the guardian and the callback
    contract. Returns a list of errors (empty when the record checks out)."""
    entries = rnk_block(reactive_block)
    if entries is None:
        return ['rnk query failed']
    mine = [e for e in entries if (e.get('trx') or {}).get('hash', '').lower() == reactive_tx.lower()]
    if not mine:
        return ['no RNK callback entry']
    for e in mine:
        for g in e.get('logs') or []:
            t = g.get('topics') or []
            if (len(t) >= 4 and int(t[1], 16) == BASE_CHAIN_ID
                    and t[2].lower().endswith(guardian.lower().replace('0x', ''))
                    and t[3].lower().endswith(callback.lower().replace('0x', ''))):
                return []
    return ['RNK callback mismatch']

def get_callbacks(reactive_tx):
    """Query the system contract's record for one reactive transaction.
    Returns a list of (uint, address, uint, uint, uint, err_bytes) tuples,
    [] when no record is retained, or None when the query itself failed."""
    data = '0x' + GET_CALLBACKS_SELECTOR + '%064x' % int(reactive_tx, 16)
    raw = rpc(LASNA, 'eth_call', [{'to': SYSTEM, 'data': data}, 'latest'])
    if raw is None:
        return None
    h = raw[2:] if raw.startswith('0x') else raw
    if len(h) < 128:
        return []
    w = [h[i:i + 64] for i in range(0, len(h), 64)]
    arr = int(w[0], 16) // 32  # word index of the array length
    n = int(w[arr], 16)
    out = []
    for i in range(n):
        base = arr + 1 + int(w[arr + 1 + i], 16) // 32
        head = w[base:base + 6]
        boff = base + int(head[5], 16) // 32
        blen = int(w[boff], 16)
        err = bytes.fromhex(''.join(w[boff + 1:])[:blen * 2]) if blen else b''
        out.append((int(head[0], 16), '0x' + head[1][-40:].lower(),
                    int(head[2], 16), int(head[3], 16), int(head[4], 16), err))
    return out

def check_execution(cb_receipt, cb_addr, expect_block, expect_out):
    errs = []
    if not cb_receipt or int(cb_receipt['status'], 16) != 1:
        return ['callback status']
    if int(cb_receipt['blockNumber'], 16) != expect_block:
        errs.append('callback block')
    ex = [g for g in cb_receipt['logs'] if g['address'].lower() == cb_addr and g['topics'][0] == EXEC]
    if not ex:
        errs.append('no Executed')
    else:
        w = words(ex[0]['data'])
        if w[2] != 10 * 10 ** 18:
            errs.append(f'amountIn {w[2]}')
        if abs(w[3] / 1e18 - expect_out) > 0.01:
            errs.append(f"amountOut chain {w[3] / 1e18} vs pack {expect_out}")
    return errs

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else 'evidence-pack.json'
    pack = json.load(open(path))
    bad = []
    total_usdc = 0.0
    total_weth = 0.0
    elapsed_loops = []
    rnk_ok = 0
    cbrec_found = 0
    cbrec_rows = 0
    for row in pack['loops']:
        errs = []
        ro = receipt(BASE, row['triggerTx'])
        if not ro or int(ro['status'], 16) != 1:
            errs.append('origin status')
        elif int(ro['blockNumber'], 16) != row['triggerBlock']:
            errs.append('origin block')
        else:
            if not any(g['address'].lower() == PAIR and g['topics'][0] == SYNC for g in ro['logs']):
                errs.append('no Sync')
            if not any(g['address'].lower() == PAIR and g['topics'][0] == SWAP for g in ro['logs']):
                errs.append('no Swap')
        rr = receipt(LASNA, row['reactiveTx'])
        if not rr or int(rr['status'], 16) != 1:
            errs.append('reactive status')
        elif int(rr['blockNumber'], 16) != row['reactiveBlock']:
            errs.append('reactive block')
        else:
            tg = [g for g in rr['logs'] if g['address'].lower() == GUARD and g['topics'][0] == TRIG]
            if not tg:
                errs.append('no Triggered')
            else:
                g = tg[0]
                if int(g['topics'][1], 16) != KIND[row['type']]:
                    errs.append('trigger kind')
                w = words(g['data'])
                if len(w) >= 2 and w[1] != int(row['triggerTx'], 16):
                    errs.append('trigger originTxHash')
        errs += check_execution(receipt(BASE, row['callbackTx']), CB, row['callbackBlock'], row['usdcSold'])
        if row['callbackBlock'] - row['triggerBlock'] != row['latencyBlocks']:
            errs.append('latency mismatch')
        rnk_errs = check_rnk_callback(row['reactiveBlock'], row['reactiveTx'], GUARD, CB)
        errs += rnk_errs
        if not rnk_errs:
            rnk_ok += 1
        recs = get_callbacks(row['reactiveTx'])
        cbrec_rows += 1
        if recs is None:
            errs.append('getCallbacks query failed')
        elif recs:
            cbrec_found += 1
            if not any(r[1] == GUARD and r[3] == BASE_CHAIN_ID and r[4] == int(row['callbackTx'], 16)
                       and r[5] == b'' for r in recs):
                errs.append('getCallbacks record mismatch')
        if errs:
            bad.append((row['n'], errs))
        else:
            total_usdc += row['usdcSold']
            total_weth += row['wethSold']
            t0, t1 = block_ts(row['triggerBlock']), block_ts(row['callbackBlock'])
            if t0 is not None and t1 is not None:
                elapsed_loops.append(t1 - t0)
    # The shared fleet event origin receipt, fetched and validated once.
    fleet_origin_errs = []
    if pack['fleet']:
        f0 = pack['fleet'][0]
        fo = receipt(BASE, f0['eventOriginTx'])
        if not fo or int(fo['status'], 16) != 1:
            fleet_origin_errs.append('fleet origin status')
        elif int(fo['blockNumber'], 16) != f0['eventOriginBlock']:
            fleet_origin_errs.append('fleet origin block')
        else:
            if not any(g['address'].lower() == PAIR and g['topics'][0] == SYNC for g in fo['logs']):
                fleet_origin_errs.append('fleet origin no Sync')
            if not any(g['address'].lower() == PAIR and g['topics'][0] == SWAP for g in fo['logs']):
                fleet_origin_errs.append('fleet origin no Swap')
    fleet_usdc = 0.0
    fleet_weth = 0.0
    elapsed_fleet = []
    for row in pack['fleet']:
        errs = list(fleet_origin_errs)
        rr = receipt(LASNA, row['reactiveTx'])
        if not rr or int(rr['status'], 16) != 1:
            errs.append('reactive status')
        elif int(rr['blockNumber'], 16) != row['reactiveBlock']:
            errs.append('reactive block')
        else:
            tg = [g for g in rr['logs'] if g['address'].lower() == row['guardian'].lower() and g['topics'][0] == TRIG]
            if not tg:
                errs.append('no Triggered')
            else:
                # Fleet rows record no per-row type: the shared fleet event
                # was a downward crash to the stop target (pack fleetEvent:
                # 2,008.72 -> 1,800.00), so every fleet trigger must be a
                # stop-loss trigger.
                if int(tg[0]['topics'][1], 16) != KIND['stop-loss']:
                    errs.append('trigger kind')
                w = words(tg[0]['data'])
                if len(w) >= 2 and w[1] != int(row['eventOriginTx'], 16):
                    errs.append('trigger originTxHash')
        errs += check_execution(receipt(BASE, row['callbackTx']), row['callback'].lower(), row['callbackBlock'], row['usdcSold'])
        if row['callbackBlock'] - row['eventOriginBlock'] != row['deltaBlocksFromEvent']:
            errs.append('delta mismatch')
        rnk_errs = check_rnk_callback(row['reactiveBlock'], row['reactiveTx'], row['guardian'], row['callback'])
        errs += rnk_errs
        if not rnk_errs:
            rnk_ok += 1
        recs = get_callbacks(row['reactiveTx'])
        cbrec_rows += 1
        if recs is None:
            errs.append('getCallbacks query failed')
        elif recs:
            cbrec_found += 1
            if not any(r[1] == row['guardian'].lower() and r[3] == BASE_CHAIN_ID
                       and r[4] == int(row['callbackTx'], 16) and r[5] == b'' for r in recs):
                errs.append('getCallbacks record mismatch')
        if errs:
            bad.append((f"fleet-{row['position']}", errs))
        else:
            fleet_usdc += row['usdcSold']
            fleet_weth += row['wethSold']
            t0, t1 = block_ts(row['eventOriginBlock']), block_ts(row['callbackBlock'])
            if t0 is not None and t1 is not None:
                elapsed_fleet.append(t1 - t0)
    n_loops = len(pack['loops'])
    n_fleet = len(pack['fleet'])
    print(f"loops verified: {n_loops - len([b for b in bad if isinstance(b[0], int)])}/{n_loops}")
    print(f"fleet positions verified: {n_fleet - len([b for b in bad if isinstance(b[0], str)])}/{n_fleet}")
    print(f"loop totals, summed from the pack values validated above: {total_weth:.0f} WETH sold, {total_usdc:,.2f} USDC")
    print(f"fleet totals, summed from the pack values validated above: {fleet_weth:.0f} WETH sold, {fleet_usdc:,.2f} USDC")
    print(f"combined: {total_weth + fleet_weth:.0f} WETH sold, {total_usdc + fleet_usdc:,.2f} USDC")
    print(f"recorded callback requests confirmed row by row in Reactive block records (rnk_getCallBackLogs): {rnk_ok}/{n_loops + n_fleet}")
    print(f"getCallbacks records found: {cbrec_found}/{cbrec_rows} reactive transactions "
          f"(empty means Lasna retained no record; delivery is proven by the destination receipts above)")
    if elapsed_loops:
        med_b = statistics.median(r['latencyBlocks'] for r in pack['loops'])
        print(f"median latency (loops): {med_b:g} Base blocks; median elapsed from block timestamps: "
              f"{statistics.median(elapsed_loops):g} s (min {min(elapsed_loops)} s, max {max(elapsed_loops)} s, n={len(elapsed_loops)})")
    if elapsed_fleet:
        print(f"median elapsed from block timestamps (fleet): {statistics.median(elapsed_fleet):g} s (n={len(elapsed_fleet)})")
    if bad:
        print('FAILURES:', bad)
        sys.exit(1)
    print('PACK VERIFIED: every row matches its chain receipts.')

if __name__ == '__main__':
    main()
