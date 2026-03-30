import db from './db.js';

export async function migrateFromLocalStorage() {
  if (localStorage.getItem('nihongo_migrated_v13')) {
    return;
  }

  try {
    const oldSettings = localStorage.getItem('nihongo_checker_settings');
    if (oldSettings) {
      const parsed = JSON.parse(oldSettings);
      await db.settings.put({
        id: 'default',
        ollama_url: parsed.ollama_url || 'http://localhost:11434',
        model_name: parsed.model_name || '',
        setup_complete: parsed.setup_complete || false
      });
    }

    const oldHistory = localStorage.getItem('nihongo_checker_history');
    if (oldHistory) {
      const parsed = JSON.parse(oldHistory);
      const newRecords = parsed.map(record => ({
        timestamp: record.timestamp || new Date().toISOString(),
        input: record.input,
        corrected: record.corrected,
        corrections: record.corrections || [],
        tone: record.tone || 'formal',
        model: record.model || '',
        no_errors: record.no_errors || false
      }));
      await db.history.bulkAdd(newRecords);
    }

    localStorage.setItem('nihongo_migrated_v13', 'true');
    localStorage.removeItem('nihongo_checker_settings');
    localStorage.removeItem('nihongo_checker_history');
    console.log('Migration to IndexedDB complete');
  } catch (error) {
    console.error('Migration failed:', error);
  }
}
