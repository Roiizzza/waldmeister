"""Erzeugt die Stein-, Holz- und Efeutexturen neu. Aufruf in quelle/: python3 web/texturen.py"""
import numpy as np
from PIL import Image
rs=np.random.RandomState(3);N=512
def noise(fx,fy,o=5,p=.5,seed=0):
    r=np.random.RandomState(seed);out=np.zeros((N,N));a=1;t=0
    for i in range(o):
        gx,gy=fx*2**i,fy*2**i
        g=r.rand(gy,gx);x=np.arange(N)/N*gx;y=np.arange(N)/N*gy
        xi=x.astype(int);yi=y.astype(int);xf=x-xi;yf=y-yi;xf=xf*xf*(3-2*xf);yf=(yf*yf*(3-2*yf))[:,None]
        A=g[yi%gy][:,xi%gx];B=g[yi%gy][:,(xi+1)%gx];C=g[(yi+1)%gy][:,xi%gx];D=g[(yi+1)%gy][:,(xi+1)%gx]
        out+=a*((A*(1-xf)+B*xf)*(1-yf)+(C*(1-xf)+D*xf)*yf);t+=a;a*=p
    return out/t
def nrm(h,s):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*s
    n=np.dstack([-dx,dy,np.ones_like(h)]);n/=np.linalg.norm(n,axis=2,keepdims=True);return ((n*.5+.5)*255).astype('uint8')
def rgb(t,a,b): a=np.array(a);b=np.array(b);t=np.clip(t,0,1)[...,None];return (a+(b-a)*t).clip(0,255).astype('uint8')
sv=lambda a,n:Image.fromarray(a).save(f'tex/{n}.png')
# Stein
h=noise(6,6,6,.55,1);c=np.abs(noise(5,5,4,.5,2)-.5);cr=np.clip(1-c*28,0,1)*(noise(3,3,2,.5,9)>.52)
# Holz (Maserung entlang x)
w=noise(2,10,4,.5,4);g=noise(3,64,3,.6,5);k=.5+.5*np.sin((w*9+g*1.2)*6.28);t=.55*k+.45*g
# Efeublatt mit Alpha
S=128;y,x=np.mgrid[0:S,0:S]/S*2-1;a=np.arctan2(x,-(y-.25));r=np.hypot(x,y-.25)
R=.62+.24*np.cos(a*5)*(np.abs(a)<2.4)+.1*np.cos(a);al=r<R
im=np.zeros((S,S,4),'uint8');v=np.minimum(np.abs(x),np.abs(np.abs(x)-np.abs(y-.25)*.95));im[...,:3]=rgb(1-r-.25*(v<.03),[34,84,58],[120,190,96]);im[...,3]=al*255
Image.fromarray(im).save('tex/leaf.png')
