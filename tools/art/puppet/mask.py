import cv2, numpy as np, scipy.ndimage as ndi
def fg_mask(path, skin=False, thr=34):
    a=cv2.imread(path)[:,:,::-1].astype(np.float32)
    b=cv2.GaussianBlur(a,(5,5),0)
    bg=np.median(np.concatenate([a[:30,:30],a[:30,-30:],a[-30:,:30],a[-30:,-30:]]).reshape(-1,3),0)
    d=np.abs(b-bg).sum(2)
    m=d>thr
    if skin:
        b9=cv2.GaussianBlur(a,(9,9),0)
        rg=(b9[:,:,0]-b9[:,:,1])-(bg[0]-bg[1])
        m|=rg>4.0
    m=ndi.binary_opening(m,iterations=1)
    m=ndi.binary_closing(m,iterations=2)
    m=ndi.binary_fill_holes(m)
    lab,n=ndi.label(m); sz=ndi.sum(m,lab,range(1,n+1))
    keep=np.isin(lab,1+np.where(sz>=400)[0])
    # soft alpha edge
    alpha=cv2.GaussianBlur(keep.astype(np.float32),(3,3),0)
    return a.astype(np.uint8), keep, alpha, bg
