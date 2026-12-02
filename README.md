# Plant Detect Pro

AI-powered plant disease detection system using Google Gemini 1.5 Flash.

## Project Structure
- `/frontend`: React + Vite + Tailwind CSS
- `/backend`: FastAPI + Python

## How to Run

### 1. Backend Setup
```bash
cd backend
python -m venv venv
# Windows:
venv\Scripts\activate
# Mac/Linux:
source venv/bin/activate

pip install -r requirements.txt
python main.py
```

### 2. Frontend Setup
```bash
cd frontend
npm install
npm run dev
```

## Features
- Upload plant leaf photos
- Instant AI analysis for diseases
- Treatment recommendations
- Confidence scoring
