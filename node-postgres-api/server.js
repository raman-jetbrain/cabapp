import express from "express";
import cors from "cors";
import { Pool } from "pg";
import dotenv from "dotenv";
dotenv.config();

const app = express();
app.use(cors());
app.use(express.json());

// Example PG pool (adjust env or use individual params)
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  // ssl: { rejectUnauthorized: false } // if needed for hosted DBs
});

app.get("/health", (req, res) => res.json({ ok: true }));

app.get("/vehicles", async (req, res) => {
  try {
    const { rows } = await pool.query("SELECT id, name, price FROM vehicles LIMIT 10");
    res.json(rows);
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: "DB error" });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`API listening on http://localhost:${PORT}`));