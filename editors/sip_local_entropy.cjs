'use strict';
// Fixed local-only CSPRNG helper. It accepts no arguments, no stdin
// payload, no requested command, no path, and performs no network I/O.
const {randomBytes}=require('node:crypto');
if(process.argv.length!==2){process.exitCode=1;}
else process.stdout.write(randomBytes(32).toString('base64url')+' '+randomBytes(16).toString('hex')+'\n');
