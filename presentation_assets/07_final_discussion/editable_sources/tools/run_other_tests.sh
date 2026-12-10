#!/bin/bash
export PATH="/c/Developement/flutter/bin:$PATH"
LOG=/d/Thanawia_app/presentation_assets/07_final_discussion/editable_sources/logs
for d in packages/thanawia_dashboard_kit packages/thanawia_brand apps/center_dashboard apps/teacher_dashboard apps/admin_dashboard; do
  n=$(echo $d | tr '/' '_')
  (cd /d/Thanawia_app/$d && flutter test --no-pub --reporter compact > $LOG/test_$n.log 2>&1; echo "EXIT $?" >> $LOG/test_$n.log)
done
echo ALLDONE > $LOG/other_tests_done.txt
