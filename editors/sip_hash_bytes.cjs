'use strict';
// Local-only bounded digest helper. No arguments, no code interpretation,
// no filesystem/network I/O beyond stdin/stdout.
const {createHash}=require('node:crypto');
if(process.argv.length!==2){process.exitCode=1;}
else{
    const hash=createHash('sha256');let n=0,failed=false;
    process.stdin.on('data',chunk=>{n+=chunk.length;if(n>4*1024*1024){failed=true;process.stdin.destroy();process.exitCode=1;}else hash.update(chunk);});
    process.stdin.on('error',()=>{failed=true;process.exitCode=1;});
    process.stdin.on('end',()=>{if(!failed)process.stdout.write(hash.digest('hex')+'\n');});
}
