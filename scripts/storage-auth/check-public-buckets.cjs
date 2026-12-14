(async()=>{
for(const bucket of ['lapareel-videos','lapareel-profiles']) {
 const r=await fetch(`https://ddgwxguxxbbtcqyilcpj.supabase.co/storage/v1/object/public/${bucket}/__lapareel_diagnostic_missing_file__`);
 console.log(JSON.stringify({bucket,status:r.status,body:(await r.text()).slice(0,800)}));
}
})().catch(e=>{console.error(e.message);process.exitCode=1;});
