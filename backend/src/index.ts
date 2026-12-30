import "dotenv/config";
import express from "express";
import { pool } from "./db.js";

const app = express();
app.use(express.json());

app.get("/salud", async (_req, res) => {
  const r = await pool.query("SELECT now() AS ahora");
  res.json({ ok: true, ahora: r.rows[0].ahora });
});

const puerto = Number(process.env.PORT ?? 3000);
app.listen(puerto, () => {
  console.log(`Servidor escuchando en http://localhost:${puerto}`);
});