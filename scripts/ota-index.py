#!/usr/bin/env python3
"""Generate schema-2 OTA index for x86_64 release assets."""
import hashlib, json, pathlib, sys, time
upload=pathlib.Path(sys.argv[1]); base=sys.argv[2].rstrip("/")
devices={}
for f in sorted(upload.glob("*combined*.img.gz")):
    variant="efi" if "efi" in f.name else "bios"
    data=f.read_bytes()
    entry={"version":time.strftime("%Y%m%d"),"build_date":int(time.time()),"url":f"{base}/{f.name}","sha256":hashlib.sha256(data).hexdigest(),"size":len(data),"file":f.name,"target":"x86/64","device":"x86_64","variant":variant}
    devices[f"x86_64+{variant}"]=entry
    if variant=="bios": devices["x86_64"]=entry
print(json.dumps({"schema":2,"generated":int(time.time()),"dist":"OpenWrt","devices":devices},indent=2))
