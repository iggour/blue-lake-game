import sys, cv2, numpy as np
from mask import fg_mask
n=sys.argv[1]; s=float(sys.argv[2]) if len(sys.argv)>2 else 1.0
a,fg,al,bg=fg_mask(f"src/{n}.jpeg", thr=34)
ys,xs=np.where(fg); X0,X1,Y0,Y1=xs.min()-20,xs.max()+20,ys.min()-20,ys.max()+20
c=cv2.resize(a[Y0:Y1,X0:X1][:,:,::-1].copy(),None,fx=s,fy=s)
for ox in range((X0//20+1)*20,X1,20):
    X=int((ox-X0)*s); m=ox%100==0
    cv2.line(c,(X,0),(X,c.shape[0]),(0,0,255) if m else (190,190,255),1)
    if m: cv2.putText(c,str(ox),(X+2,12),cv2.FONT_HERSHEY_SIMPLEX,0.4,(0,0,255),1)
for oy in range((Y0//20+1)*20,Y1,20):
    Y=int((oy-Y0)*s); m=oy%100==0
    cv2.line(c,(0,Y),(c.shape[1],Y),(0,160,0) if m else (180,230,180),1)
    if m: cv2.putText(c,str(oy),(2,Y-2),cv2.FONT_HERSHEY_SIMPLEX,0.4,(0,140,0),1)
cv2.imwrite(f"debug/{n}_grid.png",c); print(n,X0,Y0,X1,Y1,c.shape)
