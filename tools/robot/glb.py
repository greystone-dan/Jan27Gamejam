# Reads a GLB: load(file) gives its JSON and a function that returns an accessor as an array.
import json,struct,numpy as np
def load(f):
    d=open(f,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n]); b=d[28+n:]
    T={5120:'i1',5121:'u1',5122:'i2',5123:'u2',5125:'u4',5126:'f4'};C={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
    def acc(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);t=np.dtype(T[a['componentType']]);c=C[a['type']];s=v.get('byteStride',0) or t.itemsize*c
        return np.array([np.frombuffer(b,t,c,o+k*s) for k in range(a['count'])])
    return j,acc
