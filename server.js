const express = require('express');
const cors = require('cors');
const fetch = require('node-fetch');
const path = require('path');

const app = express();

/* ===============================
   CORS (WAJIB BUAT NGROK)
================================ */
app.use(cors({
  origin: '*',
  methods: ['GET'],
  allowedHeaders: ['Content-Type']
}));

app.use((req, res, next) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET');
  res.header('Access-Control-Allow-Headers', 'Content-Type');
  next();
});

/* ===============================
   SERVE FLUTTER WEB
================================ */
const webPath = path.join(__dirname, 'build', 'web');
app.use(express.static(webPath));

app.get('/', (req, res) => {
  res.sendFile(path.join(webPath, 'index.html'));
});

/* ===============================
   API: GEOCODE
================================ */
app.get('/geocode', async (req, res) => {
  try {
    const name = req.query.name;
    if (!name) {
      return res.status(400).json({ error: 'name required' });
    }

    const url =
      `https://geocoding-api.open-meteo.com/v1/search` +
      `?name=${encodeURIComponent(name)}` +
      `&count=1&language=id&format=json`;

    const r = await fetch(url);
    const data = await r.json();

    res.json(data);
  } catch (err) {
    res.status(500).json({
      error: 'geocode error',
      detail: String(err),
    });
  }
});

/* ===============================
   API: SUGGEST
================================ */
app.get('/suggest', async (req, res) => {
  try {
    const q = req.query.q;
    if (!q) {
      return res.status(400).json({ error: 'q required' });
    }

    const url =
      `https://geocoding-api.open-meteo.com/v1/search` +
      `?name=${encodeURIComponent(q)}` +
      `&count=5&language=id&format=json`;

    const r = await fetch(url);
    const data = await r.json();

    res.json(data);
  } catch (err) {
    res.status(500).json({
      error: 'suggest error',
      detail: String(err),
    });
  }
});

/* ===============================
   API: FORECAST
================================ */
app.get('/forecast', async (req, res) => {
  try {
    const { lat, lon } = req.query;
    if (!lat || !lon) {
      return res.status(400).json({ error: 'lat and lon required' });
    }

    const url =
      `https://api.open-meteo.com/v1/forecast` +
      `?latitude=${lat}` +
      `&longitude=${lon}` +
      `&current=temperature_2m,weather_code` +
      `&hourly=temperature_2m,weather_code,precipitation_probability` +
      `&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code` +
      `&timezone=auto`;

    const r = await fetch(url);
    const data = await r.json();

    res.json(data);
  } catch (err) {
    res.status(500).json({
      error: 'forecast error',
      detail: String(err),
    });
  }
});

/* ===============================
   START SERVER
================================ */
const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
  console.log(`✅ Weather API + Flutter Web running on port ${PORT}`);
});
