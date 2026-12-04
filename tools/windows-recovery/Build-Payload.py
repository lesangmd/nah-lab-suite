#!/usr/bin/env python3
from pathlib import Path
p=Path(__file__).with_name('NAH-Recovery-Runner.ps1')
b=p.read_bytes()
if not b.startswith(b'\xef\xbb\xbf') or b'# SIG # Begin signature block' not in b:
    raise SystemExit('Refusing to embed unsigned or non-UTF8-BOM PowerShell')
rows=['#ifndef NAH_RECOVERY_PAYLOAD_H','#define NAH_RECOVERY_PAYLOAD_H',
      '#define NAH_RECOVERY_PAYLOAD_SIZE '+str(len(b)),
      'static const unsigned char NAH_RECOVERY_PAYLOAD[] = {']
for i in range(0,len(b),24):
    rows.append(','.join('0x%02X'%x for x in b[i:i+24])+',')
rows += ['};','#endif']
p.with_name('NAH-Recovery-Payload.h').write_text('\n'.join(rows)+'\n',encoding='ascii')
print('Signed UTF-8-BOM payload:',len(b),'bytes')
