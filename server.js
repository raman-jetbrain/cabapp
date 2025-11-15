import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import { pool } from './config/db.js';
import authRoutes from './routes/authRoutes.js';
import driverRoutes from './routes/driverRoutes.js';
import rideRoutes from './routes/rideRoutes.js';

dotenv.config();
const app = express();

app.use(cors());
app.use(express.json());

// Test DB Connection
pool.connect()
  .then(() => console.log('✅ PostgreSQL connected'))
  .catch(err => console.error('❌ DB Connection Error:', err.message));

app.get('/', (req, res) => res.send('Taxi Booking API Running 🚖'));

app.use('/api/auth', authRoutes);
app.use('/api/driver', driverRoutes);
app.use('/api/ride', rideRoutes);

const PORT = process.env.PORT || 5000;
app.listen(PORT, () => console.log(`🚀 Server running on port ${PORT}`));

