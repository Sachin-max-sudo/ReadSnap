"""Create two independent pronunciation tables. All inputs are public language resources."""
from pathlib import Path
import collections, json,re,sys
import duckdb,cmudict
root=Path(sys.argv[1]); out=Path(sys.argv[2])
hi=collections.defaultdict(collections.Counter)
def add(roman,native,points):
    roman=roman.lower().strip()
    if re.fullmatch('[a-z]{2,32}',roman) and re.fullmatch('[ऀ-ॣ]+',native.strip()):
        hi[roman][native.strip()]+=points
for lex,align in duckdb.read_parquet(str(root/'*.parquet')).project('lexicon_mapping, token_alignment').fetchall():
    for native,vv in json.loads(lex).items():
        for word in vv: add(word,native,1)
    for tok in align: add(tok['romanized_token'],tok['native_token'],4)
with open(out/'Dakshina.tsv','w') as f:
    for k in sorted(hi):
        v,n=hi[k].most_common(1)[0]
        if len(k)>2 or n>=10:print(k,v,sep='\t',file=f)
con=dict(B='ब',CH='च',D='ड',DH='द',F='फ़',G='ग',HH='ह',JH='ज',K='क',L='ल',M='म',N='न',NG='ङ',P='प',R='र',S='स',SH='श',T='ट',TH='थ',V='व',W='व',Y='य',Z='ज़',ZH='ज़')
vow=dict(AA='आा',AE='ऐै',AH='अ',AO='ऑॉ',AW='आउ',AY='आइ',EH='एे',ER='अर',EY='एे',IH='इि',IY='ईी',OW='ओो',OY='ऑय',UH='उु',UW='ऊू')
def pron(phones):
    output='';was=False
    for f in phones:
        raw=f.rstrip('012')
        if raw in con:
            if was:output+='्'
            output+=con[raw]
            was=True
        elif raw in vow:
            first=vow[raw][0]
            matra=vow[raw][1:]
            if raw in ('AW','AY','ER','OY'):
                matra,first={'AW':('ाउ','आउ'),'AY':('ाइ','आइ'),'ER':('र','अर'),'OY':('ॉय','ऑय')}[raw]
            if f=='AA0':matra,first='','अ'
            if f=='IH0':matra,first='ि','इ'
            output+=matra if was else first
            was=False
    return output.replace('ङ्','ं').replace('ङ','ंग')
en=cmudict.dict()
with open(out/'English.tsv','w') as f:
    for k in sorted(en):
        if re.fullmatch("[a-z]{2,32}",k):print(k,pron(en[k][0]),sep='\t',file=f)
