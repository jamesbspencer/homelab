# 📋 Spencer's Homelab Roadmap & Todo

This file tracks upcoming features, architectural improvements, and exploration initiatives for the homelab.

---

## 🎯 Active Initiatives & Roadmap

### 1. 🎙️ Fully Offline Voice & Speech AI Stack (Piper & Faster-Whisper)
- [ ] **Local Text-to-Speech (Piper)**: Deploy a containerized Piper TTS server on the `ai` network for low-latency neural speech generation.
- [ ] **Local Speech-to-Text (Faster-Whisper)**: Deploy a GPU-accelerated Whisper endpoint on the `ai` network for local speech transcription.
- [ ] **Open WebUI Voice Integration**: Route Open WebUI's voice and audio tools to local Piper and Whisper endpoints instead of cloud APIs.

### 2. 🗄️ PostgreSQL Maintenance (`pgvector`)
- [ ] **Refresh `template1` Collation Version**: `template1` reports a collation version mismatch (`2.36` vs OS `2.41`), which required `TEMPLATE template0` when creating the `memd` database. Run a planned maintenance check/rebuild and `ALTER DATABASE template1 REFRESH COLLATION VERSION`.
