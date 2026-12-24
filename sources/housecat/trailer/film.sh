cd "$(dirname "$0")"; 
home(){ w=$1; shift; for s in $@; do CUBIQ_FRAMES=7 python3 home.py $s $w; done; }
fight(){ w=$1; shift; for s in $@; do CUBIQ_FRAMES=5 CUBIQ_SMOOTH_LIGHT=/tmp/housecat-trailer/fight.wgsl python3 fight.py $s $w; done; }
fight 1 f1 f3 f5 f7 & fight 2 f2 f4 f6 f8 & home 1 h1 h5 h7 h2 & home 2 h3 h4 h6 h8 & wait; echo done
