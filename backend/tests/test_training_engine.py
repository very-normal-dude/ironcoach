import pytest
from app.services.intelligence.training_engine import SessionEvidence, recommend


def run(reps=(10,10,10), **overrides):
    args = dict(history=[SessionEvidence((60,60,60), reps)]*2, weight=60,
                increment=2.5, target_min=6, target_max=10, working_sets=3,
                technique_ok=True, rir_at_least_two=True, pain=False)
    args.update(overrides)
    return recommend(**args)

@pytest.mark.parametrize('kwargs,decision', [({},'increase_weight'), ({'pain':True},'review'),
    ({'technique_ok':False},'review'), ({'history':[]},'insufficient_data'),
    ({'rir_at_least_two':False},'maintain'), ({'increment':5},'maintain'),
    ({'reps':(10,10,9)},'maintain'), ({'reps':(5,5,5)},'review'),
    ({'reps':(10,10)},'insufficient_data'), ({'weight':65},'insufficient_data')])
def test_rules(kwargs,decision):
    assert run(**kwargs)['decision'] == decision

def test_exact_load():
    assert run()['recommended_weight_kg'] == 62.5
