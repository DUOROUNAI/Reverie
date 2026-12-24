#!/bin/bash
set -e; cd "$(dirname "$0")/.."
# 重出 README 用的静态图到 docs/screenshots（music.* 是录像，不在这里出）
B=app/Reverie.app/Contents/MacOS/Reverie; O="${1:-docs/screenshots}"
S(){ n=$1; shift; env "$@" REVERIE_SNAPSHOT=$O/$n.png perl -e "alarm shift; exec @ARGV" 60 $B >/dev/null 2>&1 || echo "FAIL $n"; }
W="systemStatus:0,0,5,2;weather:5,0,3,2;resetCountdown:8,0,3,2;focusTimer:11,0,3,2;monthCalendar:14,0,3,2"
for l in en zh; do x=""; [ $l = zh ] && x=.zh
 S quota$x REVERIE_LANG=$l REVERIE_FIXTURE=quota-design REVERIE_THEME=night &
 S cost$x REVERIE_LANG=$l REVERIE_FIXTURE=cost-design REVERIE_THEME=light &
 S grid$x REVERIE_LANG=$l REVERIE_FIXTURE=quota-design REVERIE_THEME=pink REVERIE_SNAPSHOT_SIZE=1280x720 &
 S widgets$x REVERIE_LANG=$l REVERIE_FIXTURE=quota-design REVERIE_THEME=night REVERIE_WIDGETS="$W" &
 S studio$x REVERIE_LANG=$l REVERIE_FIXTURE=settings-studio REVERIE_WELCOME=0 REVERIE_STUDIO_WIDGET=none REVERIE_THEME=night REVERIE_WIDGETS="$W" &
 wait
done
for f in $O/cost.png $O/cost.zh.png $O/widgets.png $O/widgets.zh.png; do sips -Z 2304 $f >/dev/null; done
