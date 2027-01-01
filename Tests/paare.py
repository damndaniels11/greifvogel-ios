# Prueft, dass jede Ecken- und Bildpunktfunktion, die Swift zusammen benutzt, dieselbe Zwischenstruktur hat
import re,sys,glob
b=sys.argv[1];m=open(b+'/Sources/App/Programme.metal').read()
V=dict((n,t) for t,n in re.findall(r'vertex\s+(\w+)\s+(\w+)\s*\(',m));F={}
for n,rest in re.findall(r'fragment\s+\w+\s+(\w+)\s*\((.*?)\)\s*\{',m,re.S): q=re.search(r'(\w+)\s+\w+\s*\[\[stage_in\]\]',rest);F[n]=q.group(1) if q else None
S=''.join(open(f).read() for f in glob.glob(b+'/Sources/App/*.swift'));P=set(re.findall(r'"(vs_\w+)",\s*"(fs_\w+)"',S));P|={(a,c) for a,c,_ in re.findall(r'blatt \? "(vs_\w+)" : "vs_\w+", blatt \? "(fs_\w+)" : "(fs_\w+)"',S)};P|={(a,c) for a,_,c in re.findall(r'blatt \? "vs_\w+" : "(vs_\w+)", blatt \? "(fs_\w+)" : "(fs_\w+)"',S)};P|={(a,c) for a,c in re.findall(r'"(vs_\w+)", blatt \? "(fs_\w+)" : ""',S)}
n=0
for v,f in sorted(P):
    ok=V.get(v)==F.get(f) or F.get(f) is None;n+=not ok;print('ok ' if ok else 'FALSCH',v,V.get(v),f,F.get(f))
fehlt=[x for x in set(re.findall(r'"((?:vs|fs)_\w+)"',S)) if x not in V and x not in F];print('fehlt',fehlt);sys.exit(1 if n or fehlt else 0)
