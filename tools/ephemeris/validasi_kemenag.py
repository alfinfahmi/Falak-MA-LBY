#!/usr/bin/env python3
"""
Validasi tinggi hilal metode Ephemeris thd data hisab Kemenag RI (18 Des 2026).
Mencetak, per bulan 1447-1448 H, tinggi mar'i aplikasi (piringan atas +
refraksi + dip) dan tinggi "versi Kemenag" (pusat bulan toposentrik +
refraksi, elevasi 0) di Sabang & Lirboyo. Tanda * = keputusan MABIMS
berbeda antara kedua konvensi. Jalankan dari folder ini:
    python3 validasi_kemenag.py
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hisab_ephemeris_ref import *
E=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/data/ephemeris/")
d = Data([E+f"{y}.csv" for y in (2025,2026,2027)])
nama=["Muharram","Safar","Rabiul Awal","Rabiul Akhir","Jumadil Awal","Jumadil Akhir","Rajab","Sya'ban","Ramadan","Syawal","Zulkaidah","Zulhijah"]
ep=datetime(2026,2,17,12)  # Ramadan 1447
def kemenag(ij,la,lo,z,el):
    r=hitung(d,ij,la,lo,el,z); lokal=ij+timedelta(hours=z); hari=datetime(lokal.year,lokal.month,lokal.day)
    gu=hari+timedelta(hours=r['ghurub']-z); hp=d.interp(gu,"hp"); h=r['hakiki']; h1=h-hp*cosd(h)
    return r, h1+0.0167/tand(h1+7.31/(h1+4.4))
for k in range(-8,17):
    bi=(8+k)%12; th=1447+(8+k)//12
    ij=ijtimak_utc(d, ep+timedelta(days=29.530589*k))
    rS,kS=kemenag(ij,5.8926,95.3238,7,0)
    rL,kL=kemenag(ij,-7.8127,112.0008,7,70)  # Lirboyo kira2
    flag=lambda r,k: ("*" if (r['mari']>=3)!=(k>=3) and r['elongasi']>=6.4 else " ")
    print(f"{nama[bi]:13s}{th} ijt {(ij+timedelta(hours=7)):%d-%m-%Y %H:%M} WIB | Sabang mar'i {rS['mari']:6.2f} kmg {kS:6.2f} el {rS['elongasi']:5.2f}{flag(rS,kS)}| Lirboyo mar'i {rL['mari']:6.2f} kmg {kL:6.2f} el {rL['elongasi']:5.2f}{flag(rL,kL)}")
