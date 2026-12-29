"""Read the central directory and one verified template from the official Godot 4.8 .tpz."""
import os,struct,subprocess,sys,zlib,hashlib
from pathlib import Path
# Output/cache is strictly private build data. Do not fetch anything during gameplay.
if len(sys.argv)!=2:raise SystemExit('usage: python get_linux_template.py /absolute/build-cache')
cache=Path(sys.argv[1]).resolve();cache.mkdir(parents=True,exist_ok=True);os.chdir(cache)
base='https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz'
TOTAL=1351038273
def request(a,b,name):
 url=base+"?glazier_range="+str(a)+"_"+str(b)
 result=subprocess.run(['curl','-fsSL','--max-time','120','-H',f'Range: bytes={a}-{b}','-o',name,'-w','%{http_code}',url],capture_output=True,check=True)
 if Path(name).stat().st_size!=b-a+1 or result.stdout!=b'206':raise ValueError((result.stdout,Path(name).stat().st_size,b-a+1))
 return Path(name).read_bytes()
t=request(TOTAL-131072,TOTAL-1,'tail')
pos=t.rfind(b'PK\x05\x06')
assert pos>=0
sig,_,_,_,n,sz,offset,comment=struct.unpack_from('<4s4H2IH',t,pos)
b=t[offset-(TOTAL-len(t)):offset-(TOTAL-len(t))+sz] if offset>=TOTAL-len(t) else request(offset,offset+sz-1,'index')
i=0
for _ in range(n):
 h=struct.unpack_from('<4s6H3I5H2I',b,i);assert h[0]==b'PK\x01\x02'
 fn=b[i+46:i+46+h[10]].decode()
 if 'linux' in fn and 'x86_64' in fn:print(fn,h[7:10],h[-1],flush=True)
 if fn.endswith('/linux_release.x86_64'):entry=h
 i+=46+h[10]+h[11]+h[12]
h=entry
off=h[-1];lead=request(off,off+159,'header')
lh=struct.unpack_from('<4s5H3I2H',lead)
body_start=off+30+lh[9]+lh[10]
c=request(body_start,body_start+h[8]-1,'compressed')
d=zlib.decompress(c,-15) if h[4]==8 else c
assert len(d)==h[9] and (zlib.crc32(d)&0xffffffff)==h[7] and d[:4]==b'\x7fELF'
if hashlib.sha256(d).hexdigest()!='b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535':raise SystemExit('Unexpected Godot template SHA256')
out=Path('linux_release.x86_64');out.write_bytes(d);out.chmod(0o755)
print('extracted',len(d),'sha256',hashlib.sha256(d).hexdigest())
