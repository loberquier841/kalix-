import json, sqlite3, sys

db = sqlite3.connect(':memory:', isolation_level=None)
for line in sys.stdin:
    q = json.loads(line)
    try:
        if q['op'] == 'script':
            db.executescript(q['sql']); out = {}
        elif q['op'] == 'batch':
            db.execute('BEGIN')
            for s, a in q['list']:
                db.execute(s, a)
            db.execute('COMMIT'); out = {}
        else:
            cur = db.execute(q['sql'], q['args'])
            cols = [c[0] for c in cur.description or []]
            out = {'rows': [dict(zip(cols, r)) for r in cur.fetchall()], 'changes': max(cur.rowcount, 0)}
    except Exception as e:
        if db.in_transaction:
            db.execute('ROLLBACK')
        out = {'error': str(e)}
    print(json.dumps(out), flush=True)
