#!/usr/bin/env python3
"""Independent receipt audit for Reflex loops (mirrors the 2026-11-16 QA method).
Usage: audit_v2.py <fromN> <toN> [evidencePath]
Strengthened 2026-12-02: asserts the selected batch is complete for the
requested range, and that the callback Executed event kind (indexed topic)
matches each record's kindCode. Original preserved as
audit-original-2026-12-02.py in this folder.
audit_v2, 2026-12-03: adds a batch integrity assertion — after the batch
count check, the selected loop numbers must be exactly the expected set
for the range (unique and continuous), otherwise the audit refuses to run
with a BATCH INTEGRITY failure. The original audit.py and its 2026-12-02
run record are unchanged; this file is an addition, not a replacement."""
import json, sys, time
import requests

BASE = 'https://sepolia.base.org'
LASNA = 'https://lasna-rpc.rnk.dev/'
PAIR = '0x1bC9aB7D74f12897A44717B9497478e2b01CE2D6'.lower()
GUARD = '0x057A04Ad09c9A1fD83088F9863E81b181f8a4D9A'.lower()
CB = '0x7858F9f40dBdB2Edfd32c781a98c69294cd009d0'.lower()
SYNC = '0x1c411e9a96e071241c2f21f7726b17ae89e3cab4c78be50e062b03a9fffbbad1'
TRIG = '0xe591eec20cfbb8fce2d26b7f7fd4673cc915a4bdbf07bf043fa67ebbe5c224f9'
EXEC = '0xd85b04e957801b15659f520e902c6ca58689fded0098fcea0a864cf29dec361d'

S = requests.Session()
def rpc(url, method, params):
    for attempt in range(4):
        try:
            r = S.post(url, json={'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': params}, timeout=30)
            d = r.json()
            if 'result' in d: return d['result']
        except Exception:
            pass
        time.sleep(1.5 * (attempt + 1))
    return None

def receipt(url, tx):
    return rpc(url, 'eth_getTransactionReceipt', [tx])

def words(data):
    return [int(data[i:i+64], 16) for i in range(2, len(data), 64)]

def main():
    lo, hi = int(sys.argv[1]), int(sys.argv[2])
    path = sys.argv[3] if len(sys.argv) > 3 else 'evidence.json'
    ev = json.load(open(path))
    loops = [l for l in ev['loops'] if lo <= l['n'] <= hi]
    total = len(ev['loops'])
    expected = max(0, min(hi, total) - lo + 1)
    if len(loops) != expected:
        print(f"AUDIT {lo}-{hi}: BATCH INCOMPLETE: selected {len(loops)} records, expected {expected} (requested {hi - lo + 1}, evidence total {total}); refusing to audit a short slice")
        sys.exit(2)
    selected = sorted(l['n'] for l in loops)
    expected_set = list(range(lo, min(hi, total) + 1))
    if selected != expected_set:
        print(f"AUDIT {lo}-{hi}: BATCH INTEGRITY FAILURE: selected loop numbers {selected} are not the unique continuous set {expected_set} expected for this range; refusing to audit")
        sys.exit(2)
    bad = []
    for l in loops:
        errs = []
        ro = receipt(BASE, l['originTx'])
        if not ro or int(ro['status'], 16) != 1: errs.append('origin status')
        elif int(ro['blockNumber'], 16) != l['originBlock']: errs.append('origin block')
        elif not any(g['address'].lower() == PAIR and g['topics'][0] == SYNC for g in ro['logs']): errs.append('no Sync')
        rr = receipt(LASNA, l['reactiveTx'])
        if not rr or int(rr['status'], 16) != 1: errs.append('reactive status')
        elif int(rr['blockNumber'], 16) != l['reactiveBlock']: errs.append('reactive block')
        else:
            tg = [g for g in rr['logs'] if g['address'].lower() == GUARD and g['topics'][0] == TRIG]
            if not tg: errs.append('no Triggered')
            else:
                g = tg[0]
                if int(g['topics'][1], 16) != l['kindCode']: errs.append('trigger kind')
                w = words(g['data'])
                if len(w) >= 2 and w[1] != int(l['originTx'], 16): errs.append('trigger originTxHash')
        rc = receipt(BASE, l['callbackTx'])
        if not rc or int(rc['status'], 16) != 1: errs.append('callback status')
        elif int(rc['blockNumber'], 16) != l['callbackBlock']: errs.append('callback block')
        else:
            ex = [g for g in rc['logs'] if g['address'].lower() == CB and g['topics'][0] == EXEC]
            if not ex: errs.append('no Executed')
            else:
                if len(ex[0]['topics']) < 2 or int(ex[0]['topics'][1], 16) != l['kindCode']: errs.append('executed kind')
                w = words(ex[0]['data'])
                if w[2] != 10 * 10**18: errs.append(f'amountIn {w[2]}')
                if abs(w[3] / 1e18 - l['amountOutUSDC']) > 0.01: errs.append(f"amountOut chain {w[3]/1e18} vs record {l['amountOutUSDC']}")
        if l['callbackBlock'] - l['originBlock'] != l['latencyBlocksBase']: errs.append('latency mismatch')
        if errs: bad.append((l['n'], errs))
        print(f"loop {l['n']}: {'OK' if not errs else 'FAIL ' + str(errs)}", flush=True)
    print(f"AUDIT {lo}-{hi}: {len(loops) - len(bad)}/{len(loops)} clean")
    if bad: print('FAILURES:', bad); sys.exit(1)

if __name__ == '__main__':
    main()
