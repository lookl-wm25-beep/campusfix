import { transaction } from './db.js';

export async function deleteExpiredReports(db) {
  return transaction(db, async client => {
    const expired = (await client.query(`
      SELECT id, student_id, assigned_staff_id FROM reports
      WHERE status = 'completed'
        AND completed_at <= now() - interval '24 hours'
      FOR UPDATE SKIP LOCKED
    `)).rows;
    if (!expired.length) return [];
    const ids = expired.map(report => report.id);
    await client.query('DELETE FROM report_history WHERE report_id = ANY($1::int[])', [ids]);
    await client.query('DELETE FROM point_transactions WHERE report_id = ANY($1::int[])', [ids]);
    await client.query('DELETE FROM reports WHERE id = ANY($1::int[])', [ids]);
    return expired;
  });
}

export function startReportRetention(db, publish, logger = console) {
  let running = false;
  const clean = async () => {
    if (running) return;
    running = true;
    try {
      const deleted = await deleteExpiredReports(db);
      if (deleted.length) {
        publish([...new Set(deleted.flatMap(report => [report.student_id, report.assigned_staff_id]).filter(Boolean))]);
        logger.info(`Deleted ${deleted.length} completed reports older than 24 hours.`);
      }
    } catch (error) {
      logger.error('Completed report cleanup failed:', error.message);
    } finally {
      running = false;
    }
  };
  const timer = setInterval(clean, 60_000);
  timer.unref();
  void clean();
  return () => clearInterval(timer);
}
