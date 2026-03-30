import Dexie from 'dexie';

const db = new Dexie('nihongo_checker');

db.version(1).stores({
  settings: 'id',
  history: '++id, timestamp, tone, model'
});

export default db;
