import pool from "../config/db.js";

export const createUserTable = async () => {
  const query = `
    CREATE TABLE IF NOT EXISTS users (
      id SERIAL PRIMARY KEY,
      name VARCHAR(100) NOT NULL,
      email VARCHAR(150) UNIQUE NOT NULL,
      password VARCHAR(200) NOT NULL
    );
  `;
  await pool.query(query);
};

export const getAllUsers = async () => {
  const result = await pool.query("SELECT id, name, email FROM users ORDER BY id ASC");
  return result.rows;
};

export const getUserById = async (id) => {
  const result = await pool.query("SELECT id, name, email FROM users WHERE id=$1", [id]);
  return result.rows[0];
};

export const updateUser = async (id, name, email) => {
  const result = await pool.query(
    "UPDATE users SET name=$1, email=$2 WHERE id=$3 RETURNING id, name, email",
    [name, email, id]
  );
  return result.rows[0];
};

export const deleteUser = async (id) => {
  const result = await pool.query("DELETE FROM users WHERE id=$1 RETURNING id", [id]);
  return result.rows[0];
};
