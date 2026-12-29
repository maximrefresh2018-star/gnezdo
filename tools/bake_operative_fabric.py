"""Original cosmetic textile for the selectable Scout's first-person sleeves."""
from pathlib import Path
import numpy as np
from PIL import Image
rng=np.random.default_rng(873)
y,x=np.indices((512,512));v=.017*np.sin(x*2.7)**5+.016*np.sin(y*2.4)**5+.013*rng.normal(0,1,(512,512))+.018*np.sin(x*.09+y*.047)
base=np.array([42,91,97.])+v[:,:,None]*255
Image.fromarray(np.uint8(np.clip(base,0,255))).save(Path(__file__).resolve().parents[1]/'assets/operative_teal_fabric.jpg',quality=92)
