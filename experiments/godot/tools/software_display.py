#!/usr/bin/env python3
"""Debian 13 headless fallback. Unique paired Weston client, no server listener or system changes.
Usage: python tools/software_display.py godot --display-driver wayland --audio-driver Dummy ...
If no packaged Weston or Vulkan ICD exists, fetch and unpack verified Debian distribution artifacts locally.
"""
import hashlib,json,lzma,os,pathlib,re,socket,subprocess,sys
D=pathlib.Path(__file__).resolve().parents[1]/'.local-tools'
D.mkdir(exist_ok=True)
root=D/'root';lib=root/'usr/lib/x86_64-linux-gnu'
packages={'weston':'14.0.2-1','libweston-14-0':'14.0.2-1','mesa-vulkan-drivers':'25.0.7-2+deb13u1'}
if not (D/'verified').exists():
    index=D/'Packages.xz'
    base='https://deb.debian.org/debian/'
    if not index.exists():subprocess.run(['curl','-fsSL',base+'dists/trixie/main/binary-amd64/Packages.xz','-o',str(index)],check=True)
    found=set()
    for block in lzma.open(index,'rt').read().split('\n\n'):
        f=dict(i.split(': ',1) for i in block.splitlines() if ': ' in i and not i.startswith(' '))
        key=f.get('Package')
        if key not in packages: continue
        if packages[key]!=f['Version']: raise SystemExit('Debian index changed: review and update pinned '+key)
        deb=D/(key+'.deb');subprocess.run(['curl','-fsSL',base+f['Filename'],'-o',str(deb)],check=True)
        if hashlib.sha256(deb.read_bytes()).hexdigest()!=f['SHA256']:raise SystemExit('Debian package checksum differs: '+key)
        subprocess.run(['dpkg-deb','-x',str(deb),str(root)],check=True)
        found.add(key)
    if found!=packages.keys():raise SystemExit('missing Debian package')
    (D/'verified').touch()
xdg=D/'xdg';xdg.mkdir(exist_ok=True,mode=0o700)
profile=os.environ.get('GLAZIER_CAPTURE_PROFILE','')
if profile and not re.fullmatch('[a-z0-9_-]+',profile):raise SystemExit('Invalid local capture profile')
user_dir=D/'profiles'/profile if profile else D
a,b=socket.socketpair()
env={**os.environ,"XDG_RUNTIME_DIR":str(xdg),"XDG_CACHE_HOME":str(D/'cache'),"XDG_DATA_HOME":str(user_dir/'data'),"XDG_CONFIG_HOME":str(user_dir/'cfg'),"LD_LIBRARY_PATH":f"{lib}:{lib}/weston","WESTON_MODULE_MAP":';'.join(f'{p.name}={p}' for folder in ('weston','libweston-14') for p in (lib/folder).glob('*.so')),"VK_DRIVER_FILES":str(root/'usr/share/vulkan/icd.d/lvp_icd.json'),"LIBGL_ALWAYS_SOFTWARE":"1","LP_NUM_THREADS":"4","WAYLAND_DISPLAY":"glazier-single"}
compositor=subprocess.Popen([str(root/'usr/bin/weston'),'--backend=headless','--renderer=pixman','--shell=kiosk','--width=1920','--height=1080','--no-config'],env={**env,'WAYLAND_SERVER_SOCKET':str(a.fileno())},pass_fds=(a.fileno(),),stdout=sys.stderr)
a.close()
try:
 process=subprocess.Popen(sys.argv[1:],env={**env,'WAYLAND_SOCKET':str(b.fileno())},pass_fds=(b.fileno(),))
 b.close() # child exclusively owns its inherited endpoint from now on
 _,status,usage=os.wait4(process.pid,0)
 process.returncode=os.waitstatus_to_exitcode(status)
 output=next((x.removeprefix('--out=') for x in sys.argv if x.startswith('--out=')),None)
 if output and pathlib.Path(output).is_dir():
    (pathlib.Path(output)/'process.json').write_text(json.dumps({'peak_rss_kib':usage.ru_maxrss,'user_seconds':usage.ru_utime,'system_seconds':usage.ru_stime,'exit':process.returncode},indent=2))
finally:
 b.close();compositor.terminate()
 try:compositor.wait(timeout=3)
 except subprocess.TimeoutExpired:compositor.kill();compositor.wait()
sys.exit(process.returncode)
