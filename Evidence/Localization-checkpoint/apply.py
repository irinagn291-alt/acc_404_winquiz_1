from pathlib import Path
import json
import re
import sys
import unicodedata
import os
from templates import cup_question, world_question, award_prompt

app=Path(sys.argv[1])
res=app/'Resources'
stage=Path('/private/tmp/wq-mt')
reference=stage/'original'
reference.mkdir(exist_ok=True)
for name in ['Palavras.json','Perguntas.json','Pacotes.json']:
    if not (reference/name).exists():
        (reference/name).write_bytes((res/name).read_bytes())
read=lambda name:json.loads((reference/name).read_text())
ui=read('Palavras.json')
bank=read('Perguntas.json')
packs=read('Pacotes.json')
extra=json.loads((stage/'extra.json').read_text())
original_locale_tables={'fr-FR':'fr','de-DE':'de','it-IT':'it','es':'es'}
manual={}
languages=['de-DE','fr-FR','it-IT','nl-NL','ja-JP','ko-KR','sv-SE','da-DK','nb-NO','fi-FI']
for line in (stage/'ui-review.txt').read_text().splitlines():
    key,*values=line.split('|')
    assert len(values)==len(languages),key
    for language,value in zip(languages,values): manual.setdefault(language,{})[key]=value
for line in (stage/'ui-extra-review.txt').read_text().splitlines():
    key,*values=line.split('|')
    extra_review=['nl-NL','ja-JP','ko-KR','sv-SE','da-DK','nb-NO','fi-FI']
    assert len(values)==len(extra_review),key
    for language,value in zip(extra_review,values): manual[language][key]=value
original_names=['pt-BR','ar-SA','zh-Hant','es']
added_existing=[
('systemLanguage','Usar o idioma do aparelho','استخدام لغة الجهاز','使用裝置語言','Usar el idioma del dispositivo'),
('scorecards','Placares','بطاقات النتائج','成績卡','Tarjetas de puntuación'),
('shareScorecard','Compartilhar placar','شارك نتيجتي','分享我的成績卡','Compartir mi tarjeta'),
('pasteScorecard','Cole um placar','ألصق بطاقة نتائج','貼上成績卡','Pega una tarjeta'),
('addScorecard','Adicionar placar','أضف بطاقة','新增成績卡','Añadir tarjeta'),
('you','Você','أنت','你','Tú'),
('invalidScorecard','Placar inválido','بطاقة غير صالحة','成績卡無效','Tarjeta no válida'),
('earlierScorecards','Placares anteriores · sem verificação','بطاقات سابقة · غير متحقّق منها','先前的成績卡 · 未驗證','Tarjetas anteriores · sin verificar'),
('scorecardHow','Jogue uma rodada de dez perguntas para compartilhar as respostas.','أكمل جولة من عشرة أسئلة لمشاركة الإجابات.','完成一輪十題即可分享答案。','Juega una ronda de diez preguntas para compartir tus respuestas.'),
('scorecardVerified','Pontuação recalculada com dez respostas.','حُسبت النتيجة من عشر إجابات.','已根據十道題的作答重新計分。','Puntuación recalculada a partir de diez respuestas.'),
('challengeCode','Código do duelo','رمز التحدي','挑戰代碼','Código de duelo'),
('playChallenge','Jogar este duelo','العب هذا التحدي','開始這項挑戰','Jugar este duelo'),
('shareChallenge','Compartilhar duelo','شارك التحدي','分享挑戰','Compartir duelo')]
for key,*values in added_existing:
    for l,v in zip(original_names,values): manual.setdefault(l,{})[key]=v
full_languages=languages+['es']
missing=[l for l in full_languages if not (stage/(l+'.json')).exists()]
if missing:
    raise SystemExit('Pending localizations: '+', '.join(missing))
translations={l:json.loads((stage/(l+'.json')).read_text()) for l in full_languages}
aliases={'en':'en-US','de':'de-DE','fr':'fr-FR','it':'it-IT'}
english_regions=('en-US','en-GB','en-CA','en-AU')
canonical=ui['en-US']|extra
us_diction={'neighbourhood':'neighborhood','defence':'defense','equaliser':'equalizer',
   'practised':'practiced','levelled':'leveled','travelled':'traveled','towards':'toward',
   'colour':'color','organised':'organized','favourite':'favorite'}
def us(line):
    for uk,american in us_diction.items():
        line=re.sub(r'\b'+uk+r'\b',american,line, flags=re.I)
    return line
canonical={k:us(v) for k,v in canonical.items()}
base_keys=set(canonical)
def clean(s, l):
    s=unicodedata.normalize("NFC",s)
    s=s.replace('\u2028',' ').replace('\u200b','')
    if l in ('ja-JP','ko-KR'):
        s=re.sub(r'(?<=\d)\s+(?=[–-]\s*\d)','',s)
    return ' '.join(s.split())
for l in english_regions:
    source=ui.get(l,ui['en-GB'])
    ui[l]=(canonical.copy() if l=='en-US' else {k:source.get(k,canonical[k]) for k in canonical})
for l in full_languages:
    t=translations[l]
    ui[l]={k:clean(t['w:'+k],l) for k in canonical}
    ui[l].update(manual.get(l,{}))
for l in ('ar-SA','pt-BR','zh-Hant'):
    ui[l].update(manual[l])
ui['fr-CA']=ui['fr-FR'].copy()
for legacy,l in aliases.items():
    old=ui.get(legacy,{})
    ui[legacy]=ui[l].copy()
    # Keep translations for legacy language keys while preserving the same visible catalog.
    assert old.keys() <= base_keys
for l,words in ui.items():
    assert set(words)==base_keys,(l,base_keys-set(words))
    assert all(v for v in words.values()),l
facts={(loc,id): (prompt,explanation) for loc,id,prompt,explanation in (row.split('|') for row in (stage/'facts-reviewed.txt').read_text().splitlines())}
fact_fields={(loc, key): text for loc,key,text in (row.split('|') for row in (stage/'fact-fields-reviewed.txt').read_text().splitlines())}
for q in bank:
    for field in ('text','explanation','options'):
        content=q[field]
        if field=='options':
            for en in english_regions:
                content[en]=content.get(en,content.get('en-GB',content['en-US']))[:]
        else:
            content['en-US']=us(content['en-US'])
            for en in english_regions[1:]:
                content.setdefault(en,content['en-GB'])
    for l in full_languages:
        t=translations[l]
        structured=facts.get((l,q['id'])) or cup_question(q,l) or world_question(q,l,t)
        prompt=award_prompt(q['text']['en-US'], l)
        for field in ('text','explanation'):
            old=original_locale_tables.get(l,l)
            existing=q[field].get(old)
            generated=structured[0 if field=='text' else 1] if structured else (prompt if field=='text' else None)
            field_key=field+':'+q['id']
            s=fact_fields.get((l,field_key)) or generated or t.get(field_key,existing)
            assert s,(l,q['id'],field)
            s=clean(s,l)
            if field=='text' and q[field]['en-US'].rstrip().endswith('?') and not s.rstrip().endswith(('?','？')):
                s=s.rstrip('.。')+('？' if l=='ja-JP' else '?')
            q[field][l]=s
        old=original_locale_tables.get(l,l)
        options=q['options'].get(old)
        if not options:
            separator='＋' if l=='ja-JP' else ' + '
            options=[separator.join(t.get('o:'+part,part) for part in word.split(' + '))
                     for word in q['options']['en-US']]
        q['options'][l]=options
        assert len(set(q['options'][l]))==4,(q['id'],l,q['options'][l])
    for field in ('text','options','explanation'):
        q[field]['fr-CA']=q[field]['fr-FR']
        for old,l in aliases.items(): q[field][old]=q[field][l]
for pack in packs:
    for l in english_regions:
        pack['name'].setdefault(l,pack['name']['en-US'])
    for l in full_languages:
        old=original_locale_tables.get(l,l)
        pack['name'][l]=translations[l].get('p:'+pack['id'],pack['name'].get(old, ''))
        assert pack['name'][l],(pack['id'],l)
    pack['name']['fr-CA']=pack['name']['fr-FR']
    for old,l in aliases.items(): pack['name'][old]=pack['name'][l]
for name,value in [('Palavras.json',ui),('Perguntas.json',bank),('Pacotes.json',packs)]:
    path=res/name
    temporary=path.with_suffix('.tmp')
    temporary.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')
    temporary.replace(path)
print(len(ui),'resource locale keys,',len(bank),'question IDs,',len(packs),'event packs')
