@echo off
title EMERS2 Emergency NLP & Triage API
echo ========================================================
echo Starting EMERS2 Emergency NLP & RAG Backend Server...
echo Host: 0.0.0.0:8000
echo ========================================================
python -m uvicorn app:app --host 0.0.0.0 --port 8000 --reload
pause
