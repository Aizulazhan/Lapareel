'use strict';
const foods = require('../data/malaysian_foods.json');
const {localDatabase} = require('./local-db');
async function main() {
  if (foods.length !== 100) throw new Error('Expected 100 foods.');
  const db = localDatabase('lapareel');
  try {
    const batch = db.batch();
    for (const food of foods) {
      const id = food.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
      batch.set(db.collection('FoodCatalog').doc(id), {...food, id, active: true});
    }
    await batch.commit();
    const saved = await db.collection('FoodCatalog').get();
    for (const food of foods) {
      const id = food.name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
      if (saved.docs.find(doc => doc.id === id)?.data().name !== food.name) throw new Error('Catalog verification failed.');
    }
    console.log('Seeded and verified all 100 canonical foods in lapareel.');
  } finally { await db.terminate(); }
}
main().catch(error => {console.error(error.message); process.exitCode = 1;});
