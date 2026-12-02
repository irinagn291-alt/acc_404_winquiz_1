from pathlib import Path
import json
import re
import sys
import unicodedata
import os

import ctranslate2
import sentencepiece as spm
from babel import Locale
from templates import cup_question, world_question, award_prompt

target = Path(sys.argv[1])
temp = Path('/private/tmp/wq-mt')
srcdir = target / 'Resources'
word_table = json.loads((srcdir/'Palavras.json').read_text())
bank = json.loads((srcdir/'Perguntas.json').read_text())
packs = json.loads((srcdir/'Pacotes.json').read_text())
base = 'en-US'
interface_extra = json.loads((temp/'extra.json').read_text()) if (temp/'extra.json').exists() else {}
langs = {'ja-JP':'ja', 'de-DE':'de', 'fr-FR':'fr', 'ko-KR':'ko', 'nl-NL':'nl',
         'sv-SE':'sv', 'da-DK':'da', 'nb-NO':'no', 'fi-FI':'fi', 'it-IT':'it', 'es':'es'}
alias = {'de-DE':'de','fr-FR':'fr','it-IT':'it','es':'es'}
countries = dict(zip(
 'Brazil Germany Italy France Spain Sweden England Austria Wales Scotland Romania Belgium Netherlands Mexico Bolivia Uruguay Paraguay Peru Venezuela Chile Argentina Ecuador Colombia Poland Japan China Croatia Australia Nigeria Denmark Morocco Russia Jamaica Portugal Hungary Norway Turkey'.split(),
 'BR DE IT FR ES SE GB-ENG AT GB-WLS GB-SCT RO BE NL MX BO UY PY PE VE CL AR EC CO PL JP CN HR AU NG DK MA RU JM PT HU NO TR'.split()
))
countries.update({'United States':'US','South Korea':'KR','Costa Rica':'CR'})
review_languages=['de-DE','fr-FR','it-IT','nl-NL','ja-JP','ko-KR','sv-SE','da-DK','nb-NO','fi-FI']
review={}
for table,languages in [('ui-review.txt', review_languages),
                        ('ui-extra-review.txt', review_languages[3:])]:
    for row in (temp/table).read_text().splitlines():
        key,*values=row.split('|')
        for locale,text in zip(languages,values):
            review.setdefault(locale,{})['w:'+key]=text
fact_tables={}
for row in (temp/'facts-reviewed.txt').read_text().splitlines():
    locale, identifier, prompt, explanation=row.split('|')
    fact_tables.setdefault(locale,{})[identifier]=(prompt, explanation)

option_literals = {
 'Soviet Union','Yugoslavia','Czechoslovakia','West Germany',
 'Penalty shoot-out','Extra-time goal','Goal in regulation','Coin toss','Quarter-finals','Semi-finals','Round of 16',
 'Group stage','Right-back','Left-back','Goalkeeper','Centre-back','Striker','Midfielder',
 'Second','First','Third','Fourth','Silver Ball','Golden Ball','Bronze Ball','Fair Play Award',
 'Hongkou Stadium','Tianjin Olympic Center','Wuhan Sports Center','Dragon Stadium',
}
sp = spm.SentencePieceProcessor(model_file=str(temp/'model/sentencepiece.bpe.model'))
mt = ctranslate2.Translator(str(temp/'model'), device=os.environ.get('WQ_MT_DEVICE','cpu'), compute_type='int8',
                            intra_threads=int(os.environ.get('WQ_MT_THREADS','5')))
def norm(s): return unicodedata.normalize('NFC', s).strip()
def infer(texts, code):
    all_tokens = [[f'__en__', *sp.encode(x, out_type=str), '</s>'] for x in texts]
    result = mt.translate_batch(all_tokens, target_prefix=[[f'__{code}__']]*len(texts),
                                beam_size=int(os.environ.get("WQ_MT_BEAM","2")), max_batch_size=64,
                                max_decoding_length=168, repetition_penalty=1.05)
    result = [norm(sp.decode(row.hypotheses[0][1:])) for row in result]
    return result

def original(mapping, lang):
    return mapping.get(lang, mapping.get(base, mapping['en']))

langs = {l:langs[l] for l in ['ja-JP','de-DE','fr-FR','fi-FI','da-DK','nb-NO','it-IT','es','ko-KR','nl-NL','sv-SE']}
for locale, code in langs.items():
    only=os.environ.get('WQ_MT_ONLY')
    if only and locale not in only.split(','): continue
    save=temp/(locale+'.json')
    if save.exists():
        continue
    english = word_table[base]
    inherited=word_table.get(alias.get(locale,locale),{})
    todo=dict()
    keep=dict()
    for k,value in english.items():
        previous=inherited.get(k,'')
        if previous and previous != english[k] and not (k.startswith('tour') and 'Copa do Brasil' in previous):
            keep[k]=previous
        else:
            todo['w:'+k]=value
    for extra_key,value in interface_extra.items():
        todo['w:'+extra_key]=value
    for q in bank:
        for field in ('text','explanation'):
            old=alias.get(locale,locale)
            d=q[field]
            if old not in d or not d[old] or d[old] == original(d,base):
                todo[field+':'+q['id']]=original(d,base)
        for option in original(q['options'],base):
            for part in option.split(' + '):
                if part in option_literals: todo['o:'+part]=part
    for pack in packs:
        if alias.get(locale,locale) not in pack['name']:
            todo['p:'+pack['id']]=original(pack['name'],base)
    for key,value in review.get(locale,{}).items():
        if key in todo:
            todo.pop(key)
        keep[key[2:]]=value
    for q in bank:
        identifier=q['id']
        world_source=world_question(q,locale,{}) 
        structured=fact_tables.get(locale,{}).get(identifier) or cup_question(q,locale) or world_source
        if structured:
            for field,value in zip(('text','explanation'),structured):
                todo.pop(field+':'+identifier,None)
        elif award_prompt(q['text']['en-US'],locale):
            todo.pop('text:'+identifier,None)
    values=list(dict.fromkeys(todo.values()))
    print(locale,'translating',len(values),flush=True)
    progress=temp/(locale+'.progress')
    localized=json.loads(progress.read_text()) if progress.exists() else {}
    remaining=[text for text in values if text not in localized]
    for i in range(0,len(remaining),48):
        batch=remaining[i:i+48]
        localized.update(zip(batch, infer(batch,code)))
        staged=progress.with_suffix('.progress.tmp')
        staged.write_text(json.dumps(localized,ensure_ascii=False))
        staged.replace(progress)
        print(locale,len(set(values)&localized.keys()),'/',len(values),flush=True)
    loc = Locale.parse('nb_NO' if code=='no' else locale.replace('-','_'))
    output={key:localized[value] for key,value in todo.items()}
    for term,iso in countries.items():
        if iso in loc.territories: output['o:'+term]=loc.territories[iso]
        if iso=='GB-ENG': output['o:'+term]={'ja':'イングランド','ko':'잉글랜드','de':'England','fr':'Angleterre','it':'Inghilterra','nl':'Engeland','sv':'England','da':'England','no':'England','fi':'Englanti','es':'Inglaterra'}[code]
        if iso=='GB-WLS': output['o:'+term]={'ja':'ウェールズ','ko':'웨일스','de':'Wales','fr':'pays de Galles','it':'Galles','nl':'Wales','sv':'Wales','da':'Wales','no':'Wales','fi':'Wales','es':'Gales'}[code]
        if iso=='GB-SCT': output['o:'+term]={'ja':'スコットランド','ko':'스코틀랜드','de':'Schottland','fr':'Écosse','it':'Scozia','nl':'Schotland','sv':'Skottland','da':'Skotland','no':'Skottland','fi':'Skotlanti','es':'Escocia'}[code]
    output.update({'w:'+k:v for k,v in keep.items()})
    staged=save.with_suffix('.'+str(os.getpid())+'.tmp')
    staged.write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
    staged.replace(save)
    print(locale,'saved',len(output),flush=True)
