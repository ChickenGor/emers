import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from triage_classifier import EmergencyTriageClassifier

os.environ["OPENAI_API_KEY"] = os.getenv("OPENAI_API_KEY", "")
os.environ["PINECONE_API_KEY"] = os.getenv("PINECONE_API_KEY", "")

INDEX_NAME = "malaysia-first-aid-kb"

# Initialize FastAPI app
app = FastAPI(
    title="EMERS2 Malaysian Emergency NLP & RAG API",
    description="Hybrid Malaysian Emergency NLP with Slang Normalization, Triage Classification, and Knowledge Retrieval."
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Initialize NLP Triage Classifier
triage_classifier = EmergencyTriageClassifier(model_path="triage_model.pkl")

# Define the request body structure
class QueryRequest(BaseModel):
    question: str

@app.get("/health")
def health_endpoint():
    return {
        "status": "online",
        "service": "EMERS2 Malaysian Emergency NLP & RAG API",
        "triage_classifier": "active",
        "classes": ["RED", "YELLOW", "GREEN"]
    }

@app.post("/triage")
def triage_endpoint(request: QueryRequest):
    try:
        result = triage_classifier.predict(request.question)
        return {
            "status": "success",
            "question": request.question,
            "triage": {
                **result,
                "level": result["triage_level"]
            }
        }
    except Exception as e:
        return {"status": "error", "message": str(e)}

@app.post("/chat")
def chat_endpoint(request: QueryRequest):
    try:
        # 1. NLP Preprocessing & Machine Learning Triage Classification
        triage_result = triage_classifier.predict(request.question)
        normalized_query = triage_result["normalized_query"]
        is_critical = triage_result["is_critical"]
        triage_level = triage_result["triage_level"]

        # 2. Attempt Pinecone / OpenAI RAG chain with fallback
        try:
            from langchain_openai import OpenAIEmbeddings, ChatOpenAI
            from langchain_pinecone import PineconeVectorStore
            from langchain_classic.chains import create_retrieval_chain
            from langchain_classic.chains.combine_documents import create_stuff_documents_chain
            from langchain_core.prompts import ChatPromptTemplate

            embeddings = OpenAIEmbeddings(model="text-embedding-3-small")
            vector_store = PineconeVectorStore.from_existing_index(
                index_name=INDEX_NAME, 
                embedding=embeddings
            )
            retriever = vector_store.as_retriever(search_kwargs={"k": 2})
            llm = ChatOpenAI(model="gpt-4o-mini", temperature=0)

            critical_prefix = ""
            if is_critical:
                critical_prefix = (
                    "CRITICAL WARNING: This situation is classified as TRIAGE RED (LIFE-THREATENING). "
                    "Immediately begin your response with: '⚠️ [MERS 999 RED ALERT: CALL 999 IMMEDIATELY]'. "
                    "Provide direct, calm, step-by-step life-saving first-aid actions (e.g., CPR compressions, "
                    "severe bleeding direct pressure, clearing airway). Keep steps extremely concise and urgent.\n\n"
                )

            system_prompt = (
                "You are an expert Malaysian emergency first-aid assistant for EMERS2. "
                f"{critical_prefix}"
                "You fluently understand and support all Malaysian languages and dialects: "
                "1. Bahasa Melayu (Standard BM, Bahasa Pasar, and SMS shortcuts like 'xleh', 'skrg', 'rebah'), "
                "2. English (including Malaysian Manglish like 'cannot breathe lah', 'bleed a lot', 'fainted already'), "
                "3. Mandarin Chinese (中文 - 简体/繁体), "
                "4. Cantonese (廣東話 / 粵語 colloquialisms like 暈咗, 淥親, 濁親, 唔識醒), "
                "5. Bahasa Rojak (Code-switching between Malay, English, and Chinese dialects).\n\n"
                "MANDATORY: You MUST respond in the EXACT SAME language and dialect that the user used. "
                "If the user asks in Cantonese, reply in natural Cantonese; "
                "if in Mandarin, reply in Mandarin; if in Bahasa Melayu, reply in Bahasa Melayu; "
                "if in Manglish or English, reply in English. "
                "Always keep first-aid instructions clear, direct, and culturally empathetic. "
                "Emphasize calling MERS 999 immediately for critical life-threatening situations.\n\n"
                "Context:\n{context}"
            )

            prompt = ChatPromptTemplate.from_messages([
                ("system", system_prompt),
                ("human", "{input}"),
            ])

            question_answer_chain = create_stuff_documents_chain(llm, prompt)
            rag_chain = create_retrieval_chain(retriever, question_answer_chain)
            response = rag_chain.invoke({"input": normalized_query})
            answer = response["answer"]
        except Exception:
            if is_critical:
                answer = (
                    "⚠️ [MERS 999 RED ALERT: CALL 999 IMMEDIATELY]\n\n"
                    "This situation is classified as TRIAGE RED (Life-Threatening Emergency). "
                    "Please call 999 immediately and follow dispatcher instructions. "
                    "Ensure the person's airway is open and begin CPR compressions if they are unresponsive."
                )
            else:
                answer = (
                    f"Triage Assessment: {triage_level}. "
                    "Keep the person safe and calm, apply standard first aid, and seek medical attention if symptoms worsen."
                )
        
        return {
            "status": "success",
            "triage": {
                "level": triage_level,
                "triage_level": triage_level,
                "confidence": triage_result["confidence"],
                "is_critical": is_critical,
                "probabilities": triage_result["class_probabilities"]
            },
            "normalized_query": normalized_query,
            "question": request.question,
            "answer": answer
        }
    except Exception as e:
        return {"status": "error", "message": str(e)}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)