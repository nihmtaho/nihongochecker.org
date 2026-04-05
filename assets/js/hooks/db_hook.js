import db from '../db.js';

const DbHook = {
  async mounted() {
    // Load settings immediately on mount and notify the server
    try {
      const settings = await db.settings.get('default');
      this.pushEvent('db:settings_loaded', { settings: settings || null });
    } catch (err) {
      console.error('Initial settings load failed:', err);
      this.pushEvent('db:settings_loaded', { settings: null });
    }

    this.handleEvent('db:load_settings', async (_data) => {
      try {
        const settings = await db.settings.get('default');
        this.pushEvent('db:settings_loaded', { settings: settings || null });
      } catch (error) {
        console.error('Load settings failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:save_settings', async (data) => {
      try {
        await db.settings.put({ id: 'default', ...data });
        this.pushEvent('db:settings_saved', { ok: true });
      } catch (error) {
        console.error('Save settings failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:save_history', async (data) => {
      try {
        await db.history.add({
          timestamp: new Date().toISOString(),
          input: data.input,
          corrected: data.corrected,
          corrections: data.corrections || [],
          tone: data.tone,
          model: data.model,
          no_errors: data.no_errors || false
        });
        this.pushEvent('db:history_saved', { ok: true });
      } catch (error) {
        console.error('Save history failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:load_history', async (data) => {
      try {
        let records = await db.history.orderBy('timestamp').reverse().toArray();

        if (data.tone) records = records.filter(r => r.tone === data.tone);
        if (data.model) records = records.filter(r => r.model === data.model);
        if (data.date_range) {
          const now = new Date();
          let cutoff;
          if (data.date_range === 'today') {
            cutoff = new Date(now.getFullYear(), now.getMonth(), now.getDate());
          } else if (data.date_range === 'week') {
            cutoff = new Date(now - 7 * 24 * 60 * 60 * 1000);
          } else if (data.date_range === 'month') {
            cutoff = new Date(now - 30 * 24 * 60 * 60 * 1000);
          }
          if (cutoff) records = records.filter(r => new Date(r.timestamp) >= cutoff);
        }
        if (data.limit) records = records.slice(0, data.limit);

        this.pushEvent('db:history_loaded', { history: records });
      } catch (error) {
        console.error('Load history failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:delete_history', async (data) => {
      try {
        if (data.id !== undefined && data.id !== null) {
          await db.history.delete(data.id);
        } else {
          await db.history.clear();
        }
        this.pushEvent('db:deleted', { ok: true });
      } catch (error) {
        console.error('Delete history failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });

    this.handleEvent('db:export_history', async (_data) => {
      try {
        const records = await db.history.orderBy('timestamp').reverse().toArray();
        const json = JSON.stringify(records, null, 2);
        const blob = new Blob([json], { type: 'application/json' });
        const url = URL.createObjectURL(blob);
        const date = new Date().toISOString().slice(0, 10).replace(/-/g, '');
        const a = document.createElement('a');
        a.href = url;
        a.download = `nihongo_checker_history_${date}.json`;
        a.click();
        URL.revokeObjectURL(url);
      } catch (error) {
        console.error('Export history failed:', error);
        this.pushEvent('db:error', { message: error.message });
      }
    });
  }
};

export default DbHook;
