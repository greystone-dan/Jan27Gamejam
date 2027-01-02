# The robot without armour or gun: a plain left arm with a three-fingered hand, half closed round a cable.
#   python3 hand.py skeleton.glb out.glb     (run beside tools/robot/make.py)
import sys,runpy,math,kit,panels
from kit import *
o=kit._add
def add(me,mat,*a,**k):
    if mat in ('bone','ochre','panel','panel3','slot') or kit._part.startswith('Armor'): return
    return o(me,mat,*a,**k)
kit._add=add
for n in ('ink','hatch','dots','eye','panel'): setattr(panels,n,lambda *a,**k:None)
import body
from body import *
def forearm():
    b=P('ForearmL')
    with into('ForearmL'):
        with limb(b,P('Muzzle0'),(0,1,.3)):
            cyl((-.032,0,0),(.032,0,0),.030,'dark',22); [pad((s*.030,0,0),(s,0,0),.026,.010,'steel',18) for s in(-1,1)]
            loft([(-.026,.030,.030,2.6),(.03,.036,.040,3),(.09,.038,.044,3.2),(.14,.030,.032,2.6)],'dark',26,3,.004)
            loft([(.14,.024,.022,2.4),(.27,.019,.018,2.2),(.345,.026,.024,2.4)],'steel',22,3,.003)
            for s in(-1,1):
                cyl((s*.040,-.004,.075),(s*.034,-.004,.235),.0105,'dark',14); cyl((s*.034,-.004,.235),(s*.030,-.002,.345),.006,'chrome',10)
                ball((s*.030,-.002,.345),.010,'steel',12,6)
            hose([(0,.036,.06),(0,.052,.14),(0,.044,.25),(0,.026,.35)],.0075); hose([(.014,-.034,.07),(.018,-.044,.16),(.014,-.034,.27),(.008,-.024,.35)],.006)
            lathe((0,0,.335),Z,[(0,0),(.030,0),(.034,.006),(.034,.022),(.029,.028),(0,.028)],'steel',24)
            ball((0,0,.375),.024,'chrome',20,10)
            loft([(.385,.034,.020,3.4),(.400,.046,.026,3.6),(.440,.048,.026,3.6),(.452,.042,.020,3.2)],'dark',26,3,.004)
            # fingers over the top, thumb from below, leaving room for the cable along X at z .50
            c=.505
            for x in(-.034,0,.034):
                Q=[(x,.022,.440),(x,.050,.462),(x,.058,.500),(x,.046,.536),(x,.016,.553)]
                for i in range(4):
                    a,d=V(Q[i]),V(Q[i+1]); cyl(a,d,.0105-.0012*i,'steel' if i%2 else 'dark',12); ball(d,.0118-.0012*i,'chrome' if i<3 else 'rubber',12,6)
            Q=[(0,-.020,.440),(0,-.050,.468),(0,-.056,.505),(0,-.038,.540)]
            for i in range(3):
                a,d=V(Q[i]),V(Q[i+1]); cyl(a,d,.0135-.001*i,'steel' if i%2 else 'dark',12); ball(d,.0145-.001*i,'chrome' if i<2 else 'rubber',12,6)
body.gun0=forearm; body.gun1=lambda:None; body.guard=lambda:None
sys.argv=['make.py','--game']+[]if 0 else ['make.py']+sys.argv[1:]; runpy.run_path('make.py',run_name='__main__')
