import os
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

# Database URL configuration (Remote PostgreSQL or local persistent SQLite)
DATABASE_URL = os.getenv("DATABASE_URL")

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

if not DATABASE_URL:
    DB_PATH = os.path.join(BASE_DIR, "procurement.db")
    DATABASE_URL = f"sqlite:///{DB_PATH}"

# SQLAlchemy 1.4+ fix for 'postgres://' (Heroku/Render standard format)
if DATABASE_URL.startswith("postgres://"):
    DATABASE_URL = DATABASE_URL.replace("postgres://", "postgresql://", 1)

# Configure engine based on database dialect
if DATABASE_URL.startswith("sqlite"):
    engine = create_engine(
        DATABASE_URL,
        connect_args={"check_same_thread": False}
    )
else:
    # Managed Cloud PostgreSQL (Render, Neon, Supabase, Cloud SQL, AWS RDS)
    engine = create_engine(
        DATABASE_URL,
        pool_pre_ping=True,      # Health-check connections automatically
        pool_size=10,            # High concurrent connection pool
        max_overflow=20,         # Handles high burst procurement spikes
        pool_recycle=1800        # Recycle connections every 30 mins to avoid dropped sockets
    )

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
