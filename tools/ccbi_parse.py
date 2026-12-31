import struct,json,glob,os,sys
class P:
    def __init__(s,b): s.b=b;s.i=0;s.bit=0
    def byte(s): v=s.b[s.i]; s.i+=1; return v
    def gb(s):
        v=(s.b[s.i]>>s.bit)&1; s.bit+=1
        if s.bit>=8: s.bit=0; s.i+=1
        return v
    def int(s,signed=False):
        n=0
        while not s.gb(): n+=1
        c=0
        for a in range(n-1,-1,-1):
            if s.gb(): c|=1<<a
        c|=1<<n
        r=(c//2 if c%2 else -(c//2)) if signed else c-1
        if s.bit: s.bit=0; s.i+=1
        return r
    def flt(s):
        t=s.byte()
        if t==0: return 0.0
        if t==1: return 1.0
        if t==2: return -1.0
        if t==3: return 0.5
        if t==4: return float(s.int(True))
        v=struct.unpack('<f',s.b[s.i:s.i+4])[0]; s.i+=4; return round(v,4)
    def cs(s): return s.st[s.int()]
    def boo(s): return s.byte()!=0
    def parse(s):
        assert s.b[:4]==b'ibcc',s.b[:4]; s.i=4
        s.ver=s.int(); s.js=s.boo() if s.ver>=3 else False
        s.st=[]
        for _ in range(s.int()):
            n=s.b[s.i]<<8|s.b[s.i+1]; s.i+=2; s.st.append(s.b[s.i:s.i+n].decode('utf-8','replace')); s.i+=n
        seqs=[]
        for _ in range(s.int()):
            q=dict(dur=s.flt(),name=s.cs(),id=s.int(),chain=s.int(True))
            n=s.int(); q['cb']=[[s.flt(),s.cs(),s.int()] for _ in range(n)]
            n=s.int(); q['snd']=[[s.flt(),s.cs(),s.flt(),s.flt(),s.flt()] for _ in range(n)]
            seqs.append(q)
        auto=s.int(True)
        return dict(version=s.ver,jsControlled=s.js,seqs=seqs,auto=auto,root=s.node())
    def kf(s,t):
        o={'t':s.flt()}; e=s.int(); o['e']=e
        if 2<=e<=7: o['o']=s.flt()
        if t==9: o['v']=s.boo()
        elif t==12: o['v']=s.byte()
        elif t==13: o['v']=[s.byte(),s.byte(),s.byte()]
        elif t==5: o['v']=s.flt()
        elif t in(0,4,26): o['v']=[s.flt(),s.flt()]
        elif t==10: o['v']=[s.cs(),s.cs()]
        else: raise Exception('kf type %d'%t)
        return o
    def val(s,t):
        if t==0: return [s.flt(),s.flt(),s.int()]
        if t==1: return [s.flt(),s.flt(),s.int()]
        if t in(2,3): return [s.flt(),s.flt()]
        if t==26: return [s.flt(),s.int()]
        if t==4: return [s.flt(),s.flt(),s.int()]
        if t==5: return s.flt()
        if t==6: return s.int(True)
        if t==7: return s.flt()
        if t==8: return [s.flt(),s.flt()]
        if t==9: return s.boo()
        if t==10: return [s.cs(),s.cs()]
        if t==11: return s.cs()
        if t==12: return s.byte()
        if t==13: return [s.byte(),s.byte(),s.byte()]
        if t==14: return [s.flt() for _ in range(8)]
        if t==15: return [s.boo(),s.boo()]
        if t==16: return [s.int(),s.int()]
        if t==20: return s.int(True)
        if t in(17,18,19): return s.cs()
        if t==21: return [s.cs(),s.int()]
        if t==22: return [s.flt(),s.int()]
        if t==23: return s.cs()
        if t==24: return s.cs()
        if t==25: return [s.cs(),s.int(),s.int()]
        raise Exception('prop type %d'%t)
    def node(s):
        o={'cls':s.cs()}; o['js']=s.cs() if s.js else ''
        o['var']=''; mt=s.int()
        if mt: o['var']=s.cs()
        an={}
        for _ in range(s.int()):
            sid=s.int(); d={}
            for _ in range(s.int()):
                nm=s.cs(); t=s.int(); d[nm]={'t':t,'k':[s.kf(t) for _ in range(s.int())]}
            an[str(sid)]=d
        if an: o['anim']=an
        r=s.int(); x=s.int(); pr={}
        for _ in range(r+x):
            t=s.int(); nm=s.cs(); s.byte(); pr[nm]={'t':t,'v':s.val(t)}
        o['props']=pr; o['ch']=[s.node() for _ in range(s.int())]
        return o
if __name__=='__main__':
    src=sys.argv[1]; old=sys.argv[2]; bad=0; anim=[]
    for f in sorted(glob.glob(src+'/**/*.ccbi',recursive=True)):
        rel=os.path.relpath(f,src).replace('\\','/')[:-5]
        try: d=P(open(f,'rb').read()).parse()
        except Exception as e: bad+=1; print('FAIL',rel,repr(e)[:90]); continue
        def cnt(n): return (1 if n.get('anim') else 0)+sum(cnt(c) for c in n['ch'])
        k=cnt(d['root'])
        if k: anim.append((rel,k,[(q['name'],q['dur']) for q in d['seqs']],d['auto']))
        if not os.path.exists(f'{old}/{rel}.json'): print('NOT IN GODOT',rel)
    print('fail',bad,'animated',len(anim)); [print(a) for a in anim]
