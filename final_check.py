p = 'C:\\Users\\nanah\\Documents\\FreeSurvivor\\docs\\CHARACTER_CHAR01.md'
s = open(p, encoding='utf-8').read()
bad_tokens = ['잠깐', '마무리하겠습니다', '초안', '이어서', '실제 파일 내용', '수정하겠습니다', '섞였습니다', '제대로']
found = []
for t in bad_tokens:
    if t in s:
        found.append(t)
print('bad tokens found:', found)
print('len:', len(s))
print('line count:', len(s.split('\n')))
for i, line in enumerate(s.split('\n'), 1):
    if 'combat_style' in line:
        print('COMBAT LINE', i, ':', line)
