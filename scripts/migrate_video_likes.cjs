const auth = require('C:/Users/mzpas/AppData/Roaming/npm/node_modules/firebase-tools/lib/auth.js');
(async () => {
 const account = auth.getGlobalDefaultAccount(); if (!account) throw Error('Firebase login required');
 const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
 const base='https://firestore.googleapis.com/v1/projects/lapareel/databases/(default)/documents';
 async function call(url, options={}) { const response=await fetch(url,{...options,headers:{Authorization:`Bearer ${token.access_token}`,'Content-Type':'application/json'}}); if(!response.ok) throw Error(`Firestore request failed: ${response.status}`); return response.json(); }

 let page; const latest = new Map();
 do {
  const result=await call(`${base}/Interactions?pageSize=100${page ? '&pageToken='+encodeURIComponent(page):''}`);
  for(const doc of result.documents ?? []) {
   const f=doc.fields ?? {};const video=f.videoId?.stringValue; const user=f.userId?.stringValue;
   if(!video || !user) continue;
   const key=video+'_'+user; const date=f.updatedAt?.timestampValue ?? f.createdAt?.timestampValue ?? '';
   if(!latest.has(key) || date > latest.get(key).date) latest.set(key,{video,user,date,liked:f.liked?.booleanValue===true});
  } page=result.nextPageToken;
 } while(page);
 let migrated=0;
 for(const [key,value] of latest) {
  if(!value.liked) continue;
  const response=await fetch(`${base}/VideoLikes/${encodeURIComponent(key)}`,{headers:{Authorization:`Bearer ${token.access_token}`}});
  if(response.ok)continue; if(response.status!==404)throw Error('Like lookup failed');
  await call(`${base}:commit`,{method:'POST',body:JSON.stringify({writes:[{update:{name:`projects/lapareel/databases/(default)/documents/VideoLikes/${key}`,fields:{videoId:{stringValue:value.video},userId:{stringValue:value.user},createdAt:{timestampValue:new Date().toISOString()}}},currentDocument:{exists:false}}]})}); migrated++;
 }
 console.log(`Migrated ${migrated} existing video likes.`);

})().catch(e=>{ console.error(e.message);process.exitCode=1;});
