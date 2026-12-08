# Recovery for All Meeting Finder loading fix

Goal ID: goal_f9b0d13baff7
Goal slug: recovery-for-all-meeting-finder-loading-fix

## Description
Tapping the Meeting Finder card on the Recovery for All dashboard took up to five seconds with no feedback, then switched screens suddenly. Draft PR #40 makes all four dashboard entry points navigate instantly, removes the dead pre-load and unused initialMeetings parameter, and adds a FootprintTrail loading widget with shoe prints. The PR stays draft until CI is green and Glenn smoke-tests it on his Moto G.
