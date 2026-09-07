import os
from langchain_openai import OpenAIEmbeddings, ChatOpenAI
from langchain_pinecone import PineconeVectorStore
from langchain_classic.chains import create_retrieval_chain
from langchain_classic.chains.combine_documents import create_stuff_documents_chain
from langchain_core.prompts import ChatPromptTemplate

# 1. Use your API keys

os.environ["OPENAI_API_KEY"] = os.getenv("OPENAI_API_KEY", "")
os.environ["PINECONE_API_KEY"] = os.getenv("PINECONE_API_KEY", "")

INDEX_NAME = "malaysia-first-aid-kb"

def ask_chatbot(user_query):
    embeddings = OpenAIEmbeddings(model="text-embedding-3-small")
    vector_store = PineconeVectorStore.from_existing_index(
        index_name=INDEX_NAME, 
        embedding=embeddings
    )
    
    retriever = vector_store.as_retriever(search_kwargs={"k": 2})
    llm = ChatOpenAI(model="gpt-4o-mini", temperature=0)

    system_prompt = (
        "You are an expert Malaysian emergency first-aid assistant. "
        "Use the retrieved context below to answer the user's question accurately. "
        "Always emphasize calling MERS 999 for critical emergencies.\n\n"
        "Context:\n{context}"
    )

    prompt = ChatPromptTemplate.from_messages([
        ("system", system_prompt),
        ("human", "{input}"),
    ])

    question_answer_chain = create_stuff_documents_chain(llm, prompt)
    rag_chain = create_retrieval_chain(retriever, question_answer_chain)

    response = rag_chain.invoke({"input": user_query})
    return response["answer"]

if __name__ == "__main__":
    test_question = "What should I do if someone is unresponsive and needs CPR?"
    print(f"\nUser Query: {test_question}\n")
    
    answer = ask_chatbot(test_question)
    print(f"Chatbot Response:\n{answer}")