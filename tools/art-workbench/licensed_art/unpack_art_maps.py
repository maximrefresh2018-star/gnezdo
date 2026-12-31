"""Extract raster maps only from the public 7z, no scripts or arbitrary paths."""
import ctypes as C
from pathlib import Path
import sys
a=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(exist_ok=True,parents=True)
lib=C.CDLL("libarchive.so.13")
def setup(name,args,ret):
 f=getattr(lib,name);f.argtypes=args;f.restype=ret;return f
p=C.c_void_p; i=C.c_int; sz=C.c_size_t
new=setup("archive_read_new",[],p);support=setup("archive_read_support_format_7zip",[p],i)
openfile=setup("archive_read_open_filename",[p,C.c_char_p,sz],i)
header=setup("archive_read_next_header",[p,C.POINTER(p)],i);name=setup("archive_entry_pathname",[p],C.c_char_p)
read=setup("archive_read_data",[p,p,sz],C.c_ssize_t);free=setup("archive_read_free",[p],i)
arc=new();support(arc);assert openfile(arc,str(a).encode(),65536)==0
ent=p();buf=C.create_string_buffer(65536)
while True:
 status=header(arc,C.byref(ent))
 if status==1:break
 if status not in (0,-20):raise RuntimeError(status)
 path=Path(name(ent).decode())
 if path.suffix.lower() not in ('.png','.jpg','.jpeg'):continue
 dst=out/path.name
 if dst.exists():raise RuntimeError('Duplicate map')
 with dst.open('wb') as f:
  while True:
   n=read(arc,buf,len(buf))
   if n<0:raise RuntimeError(n)
   if n==0:break
   f.write(buf.raw[:n])
 print(dst.name,dst.stat().st_size)
free(arc)
