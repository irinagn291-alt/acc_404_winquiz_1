from collections import Counter
import json
from pathlib import Path
import re
import sys
from templates import cup_question, world_question, award_prompt

stage=Path('/private/tmp/wq-mt')
base=json.loads((Path(sys.argv[1])/'Resources/Perguntas.json').read_text())
rawenglish={f+':'+q['id']:q[f]['en-US'] for q in base for f in ('text','explanation')}
facts={tuple(row.split('|')[:2]) for row in (stage/'facts-reviewed.txt').read_text().splitlines()}
reviewed_fields={tuple(row.split('|')[:2]) for row in (stage/'fact-fields-reviewed.txt').read_text().splitlines()}
for lang in ('de-DE','fr-FR','it-IT','nl-NL','ja-JP','ko-KR','sv-SE','da-DK','nb-NO','fi-FI','es'):
 path=stage/(lang+'.json')
 if not path.exists(): continue
 data=json.loads(path.read_text())
 ignore=set()
 for card in base:
  key=card['id']
  if (lang,key) in facts or cup_question(card,lang) or world_question(card,lang,data):
   ignore.update(('text:'+key,'explanation:'+key))
  elif award_prompt(card['text']['en-US'],lang):
   ignore.add('text:'+key)
 print(lang, 'structured=',len(ignore))
 for key,text in data.items():
  if key not in rawenglish or key in ignore or (lang,key) in reviewed_fields:
   continue
  source=rawenglish[key]
  tokens=re.findall(r'[^\W\d_]+',text.lower())
  grams=Counter(zip(tokens,tokens[1:],tokens[2:]))
  years_a=set(re.findall(r'(?<!\d)\d{4}(?!\d)',source))
  years_b=set(re.findall(r'(?<!\d)\d{4}(?!\d)',text))
  scores_a=set(re.findall(r'(?<!\d)(\d{1,2})\s*[–-]\s*(\d{1,2})(?!\d)',source))
  scores_b=set(re.findall(r'(?<!\d)(\d{1,2})\s*[–-]\s*(\d{1,2})(?!\d)',text.replace('−','–')))
  if (grams and max(grams.values())>=3) or len(text) > len(source)*2.1 or text==source or not years_a<=years_b or not scores_a<=scores_b:
   print(key,source,'||',text)
