const express = require('express');

const STATUSES = ['pending', 'paid', 'shipped', 'cancelled'];
const FIELDS = ['customer_name', 'item_name', 'quantity', 'unit_price', 'status'];

// Returns an error message, or null when the body is valid.
// partial = true for PUT (only the sent fields are checked).
function validate(body, partial) {
  if (!body || typeof body !== 'object') return 'Body harus JSON';
  const keys = Object.keys(body).filter((k) => FIELDS.includes(k));
  if (partial && keys.length === 0) return `Kirim minimal satu field: ${FIELDS.join(', ')}`;

  const has = (k) => body[k] !== undefined;
  if (!partial) {
    for (const k of ['customer_name', 'item_name', 'quantity', 'unit_price']) {
      if (!has(k)) return `Field "${k}" wajib diisi`;
    }
  }
  for (const k of ['customer_name', 'item_name']) {
    if (has(k) && (typeof body[k] !== 'string' || !body[k].trim() || body[k].length > 100)) {
      return `"${k}" harus teks 1-100 karakter`;
    }
  }
  if (has('quantity') && !(Number.isInteger(body.quantity) && body.quantity > 0)) {
    return '"quantity" harus bilangan bulat > 0';
  }
  if (has('unit_price') && !(typeof body.unit_price === 'number' && body.unit_price >= 0)) {
    return '"unit_price" harus angka >= 0';
  }
  if (has('status') && !STATUSES.includes(body.status)) {
    return `"status" harus salah satu dari: ${STATUSES.join(', ')}`;
  }
  return null;
}

function parseId(req, res) {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    res.status(400).json({ error: 'id tidak valid' });
    return null;
  }
  return id;
}

function createApp(db) {
  const app = express();
  app.use(express.json());

  // Connectivity check: proves EC2 can reach RDS.
  app.get('/health', async (req, res) => {
    try {
      await db.query('SELECT 1');
      res.json({ status: 'ok', db: 'connected' });
    } catch (err) {
      res.status(503).json({ status: 'error', db: 'unreachable', detail: err.code || err.message });
    }
  });

  // CREATE
  app.post('/orders', async (req, res, next) => {
    try {
      const error = validate(req.body, false);
      if (error) return res.status(400).json({ error });
      const { customer_name, item_name, quantity, unit_price, status = 'pending' } = req.body;
      const [result] = await db.execute(
        'INSERT INTO orders (customer_name, item_name, quantity, unit_price, status) VALUES (?, ?, ?, ?, ?)',
        [customer_name.trim(), item_name.trim(), quantity, unit_price, status]
      );
      const [rows] = await db.execute('SELECT * FROM orders WHERE id = ?', [result.insertId]);
      res.status(201).json(rows[0]);
    } catch (err) {
      next(err);
    }
  });

  // READ (all)
  app.get('/orders', async (req, res, next) => {
    try {
      const [rows] = await db.query('SELECT * FROM orders ORDER BY id DESC');
      res.json(rows);
    } catch (err) {
      next(err);
    }
  });

  // READ (one)
  app.get('/orders/:id', async (req, res, next) => {
    try {
      const id = parseId(req, res);
      if (id === null) return;
      const [rows] = await db.execute('SELECT * FROM orders WHERE id = ?', [id]);
      if (rows.length === 0) return res.status(404).json({ error: 'Order tidak ditemukan' });
      res.json(rows[0]);
    } catch (err) {
      next(err);
    }
  });

  // UPDATE
  app.put('/orders/:id', async (req, res, next) => {
    try {
      const id = parseId(req, res);
      if (id === null) return;
      const error = validate(req.body, true);
      if (error) return res.status(400).json({ error });

      const keys = FIELDS.filter((k) => req.body[k] !== undefined);
      const values = keys.map((k) => (typeof req.body[k] === 'string' ? req.body[k].trim() : req.body[k]));
      // Column names come from the FIELDS whitelist, values are parameterized.
      const [result] = await db.execute(
        `UPDATE orders SET ${keys.map((k) => `${k} = ?`).join(', ')} WHERE id = ?`,
        [...values, id]
      );
      if (result.affectedRows === 0) return res.status(404).json({ error: 'Order tidak ditemukan' });
      const [rows] = await db.execute('SELECT * FROM orders WHERE id = ?', [id]);
      res.json(rows[0]);
    } catch (err) {
      next(err);
    }
  });

  // DELETE
  app.delete('/orders/:id', async (req, res, next) => {
    try {
      const id = parseId(req, res);
      if (id === null) return;
      const [result] = await db.execute('DELETE FROM orders WHERE id = ?', [id]);
      if (result.affectedRows === 0) return res.status(404).json({ error: 'Order tidak ditemukan' });
      res.status(204).end();
    } catch (err) {
      next(err);
    }
  });

  app.use((req, res) => res.status(404).json({ error: 'Endpoint tidak ada' }));

  // eslint-disable-next-line no-unused-vars
  app.use((err, req, res, next) => {
    if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'JSON tidak valid' });
    console.error(err);
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}

module.exports = { createApp, validate };
