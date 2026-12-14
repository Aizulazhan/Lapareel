const auth = require('C:/Users/mzpas/AppData/Roaming/npm/node_modules/firebase-tools/lib/auth.js');
(async () => {
 const account = auth.getGlobalDefaultAccount(); if (!account) throw Error('Firebase login required');
 const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
 const base='https://firestore.googleapis.com/v1/projects/lapareel/databases/(default)/documents';
 async function call(url, options={}) { const response=await fetch(url,{...options,headers:{Authorization:`Bearer ${token.access_token}`,'Content-Type':'application/json'}}); if(!response.ok) throw Error(`Firestore request failed: ${response.status}`); return response.json(); }
 let page, repaired=0;
 do {
  const result=await call(`${base}/Users?pageSize=100${page ? '&pageToken='+encodeURIComponent(page):''}`);
  for(const user of result.documents ?? []) {
   const uid=user.name.split('/').pop(); const url=`${base}/Profiles/${encodeURIComponent(uid)}`;
   const existing=await fetch(url,{headers:{Authorization:`Bearer ${token.access_token}`}});
   if(existing.ok) continue; if(existing.status!==404) throw Error('Profile lookup failed');
   await call(`${base}:commit`,{method:'POST',body:JSON.stringify({writes:[{update:{name:`projects/lapareel/databases/(default)/documents/Profiles/${uid}`,fields:{userId:{stringValue:uid},displayName:user.fields?.displayName ?? {stringValue:''},profileImageUrl:user.fields?.profileImageUrl ?? {stringValue:''}}},currentDocument:{exists:false}}]})}); repaired++;
  } page=result.nextPageToken;
 } while(page);
 console.log(`Repaired ${repaired} missing public profiles.`);
})().catch(e=>{ console.error(e.message);process.exitCode=1;});
