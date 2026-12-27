"""캐릭터마다 따로 짠 동작.

영웅은 moves/<이름>.py 에 rig(s) 와 MOVES 를, 적은 moves/<신화>.py 에 SET = {이름: (rig 또는 None, MOVES)} 를 둔다.
MOVES 의 이름은 게임이 부르는 이름이다 (characters/motion_pick.gd):
  attack 기본 공격, <피해 종류> 그 종류의 공격, <피해 종류>_strong·strong 강한 공격,
  cast 기본 시전, guard 방어, power 강화·권능, hex 적에게 거는 저주, command 소환·호령,
  buff 강화를 받을 때, debuff 약화를 받을 때
"""
import importlib
import pkgutil
from pathlib import Path

HEROES = ("napoleon", "cleopatra", "yi_sun_sin", "joan_of_arc", "genghis_khan", "musashi")
_all = {}


def find(name):
    """(rig, MOVES) 또는 None"""
    if not _all:
        for m in pkgutil.iter_modules([str(Path(__file__).parent)]):
            mod = importlib.import_module("moves." + m.name)
            _all.update(getattr(mod, "SET", {}))
            if m.name in HEROES:
                _all[m.name] = (getattr(mod, "rig", None), mod.MOVES)
    return _all.get(name)
