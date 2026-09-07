import os
from langchain_community.document_loaders import DirectoryLoader, TextLoader
from langchain_text_splitters import RecursiveCharacterTextSplitter
from langchain_openai import OpenAIEmbeddings
from langchain_pinecone import PineconeVectorStore
from pinecone import Pinecone, ServerlessSpec

# 1. Set your API Keys here (or in your Anaconda terminal environment variables)


os.environ["OPENAI_API_KEY"] = os.getenv("OPENAI_API_KEY", "")
os.environ["PINECONE_API_KEY"] = os.getenv("PINECONE_API_KEY", "")

KB_PATH = "./knowledge_base/"
INDEX_NAME = "malaysia-first-aid-kb"

def run_cloud_ingestion():
    # Initialize Pinecone client
    pc = Pinecone(api_key=os.environ["PINECONE_API_KEY"])

    # Automatically create the serverless index if it doesn't already exist
    if INDEX_NAME not in [idx.name for idx in pc.list_indexes()]:
        print(f"Creating Pinecone index: {INDEX_NAME}...")
        pc.create_index(
            name=INDEX_NAME,
            dimension=1536,  # Matches OpenAI's text-embedding-3-small dimension
            metric="cosine",
            spec=ServerlessSpec(
                cloud="aws",
                region="us-east-1"
            )
        )
        print("Index created successfully!")

    print("1. Loading markdown documents...")
    loader = DirectoryLoader(
        KB_PATH, 
        glob="**/*.md", 
        loader_cls=TextLoader,
        loader_kwargs={"encoding": "utf-8"}
    )
    documents = loader.load()
    print(f"Loaded {len(documents)} document(s).")

    print("2. Splitting documents into chunks...")
    text_splitter = RecursiveCharacterTextSplitter(
        chunk_size=500,
        chunk_overlap=50
    )
    chunks = text_splitter.split_documents(documents)
    print(f"Created {len(chunks)} text chunks.")

    print("3. Initializing embeddings (OpenAI)...")
    embeddings = OpenAIEmbeddings(model="text-embedding-3-small")

    print("4. Uploading chunks to Pinecone Cloud Vector Database...")
    PineconeVectorStore.from_documents(
        documents=chunks,
        embedding=embeddings,
        index_name=INDEX_NAME
    )
    print(f"Success! Knowledge base uploaded to cloud index: {INDEX_NAME}")

if __name__ == "__main__":
    run_cloud_ingestion()