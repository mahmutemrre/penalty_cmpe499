#!/bin/sh
# New Strategy.hs vs the old V4 submission
# 12 jobs x 8 seeds = 96 leagues per candidate, 5 legs each
export PATH=$HOME/.ghcup/bin:$PATH
J=12; S=8; out=results
STRONG_POOL="nash soft_fictitious fictitious freq no_repeat"
STRONG_FIELD="v2 v3 sib_temp008 sib_floor03 sib_smooth03 sib_decay85"
echo "E1 main field, hidden aims";    ./compare.sh "v4 a_only new" "v2" $J $S --legs 5 --hide-aim > $out/e1_main_hidden.txt
echo "E2 main field, revealed aims";  ./compare.sh "v4 new" "v2" $J $S --legs 5 > $out/e2_main_revealed.txt
echo "E3 strong field, hidden aims";  ./compare.sh "v4 new" "$STRONG_FIELD" $J $S --legs 5 --hide-aim --pool "$STRONG_POOL" > $out/e3_strong_hidden.txt
echo "E4 new and v4 together";        ./par.sh $J $S --legs 5 --hide-aim --variants "new v4 v2" --focus new > $out/e4_together_hidden.txt
echo ALL_DONE
