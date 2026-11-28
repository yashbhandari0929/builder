import os
import logging
from typing import Optional, Dict, Any, List
from pymongo import MongoClient, ASCENDING, DESCENDING
from pymongo.errors import ConnectionFailure, ServerSelectionTimeoutError

logger = logging.getLogger("mongo_database")

MONGODB_URL = os.getenv("MONGODB_URL", "mongodb://localhost:27017")
MONGODB_DB_NAME = os.getenv("MONGODB_DB_NAME", "builder_erp")

# 17 Required Collections
COLLECTION_NAMES = [
    "users",
    "procurement_requests",
    "material_items",
    "vendors",
    "vendor_invitations",
    "quotations",
    "quotation_revisions",
    "owner_approvals",
    "signed_documents",
    "purchase_orders",
    "delivery_requests",
    "delivery_challans",
    "inspections",
    "notifications",
    "communication_records",
    "workflow_events",
    "audit_logs",
]

class MongoManager:
    def __init__(self, url: str = MONGODB_URL, db_name: str = MONGODB_DB_NAME):
        self.url = url
        self.db_name = db_name
        self.client: Optional[MongoClient] = None
        self.db = None
        self._is_connected = False
        self._collections: Dict[str, Any] = {}

    def connect(self) -> bool:
        """Attempt connection to MongoDB with short timeout so it doesn't stall startup."""
        try:
            self.client = MongoClient(
                self.url,
                serverSelectionTimeoutMS=500,
                connectTimeoutMS=500,
                connect=False,
                maxPoolSize=20
            )
            # Test ping with short timeout
            self.client.admin.command('ping')
            self.db = self.client[self.db_name]
            self._is_connected = True
            self._init_collections()
            logger.info(f"Connected to MongoDB at {self.url}, database: {self.db_name}")
            return True
        except (ConnectionFailure, ServerSelectionTimeoutError, Exception) as e:
            self._is_connected = False
            self.client = None
            self.db = None
            logger.warning(
                f"MongoDB connection to {self.url} could not be established ({e}). "
                "Application will operate with primary SQL persistence and fallback gracefully."
            )
            return False

    def is_connected(self) -> bool:
        return bool(self._is_connected and self.client is not None and self.db is not None)

    def _init_collections(self):
        if not self._is_connected or self.db is None:
            return
        for col_name in COLLECTION_NAMES:
            col = self.db[col_name]
            self._collections[col_name] = col
            # Create standard indexes
            try:
                if col_name == "users":
                    col.create_index([("email", ASCENDING)], unique=True, sparse=True)
                elif col_name == "procurement_requests":
                    col.create_index([("request_number", ASCENDING)], unique=True, sparse=True)
                    col.create_index([("current_stage", ASCENDING)])
                    col.create_index([("created_by_id", ASCENDING)])
                elif col_name == "material_items":
                    col.create_index([("request_id", ASCENDING)])
                elif col_name == "vendors":
                    col.create_index([("email", ASCENDING)])
                elif col_name == "quotations":
                    col.create_index([("request_id", ASCENDING)])
                    col.create_index([("supplier_id", ASCENDING)])
                elif col_name == "purchase_orders":
                    col.create_index([("po_number", ASCENDING)], unique=True, sparse=True)
                    col.create_index([("request_id", ASCENDING)])
                elif col_name == "inspections":
                    col.create_index([("request_id", ASCENDING)])
                elif col_name == "workflow_events":
                    col.create_index([("request_id", ASCENDING), ("created_at", DESCENDING)])
                elif col_name == "audit_logs":
                    col.create_index([("created_at", DESCENDING)])
            except Exception as ex:
                logger.debug(f"Index creation note on {col_name}: {ex}")

    def get_collection(self, name: str):
        if not self.is_connected() or self.db is None:
            return None
        return self.db[name]

    def upsert_document(self, collection_name: str, query: Dict[str, Any], document: Dict[str, Any]) -> bool:
        """Upsert a document into a specified collection."""
        if not self.is_connected() or self.db is None:
            return False
        try:
            col = self.db[collection_name]
            col.update_one(query, {"$set": document}, upsert=True)
            return True
        except Exception as e:
            logger.error(f"Failed to upsert to MongoDB {collection_name}: {e}")
            return False

    def insert_document(self, collection_name: str, document: Dict[str, Any]) -> bool:
        """Insert a document into a specified collection."""
        if not self.is_connected() or self.db is None:
            return False
        try:
            col = self.db[collection_name]
            col.insert_one(document)
            return True
        except Exception as e:
            logger.error(f"Failed to insert into MongoDB {collection_name}: {e}")
            return False

    def get_status(self) -> Dict[str, Any]:
        """Return connectivity status and document counts for all 17 collections."""
        connected = self.is_connected()
        collections_info = {}
        total_docs = 0
        if connected and self.db is not None:
            for name in COLLECTION_NAMES:
                try:
                    count = self.db[name].count_documents({})
                    collections_info[name] = {"count": count, "status": "active"}
                    total_docs += count
                except Exception as ex:
                    collections_info[name] = {"count": 0, "status": f"error: {ex}"}
        else:
            for name in COLLECTION_NAMES:
                collections_info[name] = {"count": 0, "status": "offline_fallback"}

        return {
            "connected": connected,
            "database_name": self.db_name,
            "mongodb_url": self.url.split("@")[-1] if "@" in self.url else self.url,
            "total_documents": total_docs,
            "collections": collections_info,
        }

mongo_manager = MongoManager()
