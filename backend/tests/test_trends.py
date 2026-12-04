from datetime import date,timedelta
import pytest
from app.services.intelligence.trends import LoggedSet,LoggedSession,assess

TODAY=date(2026,12,1)
def session(i,reps,rir=2,kind='working',pain=False):
    return LoggedSession(TODAY-timedelta(days=i*7),tuple(LoggedSet(60,reps,rir,kind,True,pain) for _ in range(3)))
def run(history):
    return assess(history,today=TODAY,weight=60,increment=2.5,target_min=6,target_max=10,working_sets=3)
@pytest.mark.parametrize('history,rule',[
    ([session(0,10),session(1,10)],'DOUBLE_PROGRESSION'),
    ([session(i,8) for i in range(4)],'POSSIBLE_PLATEAU'),
    ([session(0,7),session(1,8),session(2,9)],'DECLINING_PERFORMANCE'),
    ([session(0,10,None),session(1,10)],'RECORDED_EVIDENCE_REQUIRED'),
    ([session(0,10,pain=True),session(1,10)],'PAIN_REPORTED'),
    ([session(0,10), session(1,10), session(2,10,pain=True)],'PAIN_REPORTED'),
    ([session(0,10), session(1,10), session(7,10,pain=True)],'DOUBLE_PROGRESSION'),
    ([session(7,10),session(8,10)],'RECORDED_EVIDENCE_REQUIRED'),
    ([session(0,10),session(0,10)],'RECORDED_EVIDENCE_REQUIRED'),
    ([session(0,10,0),session(1,10)],'PROGRESSION_NOT_CONFIRMED'),
])
def test_trend_rules(history,rule):
    assert run(history)['triggered_rules']==[rule]
def test_warmup_filtered():
    a=session(0,10); b=session(1,10)
    a=LoggedSession(a.day,a.sets+(LoggedSet(20,5,None,'warmup',None,None),))
    assert run([a,b])['recommended_weight_kg']==62.5
