# pixel_sheets.tres(자동 생성: python3 tools/pixel/build.py --table)의 틀. 표를 스크립트에 두면 시작할 때 0.4초 넘게 걸린다.
# w·h 한 칸 크기, root 발밑 위치, face 얼굴 칸(발밑 기준 [왼쪽, 위, 한 변]), box 대기 동작이 차지하는 칸, holds 프레임마다 머무는 박자 (모두 점
# 단위)
# frames 가 있는 동작은 moves/<이름>.png 에 있다: [시트 x, y, 너비, 높이, 발밑에서 왼쪽, 위]. hits 맞는 순간의 프레임, go 표적에게 달려드는
# 동작에서 프레임마다 나아간 점, hand 프레임마다 투사체가 나가는 손이나 화살촉의 자리(발밑에서 [옆, 위]), tip 몬스터가 내쏘는 자리 하나
extends Resource

@export var sheets: Dictionary
