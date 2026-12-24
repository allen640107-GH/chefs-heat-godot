
import json,re
zh=json.load(open('tools/i18n/zh.json'))
en={}
for line in open('tools/i18n/en_ui.txt').read().strip().split('\n'):
    i,v=line.split('|',1)
    en[zh[int(i)]]=v
# 鍋中標題與章節小字、其他組合字串
en.update({'火候大師':'Master of Heat','步驟':'Step','教':'T','戰':'B','限':'A','◆':'◆','繁中':'繁中'})
def lit(x): return '"'+x.replace('"','\\"')+'"'
exact=[]; pats=[]
def unesc(x): return x.replace('\\n','\n')
for k,v in en.items():
    k2=unesc(k); v2=unesc(v)
    if re.search(r'%[ds]',k2):
        rx=''
        for part in re.split(r'(%d|%s|%%)',k2):
            if part=='%d': rx+='(-?[0-9]+)'
            elif part=='%s': rx+='(.*?)'
            elif part=='%%': rx+='%'
            else: rx+=re.sub(r'([\\^$.|?*+()\[\]{}])',r'\\\1',part)
        parts=re.split(r'(%d|%s|%%)',v2)
        out=''; n=0
        for part in parts:
            if part in ('%d','%s'): n+=1; out+='{%d}'%n
            elif part=='%%': out+='%'
            else: out+=part
        pats.append(['^'+rx+'$',out])
    else:
        exact.append([k2,v2])
# 前綴／組合
pats+=[['^・([\\s\\S]*)$','· {1}']]
# 大廚字幕
L=json.load(open('tools/voice_lines.json',encoding='utf-8'))
le=json.load(open('tools/i18n/en_lines.json',encoding='utf-8'))
miss=[]
for key,v in L.items():
    for p in ('toxic','gentle'):
        for i,t in enumerate([v[p]]+v.get(p+'_alts',[])):
            k='%s_%s'%(p,key) + ('_%d'%(i+1) if i else '')
            if k in le: exact.append([t,le[k]])
            else: miss.append(k)
def gs(x): return json.dumps(x,ensure_ascii=False)
src='''extends RefCounted
## 多語系（zh_TW 為原文；en 以原文字串查表，可再加 ja 等語言表）。由 tools/make_i18n.py 產生。

static var lang := "zh"
static var missing := {}
static var _rx: Array = []
static var _cache := {}

const EN := {
'''+''.join('\t%s: %s,\n'%(gs(k),gs(v)) for k,v in dict(exact).items())+'''}

const EN_PATTERNS := [
'''+''.join('\t[%s, %s],\n'%(gs(a),gs(b)) for a,b in pats)+''']

static func t(s: String) -> String:
	if lang == "zh" or s == "":
		return s
	if EN.has(s):
		return EN[s]
	if _cache.has(s):
		return _cache[s]
	if not _has_cjk(s):
		return s
	if _rx.is_empty():
		for p in EN_PATTERNS:
			var r := RegEx.new()
			r.compile(p[0])
			_rx.append([r, p[1]])
	for e in _rx:
		var m: RegExMatch = e[0].search(s)
		if m:
			var out: String = e[1]
			for i in range(1, m.get_group_count() + 1):
				out = out.replace("{%d}" % i, t(m.get_string(i)))
			_cache[s] = out
			return out
	missing[s] = true
	return s

static func _has_cjk(s: String) -> bool:
	for i in range(s.length()):
		var c := s.unicode_at(i)
		if c >= 0x3400 and c <= 0x9FFF:
			return true
	return false
'''
open('scripts/i18n.gd','w',encoding='utf-8').write(src)
print(len(exact),len(pats),'missing lines',len(miss))
open('/tmp/miss.json','w').write(json.dumps(miss))
