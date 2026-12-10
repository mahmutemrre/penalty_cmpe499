# Converts a "My data" JSON download into the replay text format, one kick per line in time order
# Usage: python3 -I tolines.py ../Real_Necmispor_all_runs_run56.json real_run56.txt [RUN_ID]
# With RUN_ID only that run's kicks are kept (needed for files that hold several runs)
import sys,json
d=json.load(open(sys.argv[1])); K=d['kicks']; me=d['team']
if len(sys.argv)>3: K=[k for k in K if k['run_id']==int(sys.argv[3])]
# Invalid answers (no aim, type or dive, e.g. a timeout) cannot be replayed; they are skipped and counted
bad=[k for k in K if k['aim'] is None or k['shot_type'] is None or k['dive'] is None]
K=[k for k in K if not (k['aim'] is None or k['shot_type'] is None or k['dive'] is None)]
if bad: print('skipped', len(bad), 'invalid kicks', file=sys.stderr)
def order(k):
    pos = 0 if ((k['role']=='shooter') == k['shoot_first']) else 1
    return (k['leg'],k['round'],k['kick'],pos)
K.sort(key=order)
cap=lambda s:s[0].upper()+s[1:]
with open(sys.argv[2],'w') as f:
    for k in K:
        shooter = me if k['role']=='shooter' else k['opponent']
        keeper = k['opponent'] if k['role']=='shooter' else me
        bz = k['ball_zone'] if k['ball_zone'] else '-'
        if k['ball_x'] is None: k['ball_x'] = k['ball_y'] = 0.0
        f.write(' '.join(map(str,[k['leg'],k['round'],k['kick'],'S' if k['role']=='shooter' else 'K',
            shooter,keeper,k['aim'],cap(k['shot_type']),k['dive'],k['on_target'],bz,k['ball_x'],k['ball_y'],
            cap(k['result']),k['shoot_first']]))+'\n')
print(len(K))
