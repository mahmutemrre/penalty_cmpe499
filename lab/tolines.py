# Converts a "My data" JSON download into the replay text format, one kick per line in time order
# Usage: python3 -I tolines.py ../Real_Necmispor_all_runs_run56.json real_run56.txt [RUN_ID]
# With RUN_ID only that run's kicks are kept (needed for files that hold several runs)
import sys,json
d=json.load(open(sys.argv[1])); K=d['kicks']; me=d['team']
if len(sys.argv)>3: K=[k for k in K if k['run_id']==int(sys.argv[3])]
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
        f.write(' '.join(map(str,[k['leg'],k['round'],k['kick'],'S' if k['role']=='shooter' else 'K',
            shooter,keeper,k['aim'],cap(k['shot_type']),k['dive'],k['on_target'],bz,k['ball_x'],k['ball_y'],
            cap(k['result']),k['shoot_first']]))+'\n')
print(len(K))
