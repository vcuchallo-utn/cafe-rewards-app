import pg from "pg";

const url = process.env.DATABASE_URL;
if (!url) {
  throw new Error("Falta DATABASE_URL en el archivo .env");
}

export const pool = new pg.Pool({ connectionString: url });